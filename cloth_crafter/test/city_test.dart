import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cloth_crafter/main.dart';

void main() {
  const channel = MethodChannel('cloth/city');
  for (final mode in [
    'manual',
    'allow',
    'denied',
    'disabled',
    'timeout',
    'edit',
  ]) {
    testWidgets('city permission flow $mode', (t) async {
      final messenger = t.binding.defaultBinaryMessenger;
      int calls = 0;
      String value = mode == 'edit' ? 'Delhi' : '';
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls++;
        expect(call.method, 'city');
        if (mode == 'allow' || mode == 'edit') return 'Jaipur';
        throw PlatformException(code: mode);
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CityField(
              initial: value,
              suggest: mode != 'edit',
              changed: (city) => value = city,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      if (mode == 'edit') {
        expect(find.text('Find your city?'), findsNothing);
        await t.tap(find.text('Use my location'));
        await t.pumpAndSettle();
      }
      expect(calls, 0);
      await t.tap(find.text(mode == 'manual' ? 'Enter manually' : 'Continue'));
      await t.pumpAndSettle();
      expect(calls, mode == 'manual' ? 0 : 1);
      expect(value, mode == 'allow' || mode == 'edit' ? 'Jaipur' : '');
      await t.enterText(find.byType(TextFormField), 'Patna');
      expect(value, 'Patna');
    });
  }
}
