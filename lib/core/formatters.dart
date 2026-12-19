import 'package:intl/intl.dart';

String formatDuration(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  final hours = safe ~/ 3600;
  final minutes = (safe % 3600) ~/ 60;
  final secs = safe % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
  return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
}

String formatHoursDecimal(int seconds) =>
    (seconds / 3600).toStringAsFixed(seconds % 3600 == 0 ? 0 : 2);

String formatMoney(int cents, String currency) {
  final value = cents / 100;
  final symbol = switch (currency) {
    'EUR' => '€',
    'USD' => r'$',
    'GBP' => '£',
    'RON' => 'lei ',
    _ => '$currency ',
  };
  final formatted = NumberFormat.currency(
    locale: 'en_US',
    symbol: symbol,
    decimalDigits: value == value.roundToDouble() ? 0 : 2,
  ).format(value);
  return formatted;
}

String formatClock(DateTime dateTime, {bool use24Hour = true}) => DateFormat(
  use24Hour ? 'HH:mm' : 'h:mm a',
  'en_US',
).format(dateTime.toLocal());

String formatDateTime(DateTime dateTime) =>
    DateFormat('EEE, dd MMM yyyy', 'en_US').format(dateTime.toLocal());

String formatShortDate(DateTime dateTime) =>
    DateFormat('dd MMM', 'en_US').format(dateTime.toLocal());

String formatIsoUtc(DateTime value) {
  final utc = value.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${utc.year.toString().padLeft(4, '0')}-${two(utc.month)}-${two(utc.day)}'
      'T${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}Z';
}

String dateKey(DateTime value) {
  final local = value.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
}

DateTime startOfDay(DateTime value) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}

DateTime endOfDay(DateTime value) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day, 23, 59, 59, 999);
}

DateTime startOfWeek(DateTime value) {
  final day = startOfDay(value);
  return day.subtract(Duration(days: day.weekday - DateTime.monday));
}
