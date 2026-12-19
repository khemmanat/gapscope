import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gapscope_studio_app/main.dart';

void main() {
  testWidgets('GapScope Studio renders component workbench', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const GapScopeStudioApp());

    expect(find.text('GapScope Studio'), findsOneWidget);
    expect(find.text('Search components'), findsOneWidget);
    expect(find.text('Buttons'), findsOneWidget);
    expect(find.text('Select a Story'), findsOneWidget);
  });

  testWidgets('Selecting a story shows the preview', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const GapScopeStudioApp());

    await tester.tap(find.text('Buttons'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Filled Button'));
    await tester.pumpAndSettle();

    expect(find.text('Primary filled button example'), findsWidgets);
  });
}
