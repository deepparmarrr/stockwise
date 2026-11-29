import 'package:intl/intl.dart';

typedef M = Map<String, dynamic>;

class AppException implements Exception {
  AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

enum StockStatus { inStock, lowStock, outOfStock }

StockStatus stockStatus(num stock, num minimum) {
  if (stock <= 0) return StockStatus.outOfStock;
  if (stock <= minimum) return StockStatus.lowStock;
  return StockStatus.inStock;
}

String stockLabel(StockStatus s) {
  switch (s) {
    case StockStatus.inStock:
      return 'In Stock';
    case StockStatus.lowStock:
      return 'Low Stock';
    case StockStatus.outOfStock:
      return 'Out of Stock';
  }
}

final NumberFormat _money = NumberFormat.currency(symbol: '₹', decimalDigits: 2);
String money(num v) => _money.format(v);

num n(dynamic v) => v is num ? v : 0;

DateTime toDate(dynamic ts) {
  try {
    return (ts as dynamic).toDate() as DateTime;
  } catch (_) {
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}

String fmtDate(dynamic ts) => DateFormat('dd MMM yyyy, hh:mm a').format(toDate(ts));

String qtyText(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

bool isActive(M d) => d['isActive'] != false;

DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

/// Sums `totalAmount` of [rows] per day for the last [days] days (oldest first).
List<double> dailyTotals(List<M> rows, int days, {String key = 'totalAmount'}) {
  final today = dayStart(DateTime.now());
  final res = List<double>.filled(days, 0);
  for (final r in rows) {
    final diff = today.difference(dayStart(toDate(r['createdAt']))).inDays;
    if (diff >= 0 && diff < days) res[days - 1 - diff] += n(r[key]).toDouble();
  }
  return res;
}

List<String> dayLabels(int days) {
  final today = dayStart(DateTime.now());
  return List<String>.generate(days, (i) {
    final d = today.subtract(Duration(days: days - 1 - i));
    if (days <= 10) return DateFormat('E').format(d);
    return i % 5 == 0 ? '${d.day}' : '';
  });
}
