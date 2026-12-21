import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../state/data.dart';

FlTitlesData _titles(List<Json> series) {
  final step = (series.length / 6).ceil().clamp(1, 100);
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 44,
        getTitlesWidget: (v, meta) => v == meta.max || v == meta.min && v != 0
            ? const SizedBox()
            : Text(compact(v), style: const TextStyle(fontSize: 10)),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 22,
        interval: 1,
        getTitlesWidget: (v, meta) {
          final i = v.toInt();
          if (i < 0 || i >= series.length || i % step != 0) return const SizedBox();
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(series[i]['label'] as String, style: const TextStyle(fontSize: 10)),
          );
        },
      ),
    ),
  );
}

class TrendChart extends StatelessWidget {
  final List<Json> series;
  const TrendChart({super.key, required this.series});

  @override
  Widget build(BuildContext context) {
    LineChartBarData line(String key, Color c) => LineChartBarData(
          spots: [for (var i = 0; i < series.length; i++) FlSpot(i.toDouble(), toNum(series[i][key]))],
          isCurved: true,
          curveSmoothness: 0.2,
          color: c,
          barWidth: 2.5,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(show: true, color: c.withOpacity(0.08)),
        );
    return SizedBox(
      height: 200,
      child: LineChart(LineChartData(
        minY: 0,
        gridData: const FlGridData(drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: _titles(series),
        lineBarsData: [line('income', incomeColor), line('expense', expenseColor)],
      )),
    );
  }
}

class IncomeExpenseBars extends StatelessWidget {
  final List<Json> series;
  const IncomeExpenseBars({super.key, required this.series});

  @override
  Widget build(BuildContext context) {
    final w = series.length > 15 ? 3.0 : 7.0;
    return SizedBox(
      height: 200,
      child: BarChart(BarChartData(
        gridData: const FlGridData(drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: _titles(series),
        barGroups: [
          for (var i = 0; i < series.length; i++)
            BarChartGroupData(x: i, barsSpace: 1, barRods: [
              BarChartRodData(toY: toNum(series[i]['income']), color: incomeColor, width: w),
              BarChartRodData(toY: toNum(series[i]['expense']), color: expenseColor, width: w),
            ]),
        ],
      )),
    );
  }
}

class CategoryPie extends StatelessWidget {
  final List<Json> items;
  const CategoryPie({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SizedBox(
        height: 180,
        child: PieChart(PieChartData(
          sectionsSpace: 2,
          centerSpaceRadius: 46,
          sections: [
            for (final c in items)
              PieChartSectionData(
                value: toNum(c['amount']),
                color: colorOf(c['color'] as String?),
                radius: 36,
                showTitle: false,
              ),
          ],
        )),
      ),
      const SizedBox(height: 8),
      for (final c in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Container(width: 10, height: 10,
                decoration: BoxDecoration(color: colorOf(c['color'] as String?), shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(child: Text(c['name'] as String)),
            Text('${(c['percent'] as num).toStringAsFixed(0)}%',
                style: TextStyle(color: Colors.grey.shade600)),
            const SizedBox(width: 12),
            Text(money(c['amount']), style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
    ]);
  }
}

class Legend extends StatelessWidget {
  const Legend({super.key});
  @override
  Widget build(BuildContext context) => const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.circle, size: 10, color: incomeColor), SizedBox(width: 4), Text('Thu'),
        SizedBox(width: 16),
        Icon(Icons.circle, size: 10, color: expenseColor), SizedBox(width: 4), Text('Chi'),
      ]);
}
