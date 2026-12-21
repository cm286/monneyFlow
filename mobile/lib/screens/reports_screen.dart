import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../state/data.dart';
import 'charts.dart';
import 'common.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rep = ref.watch(reportProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Báo cáo')),
      body: AsyncBody<Json>(
        value: rep,
        onRetry: () => ref.invalidate(reportProvider),
        builder: (r) {
          final series = (r['series'] as List).cast<Json>();
          final cats = (r['by_category'] as List).cast<Json>();
          final inc = toNum(r['income']), exp = toNum(r['expense']);
          final pInc = toNum(r['previous_income']), pExp = toNum(r['previous_expense']);
          final empty = inc == 0 && exp == 0 && pExp == 0 && pInc == 0;
          return RefreshIndicator(
            onRefresh: () async => ref.refresh(reportProvider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              children: [
                const PeriodBar(),
                const SizedBox(height: 8),
                if (empty)
                  const Padding(
                      padding: EdgeInsets.only(top: 48),
                      child: EmptyView(icon: Icons.bar_chart, text: 'Chưa có dữ liệu cho kỳ này.'))
                else ...[
                  Row(children: [
                    Expanded(child: _Box('Thu nhập', money(inc), incomeColor)),
                    const SizedBox(width: 12),
                    Expanded(child: _Box('Chi tiêu', money(exp), expenseColor)),
                  ]),
                  const SizedBox(height: 12),
                  _Box('Chênh lệch (thu - chi)', money(inc - exp, sign: true), inc >= exp ? incomeColor : expenseColor),
                  const SizedBox(height: 16),
                  const _H('Xu hướng thu chi'),
                  Card(child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
                    child: Column(children: [TrendChart(series: series), const SizedBox(height: 8), const Legend()]),
                  )),
                  const SizedBox(height: 16),
                  const _H('Thu nhập và chi tiêu'),
                  Card(child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
                    child: Column(children: [IncomeExpenseBars(series: series), const SizedBox(height: 8), const Legend()]),
                  )),
                  const SizedBox(height: 16),
                  const _H('Danh mục tiêu nhiều nhất'),
                  Card(child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: cats.isEmpty ? const Text('Chưa có chi tiêu') : CategoryPie(items: cats),
                  )),
                  const SizedBox(height: 16),
                  const _H('So với kỳ trước'),
                  Card(child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      _Compare('Chi tiêu', exp, pExp, upIsBad: true),
                      const Divider(height: 24),
                      _Compare('Thu nhập', inc, pInc, upIsBad: false),
                    ]),
                  )),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _H extends StatelessWidget {
  final String t;
  const _H(this.t);
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)));
}

class _Box extends StatelessWidget {
  final String label, value;
  final Color color;
  const _Box(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
            const SizedBox(height: 4),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w700))),
          ]),
        ),
      );
}

class _Compare extends StatelessWidget {
  final String label;
  final double now, prev;
  final bool upIsBad;
  const _Compare(this.label, this.now, this.prev, {required this.upIsBad});
  @override
  Widget build(BuildContext context) {
    final diff = now - prev;
    final pct = prev == 0 ? null : diff / prev * 100;
    final bad = upIsBad ? diff > 0 : diff < 0;
    final c = diff == 0 ? Colors.grey : (bad ? expenseColor : incomeColor);
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('Kỳ này ${money(now)} · Kỳ trước ${money(prev)}',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
        ]),
      ),
      Text(pct == null ? (diff == 0 ? '—' : 'Mới') : '${pct > 0 ? '+' : ''}${pct.toStringAsFixed(0)}%',
          style: TextStyle(color: c, fontWeight: FontWeight.w700)),
    ]);
  }
}
