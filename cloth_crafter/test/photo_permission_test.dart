import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cloth_crafter/main.dart';

void main() {
  for (final path in ['portfolio/test', 'references/test/order']) {
    testWidgets('asks before selecting an image in $path', (t) async {
      photoConsent.value = 'ask';
      await t.pumpWidget(
        MaterialApp(
          home: Editor('Photos', const {}, (d) async {}, photoPath: path),
        ),
      );
      Future<void> tap(String label) async {
        await t.tap(find.text(label));
        await t.pumpAndSettle();
      }

      await tap('Add photo');
      expect(find.text('Allow only while using this app'), findsOneWidget);
      expect(find.text('Ask every time'), findsOneWidget);
      expect(
        find.textContaining(
          path.startsWith('portfolio') ? 'signed-in users' : 'maker',
        ),
        findsOneWidget,
      );
      await tap("Don't allow");
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Photo 1'), findsNothing);
      expect(find.text('Add photo'), findsNothing);
      await tap('Change photo permission');
      await tap('Ask every time');
      expect(photoConsent.value, 'ask');
      await tap('Add photo');
      expect(find.text('Choose photos?'), findsOneWidget);
      await tap("Don't allow");
      await tap('Change photo permission');
      await tap('Allow only while using this app');
      expect(photoConsent.value, 'active');
      photoConsent.didChangeAppLifecycleState(AppLifecycleState.paused);
      await t.pumpAndSettle();
      expect(photoConsent.value, 'ask');
    });
  }
}
