import 'package:intl/intl.dart';

final _vnd = NumberFormat.decimalPattern('vi_VN');

/// Tiền từ API là chuỗi Decimal ("50000.00"). VND không có phần lẻ.
double toNum(dynamic v) => v == null ? 0 : double.parse(v.toString());

String money(dynamic v, {bool sign = false}) {
  final n = toNum(v);
  final s = '${_vnd.format(n.abs().round())} ₫';
  if (n < 0) return '-$s';
  return sign && n > 0 ? '+$s' : s;
}

String compact(double n) {
  final a = n.abs();
  if (a >= 1e9) return '${(n / 1e9).toStringAsFixed(1)}B';
  if (a >= 1e6) return '${(n / 1e6).toStringAsFixed(1)}tr';
  if (a >= 1e3) return '${(n / 1e3).toStringAsFixed(0)}k';
  return n.toStringAsFixed(0);
}

String ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String ym(DateTime d) => DateFormat('yyyy-MM').format(d);
String dmy(DateTime d) => DateFormat('dd/MM/yyyy').format(d);
String hm(DateTime d) => DateFormat('HH:mm').format(d);
String dayHeader(DateTime d) => DateFormat('EEEE, dd/MM/yyyy', 'vi').format(d);
