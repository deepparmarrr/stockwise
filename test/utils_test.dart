import 'package:flutter_test/flutter_test.dart';
import 'package:inventory/core/utils.dart';
import 'package:inventory/core/widgets.dart';

void main() {
  group('stockStatus', () {
    test('zero stock is out of stock', () {
      expect(stockStatus(0, 5), StockStatus.outOfStock);
    });
    test('negative stock is out of stock', () {
      expect(stockStatus(-2, 5), StockStatus.outOfStock);
    });
    test('at or below minimum is low stock', () {
      expect(stockStatus(5, 5), StockStatus.lowStock);
      expect(stockStatus(3, 5), StockStatus.lowStock);
    });
    test('above minimum is in stock', () {
      expect(stockStatus(6, 5), StockStatus.inStock);
    });
  });

  group('formatting', () {
    test('money formats rupees with two decimals', () {
      expect(money(1234.5), '₹1,234.50');
    });
    test('qtyText hides trailing zeros for whole numbers', () {
      expect(qtyText(3), '3');
      expect(qtyText(2.5), '2.50');
      expect(qtyText(0), '0');
    });
    test('n returns 0 for non-numbers', () {
      expect(n(null), 0);
      expect(n('x'), 0);
      expect(n(4), 4);
      expect(n(4.75), 4.75);
    });
  });

  group('dates', () {
    test('toDate falls back to epoch on bad input', () {
      expect(toDate(null), DateTime.fromMillisecondsSinceEpoch(0));
    });
    test('dailyTotals buckets rows by day (oldest first)', () {
      final today = DateTime.now();
      final rows = <M>[
        {'createdAt': _Ts(today), 'totalAmount': 100},
        {'createdAt': _Ts(today), 'totalAmount': 50},
        {'createdAt': _Ts(today.subtract(const Duration(days: 1))), 'totalAmount': 20},
        {'createdAt': _Ts(today.subtract(const Duration(days: 30))), 'totalAmount': 999},
      ];
      final t = dailyTotals(rows, 3);
      expect(t, [0.0, 20.0, 150.0]);
    });
    test('dayLabels generates list with length equal to days requested', () {
      final labels7 = dayLabels(7);
      expect(labels7.length, 7);
      final labels30 = dayLabels(30);
      expect(labels30.length, 30);
    });
  });

  group('errText', () {
    test('extracts message from AppException', () {
      expect(errText(AppException('Custom app error')), 'Custom app error');
    });
    test('extracts message from generic exception', () {
      expect(errText(Exception('General failure')), 'Exception: General failure');
    });
  });

  test('isActive treats missing flag as active', () {
    expect(isActive({}), true);
    expect(isActive({'isActive': false}), false);
  });
}

class _Ts {
  _Ts(this.d);
  final DateTime d;
  DateTime toDate() => d;
}
