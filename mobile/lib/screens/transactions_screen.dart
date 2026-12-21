import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../state/data.dart';
import 'common.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});
  @override
  ConsumerState<TransactionsScreen> createState() => _State();
}

class _State extends ConsumerState<TransactionsScreen> {
  final _search = TextEditingController();

  Future<void> _delete(Json t) async {
    try {
      await dio.delete('/transactions/${t['id']}');
      refreshAll(ref);
      if (mounted) snack(context, 'Đã xóa giao dịch');
    } catch (e) {
      if (mounted) snack(context, errMsg(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(txFilterProvider);
    final txs = ref.watch(transactionsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Giao dịch'),
        actions: [
          IconButton(
            tooltip: 'Chọn ngày',
            icon: const Icon(Icons.calendar_month),
            onPressed: () async {
              final d = await showDatePicker(
                  context: context, initialDate: DateTime.now(),
                  firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (d != null && mounted) _showDay(d);
            },
          ),
          IconButton(
            tooltip: 'Bộ lọc',
            icon: Badge(isLabelVisible: filter.active, child: const Icon(Icons.filter_list)),
            onPressed: () => showModalBottomSheet(
                context: context, isScrollControlled: true, builder: (_) => const _FilterSheet()),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Tìm kiếm giao dịch',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: filter.q.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _search.clear();
                        ref.read(txFilterProvider.notifier).state = filter.copy(q: '');
                      }),
            ),
            onSubmitted: (v) => ref.read(txFilterProvider.notifier).state = filter.copy(q: v.trim()),
          ),
        ),
        Expanded(
          child: AsyncBody<List<Json>>(
            value: txs,
            onRetry: () => ref.invalidate(transactionsProvider),
            builder: (list) {
              if (list.isEmpty) {
                return EmptyView(
                    icon: Icons.receipt_long,
                    text: filter.active || filter.q.isNotEmpty
                        ? 'Không có giao dịch phù hợp bộ lọc.'
                        : 'Chưa có giao dịch nào.');
              }
              final groups = <String, List<Json>>{};
              for (final t in list) {
                groups.putIfAbsent(t['transaction_date'].toString().substring(0, 10), () => []).add(t);
              }
              final days = groups.keys.toList();
              return RefreshIndicator(
                onRefresh: () async => ref.refresh(transactionsProvider.future),
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: days.length,
                  itemBuilder: (_, i) {
                    final day = days[i];
                    final items = groups[day]!;
                    double inc = 0, exp = 0;
                    for (final t in items) {
                      if (t['type'] == 'income') inc += toNum(t['amount']);
                      if (t['type'] == 'expense') exp += toNum(t['amount']);
                      if (t['type'] == 'refund') exp -= toNum(t['amount']);
                    }
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        InkWell(
                          onTap: () => _showDay(DateTime.parse(day)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(children: [
                              Expanded(
                                  child: Text(dayHeader(DateTime.parse(day)),
                                      style: const TextStyle(fontWeight: FontWeight.w600))),
                              if (inc > 0)
                                Text(money(inc, sign: true),
                                    style: const TextStyle(color: incomeColor, fontSize: 12)),
                              if (inc > 0 && exp > 0) const SizedBox(width: 8),
                              if (exp > 0)
                                Text(money(-exp),
                                    style: const TextStyle(color: expenseColor, fontSize: 12)),
                            ]),
                          ),
                        ),
                        Card(
                          clipBehavior: Clip.antiAlias,
                          child: Column(children: [
                            for (final t in items)
                              Dismissible(
                                key: ValueKey(t['id']),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  color: expenseColor,
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 20),
                                  child: const Icon(Icons.delete, color: Colors.white),
                                ),
                                confirmDismiss: (_) async =>
                                    await showDialog<bool>(
                                      context: context,
                                      builder: (_) => AlertDialog(
                                        title: const Text('Xóa giao dịch?'),
                                        content: const Text('Hành động này không thể hoàn tác.'),
                                        actions: [
                                          TextButton(
                                              onPressed: () => Navigator.pop(context, false),
                                              child: const Text('Hủy')),
                                          TextButton(
                                              onPressed: () => Navigator.pop(context, true),
                                              child: const Text('Xóa')),
                                        ],
                                      ),
                                    ) ??
                                    false,
                                onDismissed: (_) => _delete(t),
                                child: TxTile(tx: t, onTap: () => context.push('/add', extra: t)),
                              ),
                          ]),
                        ),
                      ]),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ]),
    );
  }

  void _showDay(DateTime d) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => _DaySheet(day: ymd(d)),
      );
}

class _DaySheet extends ConsumerWidget {
  final String day;
  const _DaySheet({required this.day});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(dayProvider(day));
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.65,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(dayHeader(DateTime.parse(day)),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: AsyncBody<Json>(
            value: data,
            onRetry: () => ref.invalidate(dayProvider(day)),
            builder: (d) {
              final items = (d['items'] as List).cast<Json>();
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    Expanded(child: Text('Tổng thu: ${money(d['income'])}',
                        style: const TextStyle(color: incomeColor, fontWeight: FontWeight.w600))),
                    Text('Tổng chi: ${money(d['expense'])}',
                        style: const TextStyle(color: expenseColor, fontWeight: FontWeight.w600)),
                  ]),
                ),
                const Divider(),
                Expanded(
                  child: items.isEmpty
                      ? const EmptyView(icon: Icons.event_busy, text: 'Không có giao dịch trong ngày này.')
                      : ListView(children: [
                          for (final t in items)
                            TxTile(tx: t, onTap: () {
                              Navigator.pop(context);
                              context.push('/add', extra: t);
                            }),
                        ]),
                ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

class _FilterSheet extends ConsumerWidget {
  const _FilterSheet();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(txFilterProvider);
    final cats = ref.watch(categoriesProvider).valueOrNull ?? [];
    final accs = ref.watch(accountsProvider).valueOrNull ?? [];
    void set(TxFilter n) => ref.read(txFilterProvider.notifier).state = n;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Bộ lọc', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            TextButton(
                onPressed: () {
                  set(TxFilter(q: f.q));
                  Navigator.pop(context);
                },
                child: const Text('Xóa lọc')),
          ]),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'all', label: Text('Tất cả')),
              ButtonSegment(value: 'income', label: Text('Thu')),
              ButtonSegment(value: 'expense', label: Text('Chi')),
              ButtonSegment(value: 'transfer', label: Text('Chuyển')),
            ],
            selected: {f.type ?? 'all'},
            onSelectionChanged: (s) =>
                set(s.first == 'all' ? f.copy(clearType: true) : f.copy(type: s.first)),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            value: f.categoryId,
            decoration: const InputDecoration(labelText: 'Danh mục'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Tất cả danh mục')),
              for (final c in cats) DropdownMenuItem(value: c['id'] as String, child: Text(c['name'] as String)),
            ],
            onChanged: (v) => set(v == null ? f.copy(clearCat: true) : f.copy(categoryId: v)),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            value: f.accountId,
            decoration: const InputDecoration(labelText: 'Tài khoản'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Tất cả tài khoản')),
              for (final a in accs) DropdownMenuItem(value: a['id'] as String, child: Text(a['name'] as String)),
            ],
            onChanged: (v) => set(v == null ? f.copy(clearAcc: true) : f.copy(accountId: v)),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.date_range),
            label: Text(f.start == null ? 'Lọc theo khoảng ngày' : '${dmy(f.start!)} – ${dmy(f.end!)}'),
            onPressed: () async {
              final r = await showDateRangePicker(
                  context: context, firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (r != null) set(f.copy(start: r.start, end: r.end));
            },
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Áp dụng')),
        ]),
      ),
    );
  }
}
