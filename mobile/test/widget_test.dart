import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knee_tracker/kneetrace_ui.dart';

void main() {
  testWidgets('preview opens to a clearly labeled empty home', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: KneeTraceApp()));
    expect(find.text('DESIGN DEMO'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('No real session yet'), 180,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('No real session yet'), findsOneWidget);
  });
}
