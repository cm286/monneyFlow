import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../state/data.dart';

/// Hiển thị 3 trạng thái: loading / error (có nút thử lại) / data.
class AsyncBody<T> extends StatelessWidget {
  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;
  const AsyncBody({super.key, required this.value, required this.builder, required this.onRetry});

  @override
  Widget build(BuildContext context) => value.when(
        data: builder,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(message: errMsg(e), onRetry: onRetry),
      );
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton.icon(
                onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Thử lại')),
          ]),
        ),
      );
}

class EmptyView extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyView({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
          ]),
        ),
      );
}

void snack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: error ? expenseColor : null,
        behavior: SnackBarBehavior.floating));
}

String periodLabel(String p, DateTime d) {
  switch (p) {
    case 'day':
      return DateFormat('dd/MM/yyyy').format(d);
    case 'week':
      final s = d.subtract(Duration(days: d.weekday - 1));
      final e = s.add(const Duration(days: 6));
      return '${DateFormat('dd/MM').format(s)} – ${DateFormat('dd/MM/yyyy').format(e)}';
    case 'year':
      return 'Năm ${d.year}';
    default:
      return 'Tháng ${d.month}/${d.year}';
  }
}

class PeriodBar extends ConsumerWidget {
  const PeriodBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(periodProvider);
    final d = ref.watch(anchorProvider);
    return Column(children: [
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 'day', label: Text('Ngày')),
            ButtonSegment(value: 'week', label: Text('Tuần')),
            ButtonSegment(value: 'month', label: Text('Tháng')),
            ButtonSegment(value: 'year', label: Text('Năm')),
          ],
          selected: {p},
          onSelectionChanged: (s) {
            ref.read(periodProvider.notifier).state = s.first;
            ref.read(anchorProvider.notifier).state = DateTime.now();
          },
        ),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () => ref.read(anchorProvider.notifier).state = shiftAnchor(p, d, -1)),
        Text(periodLabel(p, d), style: const TextStyle(fontWeight: FontWeight.w600)),
        IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () => ref.read(anchorProvider.notifier).state = shiftAnchor(p, d, 1)),
      ]),
    ]);
  }
}

class TxTile extends StatelessWidget {
  final Json tx;
  final VoidCallback? onTap;
  const TxTile({super.key, required this.tx, this.onTap});

  @override
  Widget build(BuildContext context) {
    final type = tx['type'] as String;
    final amount = toNum(tx['amount']);
    final isTransfer = type == 'transfer';
    final isAdj = type == 'adjustment';
    final positive = type == 'income' || type == 'refund' || (isAdj && amount > 0);
    final color = isTransfer || isAdj && amount == 0
        ? Colors.blueGrey
        : (positive ? incomeColor : expenseColor);
    final catName = isTransfer
        ? 'Chuyển khoản'
        : isAdj
            ? 'Điều chỉnh số dư'
            : (tx['category_name'] ?? 'Chưa phân loại');
    final title = (tx['description'] as String).isNotEmpty ? tx['description'] as String : catName;
    final date = DateTime.parse(tx['transaction_date'] as String);
    final shown = isTransfer ? money(amount) : money(positive ? amount.abs() : -amount.abs(), sign: true);
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: CircleAvatar(
        backgroundColor: (isTransfer ? Colors.blueGrey : colorOf(tx['category_color'])).withOpacity(0.15),
        child: Icon(isTransfer ? Icons.swap_horiz : (isAdj ? Icons.tune : iconOf(tx['category_icon'])),
            color: isTransfer ? Colors.blueGrey : colorOf(tx['category_color']), size: 20),
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('$catName · ${tx['account_name']} · ${hm(date)}',
          maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(shown, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
    );
  }
}
