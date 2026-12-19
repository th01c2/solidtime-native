import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solidtime_native/ui/branding.dart';

void main() {
  testWidgets('solidtime wordmark parses and paints the upstream SVG paths', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: SolidtimeLogo())),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('solidtime'), findsOneWidget);
    expect(find.byType(SolidtimeMark), findsOneWidget);
  });
}
