import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../state/data.dart';
import 'common.dart';

Color levelColor(String l) => switch (l) {
      'exceeded' => expenseColor,
      'critical' => Colors.deepOrange,
      'warning' => Colors.amber.shade700,
      _ => emerald,
    };

String levelText(String l) => switch (l) {
      'exceeded' => 'Đã vượt ngân sách',
      'critical' => 'Sắp hết (≥90%)',
      'warning' => 'Cẩn thận (≥70%)',
      _ => 'Trong mức cho phép',
    };

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(budgetMonthProvider);
    final budgets = ref.watch(budgetsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Ngân sách')),
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(context, ref, month), child: const Icon(Icons.add)),
      body: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => ref.read(budgetMonthProvider.notifier).state = DateTime(month.year, month.month - 1, 1)),
          Text('Tháng ${month.month}/${month.year}', style: const TextStyle(fontWeight: FontWeight.w600)),
          IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () => ref.read(budgetMonthProvider.notifier).state = DateTime(month.year, month.month + 1, 1)),
        ]),
        Expanded(
          child: AsyncBody<List<Json>>(
            value: budgets,
            onRetry: () => ref.invalidate(budgetsProvider),
            builder: (list) {
              if (list.isEmpty) {
                return const EmptyView(
                    icon: Icons.savings, text: 'Chưa có ngân sách cho tháng này.\nNhấn + để tạo ngân sách đầu tiên.');
              }
              return RefreshIndicator(
                onRefresh: () async => ref.refresh(budgetsProvider.future),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final b = list[i];
                    final pct = (b['percent'] as num).toDouble();
                    final c = levelColor(b['level'] as String);
                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _edit(context, ref, month, existing: b),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(
                                  child: Text(b['category_name'] as String,
                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                              Text('${pct.toStringAsFixed(0)}%', style: TextStyle(color: c, fontWeight: FontWeight.w700)),
                              PopupMenuButton<String>(
                                onSelected: (_) async {
                                  try {
                                    await dio.delete('/budgets/${b['id']}');
                                    refreshAll(ref);
                                  } catch (e) {
                                    if (context.mounted) snack(context, errMsg(e), error: true);
                                  }
                                },
                                itemBuilder: (_) => const [PopupMenuItem(value: 'del', child: Text('Xóa ngân sách'))],
                              ),
                            ]),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                  value: (pct / 100).clamp(0, 1), minHeight: 10, color: c,
                                  backgroundColor: c.withOpacity(0.15)),
                            ),
                            const SizedBox(height: 8),
                            Row(children: [
                              Expanded(child: Text('Đã dùng ${money(b['spent'])} / ${money(b['limit_amount'])}')),
                            ]),
                            const SizedBox(height: 4),
                            Text(
                              toNum(b['remaining']) >= 0
                                  ? 'Còn lại ${money(b['remaining'])} · ${levelText(b['level'] as String)}'
                                  : 'Vượt ${money(-toNum(b['remaining']))}',
                              style: TextStyle(color: c, fontSize: 12),
                            ),
                          ]),
                        ),
                      ),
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

  Future<void> _edit(BuildContext context, WidgetRef ref, DateTime month, {Json? existing}) async {
    final cats = (ref.read(categoriesProvider).valueOrNull ?? []).where((c) => c['kind'] == 'expense').toList();
    final amount = TextEditingController(
        text: existing == null ? '' : toNum(existing['limit_amount']).round().toString());
    String? categoryId = existing?['category_id'] as String?;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Tạo ngân sách' : 'Sửa ngân sách'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String?>(
              value: categoryId,
              decoration: const InputDecoration(labelText: 'Áp dụng cho'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Tổng chi tiêu cả tháng')),
                for (final c in cats) DropdownMenuItem(value: c['id'] as String, child: Text(c['name'] as String)),
              ],
              onChanged: existing == null ? (v) => setS(() => categoryId = v) : null,
            ),
            const SizedBox(height: 12),
            TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Hạn mức (₫)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final n = int.tryParse(amount.text.replaceAll(RegExp(r'[^0-9]'), ''));
    if (n == null || n <= 0) {
      if (context.mounted) snack(context, 'Hạn mức phải lớn hơn 0', error: true);
      return;
    }
    try {
      await dio.post('/budgets', data: {
        'category_id': categoryId,
        'month': ymd(DateTime(month.year, month.month, 1)),
        'limit_amount': n.toString(),
      });
      refreshAll(ref);
    } catch (e) {
      if (context.mounted) snack(context, errMsg(e), error: true);
    }
  }
}
