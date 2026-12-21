import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/format.dart';

typedef Json = Map<String, dynamic>;

Future<List<Json>> _list(String path, [Json? q]) async {
  final r = await dio.get(path, queryParameters: q);
  return (r.data as List).cast<Json>();
}

Future<Json> _obj(String path, [Json? q]) async {
  final r = await dio.get(path, queryParameters: q);
  return r.data as Json;
}

// ---- bộ lọc kỳ (ngày/tuần/tháng/năm) dùng chung cho Dashboard & Reports ----
final periodProvider = StateProvider<String>((ref) => 'month');
final anchorProvider = StateProvider<DateTime>((ref) => DateTime.now());

DateTime shiftAnchor(String period, DateTime d, int n) {
  switch (period) {
    case 'day':
      return d.add(Duration(days: n));
    case 'week':
      return d.add(Duration(days: 7 * n));
    case 'year':
      return DateTime(d.year + n, d.month, 1);
    default:
      return DateTime(d.year, d.month + n, 1);
  }
}

final profileProvider = FutureProvider.autoDispose<Json>((ref) => _obj('/me'));

final dashboardProvider = FutureProvider.autoDispose<Json>((ref) {
  final p = ref.watch(periodProvider);
  final d = ref.watch(anchorProvider);
  return _obj('/dashboard', {'period': p, 'date': ymd(d)});
});

final reportProvider = FutureProvider.autoDispose<Json>((ref) {
  final p = ref.watch(periodProvider);
  final d = ref.watch(anchorProvider);
  return _obj('/reports/summary', {'period': p, 'date': ymd(d)});
});

final categoriesProvider = FutureProvider.autoDispose<List<Json>>((ref) => _list('/categories'));
final accountsProvider = FutureProvider.autoDispose<List<Json>>((ref) => _list('/accounts'));

class TxFilter {
  final String q;
  final DateTime? start, end;
  final String? categoryId, accountId, type;
  const TxFilter({this.q = '', this.start, this.end, this.categoryId, this.accountId, this.type});

  bool get active => start != null || categoryId != null || accountId != null || type != null;

  TxFilter copy({String? q, DateTime? start, DateTime? end, String? categoryId, String? accountId,
          String? type, bool clearDates = false, bool clearCat = false, bool clearAcc = false,
          bool clearType = false}) =>
      TxFilter(
        q: q ?? this.q,
        start: clearDates ? null : (start ?? this.start),
        end: clearDates ? null : (end ?? this.end),
        categoryId: clearCat ? null : (categoryId ?? this.categoryId),
        accountId: clearAcc ? null : (accountId ?? this.accountId),
        type: clearType ? null : (type ?? this.type),
      );
}

final txFilterProvider = StateProvider<TxFilter>((ref) => const TxFilter());

final transactionsProvider = FutureProvider.autoDispose<List<Json>>((ref) {
  final f = ref.watch(txFilterProvider);
  return _list('/transactions', {
    if (f.q.isNotEmpty) 'q': f.q,
    if (f.start != null) 'start': ymd(f.start!),
    if (f.end != null) 'end': ymd(f.end!),
    if (f.categoryId != null) 'category_id': f.categoryId,
    if (f.accountId != null) 'account_id': f.accountId,
    if (f.type != null) 'type': f.type,
    'limit': 500,
  });
});

final dayProvider = FutureProvider.autoDispose.family<Json, String>(
    (ref, day) => _obj('/transactions/day', {'date': day}));

final budgetMonthProvider = StateProvider<DateTime>((ref) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, 1);
});

final budgetsProvider = FutureProvider.autoDispose<List<Json>>((ref) {
  final m = ref.watch(budgetMonthProvider);
  return _list('/budgets', {'month': ym(m)});
});

/// Gọi sau mỗi thay đổi dữ liệu để mọi màn hình tự cập nhật.
void refreshAll(WidgetRef ref) {
  ref.invalidate(dashboardProvider);
  ref.invalidate(reportProvider);
  ref.invalidate(transactionsProvider);
  ref.invalidate(dayProvider);
  ref.invalidate(budgetsProvider);
  ref.invalidate(accountsProvider);
  ref.invalidate(categoriesProvider);
}
