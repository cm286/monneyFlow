import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../state/data.dart';
import 'common.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  final Json? existing;
  const AddTransactionScreen({super.key, this.existing});
  @override
  ConsumerState<AddTransactionScreen> createState() => _State();
}

class _State extends ConsumerState<AddTransactionScreen> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _desc = TextEditingController();
  final _note = TextEditingController();
  String _type = 'expense';
  String? _categoryId, _accountId, _toAccountId, _originalCategoryId;
  DateTime _date = DateTime.now();
  bool _busy = false;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _type = e['type'] as String;
      _amount.text = toNum(e['amount']).abs().round().toString();
      _desc.text = e['description'] as String;
      _note.text = e['note'] as String;
      _categoryId = _originalCategoryId = e['category_id'] as String?;
      _accountId = e['bank_account_id'] as String;
      _toAccountId = e['transfer_account_id'] as String?;
      _date = DateTime.parse(e['transaction_date'] as String);
    }
  }

  int? _parseAmount() {
    final digits = _amount.text.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? null : int.tryParse(digits);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
        context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_date));
    setState(() => _date = DateTime(d.year, d.month, d.day, t?.hour ?? _date.hour, t?.minute ?? _date.minute));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_accountId == null) {
      snack(context, 'Vui lòng chọn tài khoản', error: true);
      return;
    }
    final amount = _parseAmount()!;
    setState(() => _busy = true);
    try {
      Json res;
      if (_editing) {
        bool saveRule = false;
        if (_categoryId != null && _categoryId != _originalCategoryId && _desc.text.trim().isNotEmpty) {
          saveRule = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Lưu quy tắc phân loại?'),
                  content: Text('Các giao dịch có nội dung giống "${_desc.text.trim()}" sẽ tự động vào danh mục này.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Không')),
                    TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Lưu quy tắc')),
                  ],
                ),
              ) ??
              false;
        }
        final r = await dio.patch('/transactions/${widget.existing!['id']}', data: {
          'amount': amount.toString(),
          'bank_account_id': _accountId,
          if (_type == 'transfer') 'transfer_account_id': _toAccountId,
          if (_type != 'transfer' && _type != 'adjustment' && _categoryId != null) 'category_id': _categoryId,
          'description': _desc.text.trim(),
          'note': _note.text.trim(),
          'transaction_date': _date.toIso8601String(),
          'save_rule': saveRule,
        });
        res = r.data as Json;
      } else {
        final r = await dio.post('/transactions', data: {
          'type': _type,
          'amount': amount.toString(),
          'bank_account_id': _accountId,
          if (_type == 'transfer') 'transfer_account_id': _toAccountId,
          if (_type != 'transfer' && _categoryId != null) 'category_id': _categoryId,
          'description': _desc.text.trim(),
          'note': _note.text.trim(),
          'transaction_date': _date.toIso8601String(),
        });
        res = r.data as Json;
      }
      refreshAll(ref);
      if (!mounted) return;
      final alerts = (res['budget_alerts'] as List?)?.cast<Json>() ?? [];
      final messenger = ScaffoldMessenger.of(context);
      context.pop();
      if (alerts.isNotEmpty) {
        final a = alerts.first;
        final pct = (a['percent'] as num).toStringAsFixed(0);
        messenger.showSnackBar(SnackBar(
          content: Text('Ngân sách "${a['category_name']}" đã dùng $pct%'),
          backgroundColor: a['level'] == 'warning' ? Colors.orange.shade800 : expenseColor,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) snack(context, errMsg(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    final categories = ref.watch(categoriesProvider);
    final isTransfer = _type == 'transfer';
    final hasCategory = _type == 'expense' || _type == 'income' || _type == 'refund';
    final kind = _type == 'income' ? 'income' : 'expense';
    final accs = accounts.valueOrNull ?? [];
    if (_accountId == null && accs.isNotEmpty) _accountId = accs.first['id'] as String;

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Sửa giao dịch' : 'Thêm giao dịch'), actions: [
        if (_editing)
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                        title: const Text('Xóa giao dịch?'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
                          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
                        ],
                      ));
              if (ok != true) return;
              try {
                await dio.delete('/transactions/${widget.existing!['id']}');
                refreshAll(ref);
                if (mounted) context.pop();
              } catch (e) {
                if (mounted) snack(context, errMsg(e), error: true);
              }
            },
          ),
      ]),
      body: accounts.hasError
          ? ErrorView(message: errMsg(accounts.error!), onRetry: () => ref.invalidate(accountsProvider))
          : Form(
              key: _form,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                if (!_editing)
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'expense', label: Text('Chi tiêu')),
                      ButtonSegment(value: 'income', label: Text('Thu nhập')),
                      ButtonSegment(value: 'transfer', label: Text('Chuyển')),
                    ],
                    selected: {_type},
                    onSelectionChanged: (s) => setState(() {
                      _type = s.first;
                      _categoryId = null;
                    }),
                  )
                else
                  Align(alignment: Alignment.centerLeft, child: Chip(label: Text(_typeLabel(_type)))),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _amount,
                  autofocus: !_editing,
                  keyboardType: TextInputType.number,
                  style: TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w700,
                      color: _type == 'income' ? incomeColor : (isTransfer ? null : expenseColor)),
                  decoration: const InputDecoration(labelText: 'Số tiền (₫)'),
                  validator: (v) {
                    final n = _parseAmount();
                    if (n == null || n <= 0) return 'Nhập số tiền lớn hơn 0';
                    if (n > 999999999999) return 'Số tiền quá lớn';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _desc,
                  maxLength: 255,
                  decoration: InputDecoration(
                      labelText: 'Nội dung',
                      helperText: hasCategory && !_editing ? 'Để trống danh mục để tự phân loại theo nội dung' : null),
                ),
                if (hasCategory) ...[
                  const Text('Danh mục', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  categories.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text(errMsg(e)),
                    data: (all) {
                      final list = all.where((c) => c['kind'] == kind).toList();
                      return Wrap(spacing: 8, runSpacing: 8, children: [
                        if (!_editing)
                          ChoiceChip(
                              label: const Text('Tự động'),
                              selected: _categoryId == null,
                              onSelected: (_) => setState(() => _categoryId = null)),
                        for (final c in list)
                          ChoiceChip(
                            avatar: Icon(iconOf(c['icon'] as String), size: 16, color: colorOf(c['color'] as String)),
                            label: Text(c['name'] as String),
                            selected: _categoryId == c['id'],
                            onSelected: (_) => setState(() => _categoryId = c['id'] as String),
                          ),
                      ]);
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                DropdownButtonFormField<String>(
                  value: _accountId,
                  decoration: InputDecoration(labelText: isTransfer ? 'Từ tài khoản' : 'Tài khoản'),
                  items: [for (final a in accs) DropdownMenuItem(value: a['id'] as String, child: Text(a['name'] as String))],
                  onChanged: (v) => setState(() => _accountId = v),
                  validator: (v) => v == null ? 'Chọn tài khoản' : null,
                ),
                if (isTransfer) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _toAccountId,
                    decoration: const InputDecoration(labelText: 'Đến tài khoản'),
                    items: [
                      for (final a in accs)
                        if (a['id'] != _accountId)
                          DropdownMenuItem(value: a['id'] as String, child: Text(a['name'] as String))
                    ],
                    onChanged: (v) => setState(() => _toAccountId = v),
                    validator: (v) => v == null ? 'Chọn tài khoản đích' : null,
                  ),
                ],
                const SizedBox(height: 12),
                ListTile(
                  tileColor: Theme.of(context).cardTheme.color,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: const Icon(Icons.event),
                  title: Text('${dmy(_date)}  ${hm(_date)}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickDate,
                ),
                const SizedBox(height: 12),
                TextFormField(
                    controller: _note,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Ghi chú')),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: _busy
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_editing ? 'Lưu thay đổi' : 'Lưu giao dịch'),
                ),
              ]),
            ),
    );
  }

  String _typeLabel(String t) => switch (t) {
        'income' => 'Thu nhập',
        'expense' => 'Chi tiêu',
        'transfer' => 'Chuyển khoản',
        'refund' => 'Hoàn tiền',
        _ => 'Điều chỉnh số dư',
      };
}
