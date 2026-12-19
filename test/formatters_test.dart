import 'package:flutter_test/flutter_test.dart';
import 'package:solidtime_native/core/formatters.dart';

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
}
