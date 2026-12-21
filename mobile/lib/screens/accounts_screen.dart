import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../state/data.dart';
import 'common.dart';

const banks = ['Vietcombank', 'VietinBank', 'BIDV', 'Agribank', 'Techcombank', 'MB Bank', 'ACB',
  'VPBank', 'TPBank', 'Sacombank', 'HDBank', 'VIB', 'MSB', 'OCB', 'SHB', 'Momo', 'ZaloPay', 'Khác'];

String statusText(Json a) {
  if (a['type'] == 'cash') return 'Tiền mặt';
  return switch (a['connection_status']) {
    'connected' => 'Đã kết nối',
    'error' => 'Lỗi kết nối',
    _ => 'Nhập thủ công',
  };
}

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accs = ref.watch(accountsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản')),
      floatingActionButton: FloatingActionButton(onPressed: () => _add(context, ref), child: const Icon(Icons.add)),
      body: AsyncBody<List<Json>>(
        value: accs,
        onRetry: () => ref.invalidate(accountsProvider),
        builder: (list) {
          if (list.isEmpty) {
            return const EmptyView(icon: Icons.account_balance, text: 'Chưa có tài khoản nào.');
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) {
              final a = list[i];
              final isBank = a['type'] == 'bank';
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(isBank ? Icons.account_balance : Icons.payments),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                          if ((a['bank_name'] as String).isNotEmpty)
                            Text(a['bank_name'] as String, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                        ]),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) => v == 'history' ? _history(context, ref, a) : _delete(context, ref, a),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'history', child: Text('Xem lịch sử giao dịch')),
                          PopupMenuItem(value: 'delete', child: Text('Xóa / lưu trữ')),
                        ],
                      ),
                    ]),
                    const SizedBox(height: 12),
                    Text(money(a['balance']), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Row(children: [
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(statusText(a)),
                        avatar: Icon(Icons.circle, size: 10,
                            color: a['connection_status'] == 'connected' ? Colors.green : Colors.grey),
                      ),
                      const Spacer(),
                      if (isBank) ...[
                        const Text('Đồng bộ'),
                        Switch(
                          value: a['sync_enabled'] == true,
                          onChanged: (v) async {
                            try {
                              await dio.patch('/accounts/${a['id']}', data: {'sync_enabled': v});
                              ref.invalidate(accountsProvider);
                              if (v && context.mounted) {
                                snack(context, 'Đã bật. Kết nối ngân hàng tự động sẽ có ở Phase 3 (cần nhà cung cấp API).');
                              }
                            } catch (e) {
                              if (context.mounted) snack(context, errMsg(e), error: true);
                            }
                          },
                        ),
                      ],
                    ]),
                    if (a['last_synced_at'] != null)
                      Text('Đồng bộ gần nhất: ${dmy(DateTime.parse(a['last_synced_at'] as String))}',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _history(BuildContext context, WidgetRef ref, Json a) {
    ref.read(txFilterProvider.notifier).state = TxFilter(accountId: a['id'] as String);
    context.go('/transactions');
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Json a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Xóa "${a['name']}"?'),
        content: const Text('Nếu tài khoản đã có giao dịch, nó sẽ được lưu trữ (ẩn) để giữ nguyên lịch sử.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await dio.delete('/accounts/${a['id']}');
      refreshAll(ref);
    } catch (e) {
      if (context.mounted) snack(context, errMsg(e), error: true);
    }
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final balance = TextEditingController(text: '0');
    String type = 'bank';
    String bank = banks.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Thêm tài khoản'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'bank', label: Text('Ngân hàng')),
                  ButtonSegment(value: 'cash', label: Text('Tiền mặt')),
                ],
                selected: {type},
                onSelectionChanged: (s) => setS(() => type = s.first),
              ),
              const SizedBox(height: 12),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Tên tài khoản')),
              if (type == 'bank') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: bank,
                  decoration: const InputDecoration(labelText: 'Ngân hàng'),
                  items: [for (final b in banks) DropdownMenuItem(value: b, child: Text(b))],
                  onChanged: (v) => setS(() => bank = v!),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                  controller: balance,
                  keyboardType: const TextInputType.numberWithOptions(signed: true),
                  decoration: const InputDecoration(labelText: 'Số dư ban đầu (₫)')),
              const SizedBox(height: 8),
              Text('Không bao giờ nhập mật khẩu Internet Banking vào ứng dụng.',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Thêm')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final n = name.text.trim();
    final b = int.tryParse(balance.text.replaceAll(RegExp(r'[^0-9\-]'), ''));
    if (n.isEmpty || b == null) {
      if (context.mounted) snack(context, 'Vui lòng nhập tên và số dư hợp lệ', error: true);
      return;
    }
    try {
      await dio.post('/accounts', data: {
        'name': n,
        'type': type,
        'bank_name': type == 'bank' ? bank : '',
        'opening_balance': b.toString(),
      });
      refreshAll(ref);
    } catch (e) {
      if (context.mounted) snack(context, errMsg(e), error: true);
    }
  }
}
