import 'package:cloth_crafter/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no destination without address', () {
    expect(mapDestination({'city': 'Jaipur'}), isNull);
  });
  testWidgets('launch directions for a public shop address', (t) async {
    const ch = MethodChannel('cloth/maps');
    String? url;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      url = c.arguments as String;
      return null;
    });
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, null),
    );
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: directions({'shopAddress': 'A & B, Shop #2', 'city': 'Jaipur'}),
        ),
      ),
    );
    await t.tap(find.text('Get directions'));
    await t.pump();
    final u = Uri.parse(url!);
    expect(u.host, 'www.google.com');
    expect(u.queryParameters['destination'], 'A & B, Shop #2, Jaipur');
  });
}
