import 'package:cloth_crafter/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'all sample photos are packaged and have distinct order references',
    () async {
      expect(dresses.map((d) => d.code).toSet(), hasLength(4));
      for (final d in dresses) {
        expect(
          (await rootBundle.load('tool/dresses/${d.code}.png')).lengthInBytes,
          greaterThan(100),
        );
        expect(d.brief, startsWith('[CC-${d.code}]'));
      }
    },
  );
  testWidgets('customer can inspect an estimate and select the sample', (
    tester,
  ) async {
    Dress? selection;
    final routes = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, state) =>
              Scaffold(body: DressShelf((d) => selection = d)),
        ),
        GoRoute(path: '/view', builder: (_, state) => state.extra as Widget),
      ],
    );
    addTearDown(routes.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: routes));
    await tester.pumpAndSettle();
    await tester.tap(find.text(dresses.first.name));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Use this design'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining(dresses.first.price), findsOneWidget);
    await tester.tap(find.text('Use this design'));
    await tester.pumpAndSettle();
    expect(selection, dresses.first);
  });
  testWidgets('provider sees photo samples before completing profile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Editor(
          'Your profile',
          const {'name': 'Full name'},
          (data) async {},
          initial: const {'role': 'Tailor'},
          onboarding: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Emerald Anarkali').hitTestable(), findsOneWidget);
    expect(find.text('Indigo dress').hitTestable(), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
  });
}
