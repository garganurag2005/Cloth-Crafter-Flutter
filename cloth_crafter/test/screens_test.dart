import 'package:cloth_crafter/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('small phone sign-in toggles to registration', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: Login()));
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    expect(find.text('Sign up'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('editor requires input and converts whole rupees', (
    tester,
  ) async {
    Data? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: Editor('Quote', const {'amount': 'Amount'}, (data) async {
          submitted = data;
        }, onboarding: true),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(submitted, isNull);
    await tester.enterText(find.byType(TextFormField), '1250');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(submitted?['amount'], 1250);
  });
}
