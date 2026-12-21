import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../state/data.dart';
import 'charts.dart';
import 'common.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(dashboardProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Tổng quan')),
      body: AsyncBody<Json>(
        value: dash,
        onRetry: () => ref.invalidate(dashboardProvider),
        builder: (d) {
          final series = (d['series'] as List).cast<Json>();
          final cats = (d['by_category'] as List).cast<Json>();
          final recent = (d['recent'] as List).cast<Json>();
          final change = d['expense_change_percent'] as num?;
          final hasData = recent.isNotEmpty;
          return RefreshIndicator(
            onRefresh: () async => ref.refresh(dashboardProvider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              children: [
                const PeriodBar(),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                        colors: [navy, Color(0xFF13447A)],
                        begin: Alignment.topLeft, end: Alignment.bottomRight),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Tổng số dư', style: TextStyle(color: Colors.white70)),
                    const SizedBox(height: 4),
                    Text(money(d['total_balance']),
                        style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    Row(children: [
                      _Stat('Thu nhập', money(d['income']), emerald),
                      _Stat('Chi tiêu', money(d['expense']), const Color(0xFFFCA5A5)),
                      _Stat('Còn lại', money(d['remaining']), Colors.white),
                    ]),
                  ]),
                ),
                if (change != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: Icon(change > 0 ? Icons.trending_up : Icons.trending_down,
                          color: change > 0 ? expenseColor : incomeColor),
                      title: Text(change > 0
                          ? 'Chi tiêu tăng ${change.abs().toStringAsFixed(0)}% so với kỳ trước'
                          : 'Chi tiêu giảm ${change.abs().toStringAsFixed(0)}% so với kỳ trước'),
                      subtitle: Text('Kỳ trước: ${money(d['previous_expense'])}'),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (!hasData)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: EmptyView(
                        icon: Icons.receipt_long, text: 'Chưa có giao dịch nào.\nNhấn + để thêm giao dịch đầu tiên.'),
                  )
                else ...[
                  const _Title('Thu chi'),
                  Card(child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
                    child: Column(children: [TrendChart(series: series), const SizedBox(height: 8), const Legend()]),
                  )),
                  const SizedBox(height: 16),
                  const _Title('Chi tiêu theo danh mục'),
                  Card(child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: cats.isEmpty
                        ? const Text('Chưa có chi tiêu trong kỳ này')
                        : CategoryPie(items: cats),
                  )),
                  const SizedBox(height: 16),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const _Title('Giao dịch gần đây'),
                    TextButton(onPressed: () => context.go('/transactions'), child: const Text('Xem tất cả')),
                  ]),
                  Card(child: Column(children: [
                    for (final t in recent) TxTile(tx: t, onTap: () => context.push('/add', extra: t)),
                  ])),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  final Color color;
  const _Stat(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w600))),
        ]),
      );
}

class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );
}
