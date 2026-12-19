import 'package:intl/intl.dart';

import '../models.dart';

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

/// Matches Solidtime's default `hours-minutes` interval format.
String formatHumanDuration(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  final hours = safe ~/ 3600;
  final minutes = (safe % 3600) ~/ 60;
  return '${hours}h ${minutes.toString().padLeft(2, '0')}min';
}

/// Matches `formatReportingDuration` in the upstream UI package.
String formatReportingDuration(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  final hours = safe ~/ 3600;
  final minutes = (safe % 3600) ~/ 60;
  final secs = safe % 60;
  return '${hours.toString().padLeft(2, '0')}:'
      '${minutes.toString().padLeft(2, '0')}:'
      '${secs.toString().padLeft(2, '0')}';
}

String formatHoursDecimal(int seconds) =>
    (seconds / 3600).toStringAsFixed(seconds % 3600 == 0 ? 0 : 2);

String formatConfiguredNumber(double value, String numberFormat) {
  final parts = value.toStringAsFixed(2).split('.');
  final whole = parts.first;
  final decimals = parts.last;

  String grouped(String separator) =>
      whole.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => separator);

  return switch (numberFormat) {
    'point-comma' => '${grouped('.')},$decimals',
    'comma-point' => '${grouped(',')}.$decimals',
    'space-comma' => '${grouped(' ')},$decimals',
    'space-point' => '${grouped(' ')}.$decimals',
    'apostrophe-point' => "${grouped("'")}.$decimals",
    _ => value.toString(),
  };
}

String formatMoney(
  int cents,
  String currency, {
  String? currencyFormat,
  String? currencySymbol,
  String? numberFormat,
}) {
  final code = currency.trim().isEmpty ? 'EUR' : currency.trim();
  final symbol = currencySymbol?.trim().isNotEmpty == true
      ? currencySymbol!.trim()
      : _fallbackCurrencySymbol(code);
  final amount = formatConfiguredNumber(
    cents / 100,
    numberFormat ?? 'point-comma',
  );
  return switch (currencyFormat ?? 'iso-code-after-with-space') {
    'iso-code-before-with-space' => '$code $amount',
    'iso-code-after-with-space' => '$amount $code',
    'symbol-before' => '$symbol$amount',
    'symbol-after' => '$amount$symbol',
    'symbol-before-with-space' => '$symbol $amount',
    'symbol-after-with-space' => '$amount $symbol',
    _ => '$amount $code',
  };
}

String formatOrganizationMoney(int cents, Organization? organization) {
  return formatMoney(
    cents,
    organization?.currency ?? 'EUR',
    currencyFormat: organization?.currencyFormat,
    currencySymbol: organization?.currencySymbol,
    numberFormat: organization?.numberFormat,
  );
}

String _fallbackCurrencySymbol(String currency) => switch (currency) {
  'EUR' => '€',
  'USD' => r'$',
  'GBP' => '£',
  'RON' => 'lei',
  _ => currency,
};

String formatClock(DateTime dateTime, {bool use24Hour = true}) => DateFormat(
  use24Hour ? 'HH:mm' : 'h:mm a',
  'en_US',
).format(dateTime.toLocal());

String formatDateTime(DateTime dateTime) =>
    DateFormat('EEE, dd MMM yyyy', 'en_US').format(dateTime.toLocal());

String formatShortDate(DateTime dateTime) =>
    DateFormat('dd MMM', 'en_US').format(dateTime.toLocal());

String formatOrganizationDate(DateTime dateTime, String? format) {
  final local = dateTime.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  final day = two(local.day);
  final month = two(local.month);
  final year = local.year.toString().padLeft(4, '0');
  return switch (format) {
    'point-separated-d-m-yyyy' => '${local.day}.${local.month}.$year',
    'slash-separated-mm-dd-yyyy' => '$month/$day/$year',
    'slash-separated-dd-mm-yyyy' => '$day/$month/$year',
    'hyphen-separated-dd-mm-yyyy' => '$day-$month-$year',
    'hyphen-separated-mm-dd-yyyy' => '$month-$day-$year',
    'hyphen-separated-yyyy-mm-dd' || null => '$year-$month-$day',
    _ => '$year-$month-$day',
  };
}

String formatDayHeading(DateTime dateTime) =>
    DateFormat('EEEE, dd MMM yyyy', 'en_US').format(dateTime.toLocal());

String formatDayShort(DateTime dateTime) =>
    DateFormat('EEE d', 'en_US').format(dateTime.toLocal());

String formatMonthYear(DateTime dateTime) =>
    DateFormat('MMMM yyyy', 'en_US').format(dateTime.toLocal());

String formatRangeLabel(
  DateTime start,
  DateTime end, {
  DateTime? referenceDate,
}) {
  final startDay = startOfDay(start);
  final endDay = startOfDay(end);
  final reference = startOfDay(referenceDate ?? DateTime.now());

  bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  bool rangeIs(DateTime expectedStart, DateTime expectedEnd) =>
      sameDay(startDay, expectedStart) && sameDay(endDay, expectedEnd);
  DateTime monthEnd(DateTime value) => DateTime(value.year, value.month + 1, 0);

  for (final relative in const [
    (0, 'Today'),
    (-1, 'Yesterday'),
    (1, 'Tomorrow'),
  ]) {
    final day = startOfDay(reference.add(Duration(days: relative.$1)));
    if (rangeIs(day, day)) return relative.$2;
  }

  final thisWeek = startOfWeek(reference);
  for (final relative in const [
    (0, 'This Week'),
    (-7, 'Last Week'),
    (7, 'Next Week'),
  ]) {
    final week = startOfWeek(thisWeek.add(Duration(days: relative.$1)));
    if (rangeIs(week, week.add(const Duration(days: 6)))) {
      return relative.$2;
    }
  }
  for (final relative in const [
    (0, 'This Month'),
    (-1, 'Last Month'),
    (1, 'Next Month'),
  ]) {
    final month = DateTime(reference.year, reference.month + relative.$1);
    if (rangeIs(month, monthEnd(month))) return relative.$2;
  }
  for (final relative in const [
    (0, 'This Year'),
    (-1, 'Last Year'),
    (1, 'Next Year'),
  ]) {
    final year = DateTime(reference.year + relative.$1);
    if (rangeIs(year, DateTime(year.year, 12, 31))) return relative.$2;
  }
  if (rangeIs(DateTime(startDay.year, startDay.month), monthEnd(startDay))) {
    return DateFormat('MMMM yyyy', 'en_US').format(startDay);
  }
  if (rangeIs(DateTime(startDay.year), DateTime(startDay.year, 12, 31))) {
    return '${startDay.year}';
  }
  for (final rolling in const [
    (14, 'Last 14 Days'),
    (30, 'Last 30 Days'),
    (90, 'Last 90 Days'),
  ]) {
    final from = startOfDay(reference.subtract(Duration(days: rolling.$1 - 1)));
    if (rangeIs(from, reference)) return rolling.$2;
  }
  if (sameDay(startDay, endDay)) {
    return DateFormat('MMM d, yyyy', 'en_US').format(startDay);
  }
  if (startDay.year != endDay.year) {
    return '${DateFormat('MMM d, yyyy', 'en_US').format(startDay)} – '
        '${DateFormat('MMM d, yyyy', 'en_US').format(endDay)}';
  }
  if (startDay.month != endDay.month) {
    return '${DateFormat('MMM d', 'en_US').format(startDay)} – '
        '${DateFormat('MMM d, yyyy', 'en_US').format(endDay)}';
  }
  return '${DateFormat('MMM d', 'en_US').format(startDay)} – '
      '${DateFormat('d, yyyy', 'en_US').format(endDay)}';
}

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
