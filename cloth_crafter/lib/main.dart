import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'dart:async';
import 'package:flutter/services.dart';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'emulator_stub.dart' if (dart.library.js_interop) 'emulator_web.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'dart:typed_data';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart' hide Source;
part 'voice.dart';
part 'profiles.dart';
part 'dresses.dart';
part 'workflows.dart';
part 'forms.dart';
part 'city.dart';

typedef Data = Map<String, dynamic>;
typedef Ref = DocumentReference<Data>;
final db = FirebaseFirestore.instance;
final auth = FirebaseAuth.instance;
final storage = FirebaseStorage.instance;
String get me => auth.currentUser!.uid;
Ref doc(String path) => db.doc(path);
final session = StreamProvider((ref) => auth.authStateChanges());
const plum = Color(0xff532244), ivory = Color(0xfffff9ef);
const demo = bool.fromEnvironment(
  'DEMO',
  defaultValue: !bool.hasEnvironment('PROJECT_ID'),
);
const usePhotoDocuments = !demo && bool.fromEnvironment('PHOTO_DOCUMENTS');
const cloudProject = String.fromEnvironment('PROJECT_ID');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    const host = String.fromEnvironment(
      'HOST',
      defaultValue: kIsWeb ? '127.0.0.1' : '10.0.2.2',
    );
    if (!demo &&
        (cloudProject.isEmpty ||
            cloudProject.startsWith('demo-') ||
            const String.fromEnvironment('APP_ID').isEmpty ||
            const String.fromEnvironment('API_KEY').isEmpty ||
            const String.fromEnvironment('SENDER_ID').isEmpty)) {
      throw StateError('Missing live Firebase configuration');
    }
    if (demo && cloudProject.isNotEmpty) {
      throw StateError('A live project cannot be used with demo mode');
    }
    if (demo) configureLocalAuth(host);
    await Firebase.initializeApp(
      options: demo
          ? const FirebaseOptions(
              apiKey: 'fake-key',
              appId: '1:1234567890:android:abc123',
              messagingSenderId: '1234567890',
              projectId: 'demo-cloth',
              storageBucket: 'demo-cloth.appspot.com',
            )
          : const FirebaseOptions(
              authDomain: kIsWeb ? String.fromEnvironment('AUTH_DOMAIN') : null,
              apiKey: String.fromEnvironment('API_KEY'),
              appId: String.fromEnvironment('APP_ID'),
              messagingSenderId: String.fromEnvironment('SENDER_ID'),
              projectId: String.fromEnvironment('PROJECT_ID'),
              storageBucket: String.fromEnvironment('STORAGE_BUCKET'),
            ),
    );
    db.settings = const Settings(persistenceEnabled: false);
    if (demo) {
      db.useFirestoreEmulator(host, 8080, automaticHostMapping: false);
      await auth.useAuthEmulator(host, 9099, automaticHostMapping: false);
      await storage.useStorageEmulator(host, 9199, automaticHostMapping: false);
    }
    await photoConsent.init();
    runApp(const ProviderScope(child: Crafter()));
  } catch (e) {
    runApp(
      MaterialApp(
        home: Scaffold(body: Center(child: Text('Firebase setup failed: $e'))),
      ),
    );
  }
}

final router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, s) => const Gate()),
    GoRoute(
      path: '/view',
      pageBuilder: (_, s) => CustomTransitionPage<void>(
        key: s.pageKey,
        child: s.extra is Widget ? s.extra as Widget : const Gate(),
        transitionDuration: const Duration(milliseconds: 200),
        reverseTransitionDuration: const Duration(milliseconds: 160),
        transitionsBuilder: (c, a, b, child) =>
            MediaQuery.disableAnimationsOf(c)
            ? child
            : FadeTransition(opacity: a, child: child),
      ),
    ),
  ],
);
void open(BuildContext c, Widget w) => c.push('/view', extra: w);

class Crafter extends StatelessWidget {
  const Crafter({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Cloth Crafter',
    debugShowCheckedModeBanner: false,
    routerConfig: router,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: plum,
        primary: plum,
        surface: ivory,
      ),
      scaffoldBackgroundColor: ivory,
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 50)),
      ),
    ),
  );
}

Widget heading(String s) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 12),
  child: Text(
    s,
    style: const TextStyle(
      fontFamily: 'serif',
      fontSize: 28,
      fontWeight: FontWeight.bold,
      color: plum,
    ),
  ),
);
Widget page(String title, List<Widget> items, {List<Widget>? actions}) =>
    Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(padding: const EdgeInsets.all(18), children: items),
          ),
        ),
      ),
    );
Widget note(String text) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 14),
  child: Text(text),
);
const loading = SemanticsLoader();

class SemanticsLoader extends StatelessWidget {
  const SemanticsLoader({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: const Card(
      color: Color(0xffefe4e6),
      child: SizedBox(
        height: 86,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FractionallySizedBox(
                widthFactor: .6,
                child: ColoredBox(
                  color: Color(0xffdfccd4),
                  child: SizedBox(height: 14),
                ),
              ),
              Spacer(),
              LinearProgressIndicator(),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget watch<T>(Stream<T> stream, Widget Function(T) build) => StreamBuilder<T>(
  stream: stream,
  builder: (_, s) => s.hasError
      ? note('Could not load: ${s.error}')
      : s.hasData
      ? build(s.data as T)
      : loading,
);
Widget record(Ref ref, Widget Function(Data) build) => watch(
  ref.snapshots(),
  (s) => s.exists ? build(s.data()!) : note('No longer available'),
);
Widget listing(
  Query<Data> q,
  Widget Function(Ref, Data) tile, {
  String empty = 'Nothing here yet.',
  bool recent = false,
}) => Paged(
  q,
  recent: recent,
  render: (s) => s.docs.isEmpty
      ? note(empty)
      : Column(
          children: [
            for (final d in s.docs)
              tile(
                d.reference,
                recent
                    ? {...d.data(), '_pending': d.metadata.hasPendingWrites}
                    : d.data(),
              ),
          ],
        ),
);

class ActionButton extends StatefulWidget {
  final String label;
  final Future<void> Function() run;
  const ActionButton(this.label, this.run, {super.key});
  @override
  State<ActionButton> createState() => _ActionState();
}

class _ActionState extends State<ActionButton> {
  bool busy = false;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: FilledButton(
      onPressed: busy
          ? null
          : () async {
              setState(() => busy = true);
              try {
                await widget.run();
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        e is FirebaseAuthException
                            ? switch (e.code) {
                                'network-request-failed' =>
                                  demo
                                      ? 'Demo server unavailable. Install the online version for access without USB.'
                                      : 'Check your internet connection and try again.',
                                'invalid-credential' =>
                                  'Check your email and password.',
                                'email-already-in-use' =>
                                  'This email is registered. Sign in instead.',
                                _ =>
                                  e.message ??
                                      'Could not complete authentication.',
                              }
                            : e is TimeoutException
                            ? 'Request timed out. Check your connection and status before retrying.'
                            : e is FirebaseException
                            ? 'Could not complete request (${e.code}).'
                            : '$e',
                      ),
                    ),
                  );
                }
              } finally {
                if (mounted) {
                  setState(() => busy = false);
                }
              }
            },
      child: Text(busy ? 'Working…' : widget.label),
    ),
  );
}

class Gate extends ConsumerWidget {
  const Gate({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      child: ref
          .watch(session)
          .when(
            loading: () => loading,
            error: (e, _) => note('$e'),
            data: (user) {
              if (user == null) return const Login();
              return watch(doc('accounts/${user.uid}').snapshots(), (a) {
                if (!a.exists) {
                  return page('Choose your role', [
                    const DressShelf(null),
                    heading('How will you use Cloth Crafter?'),
                    note('This choice is permanent for this account.'),
                    for (final role in ['Customer', 'Tailor', 'Boutique'])
                      ActionButton(
                        role == 'Boutique' ? 'Boutique owner' : role,
                        () => a.reference.set({'role': role}),
                      ),
                    logout(),
                  ]);
                }
                final String role = a['role'];
                final profile = doc(
                  '${role == 'Customer' ? 'customers' : 'providers'}/${user.uid}',
                );
                return watch(
                  profile.snapshots(),
                  (p) => p.exists
                      ? Home(role, p.data()!, profile, key: ValueKey(user.uid))
                      : profileForm(role, profile, {}),
                );
              });
            },
          ),
    ),
  );
}

Widget logout() => IconButton(
  tooltip: 'Sign out',
  onPressed: () {
    portfolioCache.clear();
    photoConsent.resetSession();
    auth.signOut();
  },
  icon: const Icon(Icons.logout),
);

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  String email = '', password = '';
  bool create = kIsWeb && Uri.base.queryParameters['app'] == 'signup';
  @override
  Widget build(BuildContext context) => page('Cloth Crafter', [
    const BrandPanel(
      title: 'Made to measure',
      subtitle: 'Custom outfits, local makers and tailoring jobs.',
      icon: Icons.content_cut,
    ),
    heading(create ? 'Create your account' : 'Welcome back'),
    TextField(
      keyboardType: TextInputType.emailAddress,
      decoration: const InputDecoration(labelText: 'Email'),
      onChanged: (s) => email = s.trim(),
    ),
    const SizedBox(height: 14),
    TextField(
      obscureText: true,
      decoration: const InputDecoration(labelText: 'Password'),
      onChanged: (s) => password = s,
    ),
    ActionButton(create ? 'Sign up' : 'Sign in', () async {
      if (create) {
        await auth
            .createUserWithEmailAndPassword(email: email, password: password)
            .timeout(const Duration(seconds: 30));
      } else {
        await auth
            .signInWithEmailAndPassword(email: email, password: password)
            .timeout(const Duration(seconds: 30));
      }
    }),
    TextButton(
      onPressed: () => setState(() => create = !create),
      child: Text(create ? 'Use existing account' : 'Create an account'),
    ),
    const DressShelf(null),
    if (demo) note('Local demo • Firebase emulators'),
  ]);
}

class BrandPanel extends StatelessWidget {
  final String title, subtitle;
  final IconData icon;
  const BrandPanel({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      gradient: const LinearGradient(
        colors: [plum, Color(0xff793958)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: const Color(0xffffd299), size: 30),
            const SizedBox(width: 18),
            const Expanded(child: Divider(color: Color(0xffc48a99))),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'serif',
            color: ivory,
            fontWeight: FontWeight.bold,
            fontSize: 26,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(color: ivory, fontSize: 15, height: 1.4),
        ),
      ],
    ),
  );
}

class Paged extends StatefulWidget {
  final Query<Data> query;
  final Widget Function(QuerySnapshot<Data>) render;
  final bool recent;
  const Paged(
    this.query, {
    required this.render,
    this.recent = false,
    super.key,
  });
  @override
  State<Paged> createState() => _PagedState();
}

class _PagedState extends State<Paged> {
  int count = 16;
  late Stream<QuerySnapshot<Data>> stream;
  void bind() {
    stream =
        (widget.recent
                ? widget.query.limitToLast(count)
                : widget.query.limit(count))
            .snapshots(includeMetadataChanges: widget.recent);
  }

  @override
  void initState() {
    super.initState();
    bind();
  }

  @override
  void didUpdateWidget(Paged old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query || old.recent != widget.recent) {
      count = 16;
      bind();
    }
  }

  @override
  Widget build(BuildContext context) => watch(stream, (s) {
    final more = TextButton(
      onPressed: () => setState(() {
        count += 16;
        bind();
      }),
      child: Text(widget.recent ? 'Earlier messages' : 'Load more'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.recent && s.size == count) more,
        widget.render(s),
        if (!widget.recent && s.size == count) more,
      ],
    );
  });
}
