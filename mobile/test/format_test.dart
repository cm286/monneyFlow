import 'package:flutter_test/flutter_test.dart';
import 'package:moneyflow/core/format.dart';
import 'package:moneyflow/state/data.dart';

void main() {
  test('money định dạng VND từ chuỗi Decimal của API', () {
    expect(money('50000.00'), '50.000 ₫');
    expect(money('-1250000.00'), '-1.250.000 ₫');
    expect(money('1000', sign: true), '+1.000 ₫');
    expect(money(null), '0 ₫');
  });

  test('compact rút gọn số cho trục biểu đồ', () {
    expect(compact(1500000), '1.5tr');
    expect(compact(25000), '25k');
  });

  test('shiftAnchor di chuyển kỳ đúng', () {
    expect(shiftAnchor('month', DateTime(2026, 1, 15), -1), DateTime(2025, 12, 1));
    expect(shiftAnchor('year', DateTime(2026, 5, 1), 1), DateTime(2027, 5, 1));
    expect(shiftAnchor('week', DateTime(2026, 12, 10), 1), DateTime(2026, 12, 17));
  });
}
