import 'package:flutter_test/flutter_test.dart';
import 'package:solidtime_native/core/formatters.dart';
import 'package:solidtime_native/models.dart';

void main() {
  final reference = DateTime(2026, 12, 19);

  test('formats date ranges with Solidtime relative labels', () {
    expect(
      formatRangeLabel(
        DateTime(2026, 12, 6),
        DateTime(2026, 12, 19),
        referenceDate: reference,
      ),
      'Last 14 Days',
    );
    expect(
      formatRangeLabel(
        DateTime(2026, 12, 14),
        DateTime(2026, 12, 20),
        referenceDate: reference,
      ),
      'This Week',
    );
    expect(
      formatRangeLabel(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 19),
        referenceDate: reference,
      ),
      'Dec 1 – 19, 2026',
    );
    expect(
      formatRangeLabel(
        DateTime(2026, 12),
        DateTime(2027, 1, 1).subtract(const Duration(milliseconds: 1)),
        referenceDate: reference,
      ),
      'This Month',
    );
  });

  test('matches Solidtime organization currency text and separators', () {
    final organization = Organization.fromJson({
      'id': 'org',
      'name': 'Test',
      'currency': 'EUR',
      'currency_symbol': '€',
      'currency_format': 'iso-code-after-with-space',
      'number_format': 'point-comma',
    });

    expect(formatOrganizationMoney(123456, organization), '1.234,56 EUR');
    expect(
      formatMoney(
        123456,
        'USD',
        currencyFormat: 'iso-code-before-with-space',
        currencySymbol: r'$',
        numberFormat: 'comma-point',
      ),
      'USD 1,234.56',
    );
    expect(
      formatMoney(
        1900,
        'EUR',
        currencyFormat: 'symbol-before',
        currencySymbol: '€',
        numberFormat: 'point-comma',
      ),
      '€19,00',
    );
  });
}
