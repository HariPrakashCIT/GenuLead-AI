import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knee_tracker/kneetrace_ui.dart';
import 'package:knee_tracker/stride_ribbon.dart';

void main() {
  testWidgets('phone preview: setup, mark, finish, journal, history, report', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: KneeTraceApp()));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Walk with\nmore clarity.'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Wearable setup'), 180,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Wearable setup'));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.ensureVisible(find.text('1. Heel sensor'));
    await tester.tap(find.text('1. Heel sensor'));
    await tester.pump();
    expect(find.text('Responded · not calibrated'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 260));
    await tester.pump();
    final ribbon = tester.widget<StrideRibbon>(find.byType(StrideRibbon));
    expect(ribbon.values[0], greaterThan(0));
    expect(ribbon.values[1], 0);
    expect(ribbon.values[2], 0);

    await tester.tap(find.byTooltip('Back'));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.ensureVisible(find.text('Start demo walk'));
    await tester.tap(find.text('Start demo walk'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('DEMO SESSION · simulated signal'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Mark discomfort'), 180,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Mark discomfort'));
    await tester.pump();
    expect(find.text('1 discomfort mark saved in demo'), findsOneWidget);
    await tester.tap(find.text('End walk'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Walk results'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Add pain check-in'), 180,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Add pain check-in'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Skipped'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Save demo entry'), 180,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Save demo entry'));
    await tester.pump();
    expect(find.text('Demo entry · not synced'), findsOneWidget);
    await tester.tap(find.text('History'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('History & trends'), findsOneWidget);
    await tester.tap(find.text('Report'));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.scrollUntilVisible(find.text('Preview sample report'), 180,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Preview sample report'));
    await tester.pump();
    expect(find.text('Report preview'), findsOneWidget);
  });

  testWidgets('reduced motion leaves ribbon in a static state', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: KneeTraceApp()));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.tap(find.text('Reduce motion'));
    await tester.pump();
    await tester.tap(find.text('Home'));
    await tester.pump();
    expect(tester.widget<StrideRibbon>(find.byType(StrideRibbon)).animate, isFalse);
  });
}
