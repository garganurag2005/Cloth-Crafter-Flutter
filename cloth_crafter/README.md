# Cloth Crafter

Android marketplace built with Flutter, Riverpod, GoRouter and Firebase. Quotes use whole Indian rupees. No payments are taken. Roles are permanent per account.

## Dress galleries and localhost

The demo portfolios include four AI-generated sample fashion images. Ravi shows the emerald Anarkali and indigo dress. Iris Studio shows the rose lehenga and burgundy gown. Tap a photo to zoom. These are illustrative samples only.

After starting the emulators and seeding demo users below, run `flutter run -d chrome --web-port=5000`. The web demo connects to the local Firebase emulators automatically. To restore just the sample photos to existing demo accounts, run `node tool/photos.mjs` after installing the tool dependencies.

## Local demo

Use Flutter 3.35.7 (Dart 3.9), Android SDK 36, JDK 21, Node 22 and Firebase CLI 14.12.1. Start in the project directory.

```sh
flutter pub get
npx --yes firebase-tools@14.12.1 emulators:start --only auth,firestore,storage --project demo-cloth
```

Keep that terminal open. In another terminal run the demo smoke test to create three accounts, exercise the rules and seed sample orders and applications.

```sh
npm --prefix tool install
npm --prefix tool run demo
flutter run
```

Sign in as `customer@example.com`, `tailor@example.com` or `boutique@example.com`. All use `CraftDemo42!` on the emulators only. Each test run adds new records. Data disappears on emulator shutdown unless exported.

The supplied debug APK targets the Android emulator at `10.0.2.2`. It requires the three Firebase emulators on the host. For a physical Android phone over USB, use Cloth-Crafter-USB.apk or build with --dart-define=HOST=127.0.0.1. With USB debugging authorized, run adb reverse tcp:9099 tcp:9099 and repeat for 8080 and 9199 after each reconnection. Keep the emulators running and use test credentials.

## Windows workspace

For this laptop, open PowerShell in the outputs folder and run `. .\LocalTools.ps1` to load the local SDKs and enter the project. Use `firebase emulators:start --only auth,firestore,storage --project demo-cloth` if the services aren't already running. To seed the demo with the installed tools run `node ..\..\work\demo.mjs`.

Flutter 3.35.7 can misread spaces in Windows paths on repeated builds. Extract the source ZIP to a path without spaces or use this workaround from the project folder with an unused drive letter.

```powershell
subst R: (Resolve-Path ..\..).Path
Push-Location R:\outputs\cloth_crafter
try {
  . R:\outputs\LocalTools.ps1
  flutter clean
  flutter build apk --debug
} finally {
  Pop-Location
  subst R: /D
}
```

Open a fresh terminal and load LocalTools again after removing the temporary drive. The standalone ZIP uses standard Flutter and Firebase tooling and does not include the laptop's SDKs.

## Live Firebase

Register Android package `com.clothcrafter.cloth_crafter`. Enable Email/Password sign-in, create Firestore in Native mode and provision the default Storage bucket. Enable Storage access to Firestore when prompted for cross-service rules. Copy `live.example.json` to `live.json`, using your Android Firebase app's client settings. Use the bucket name without gs:// and keep DEMO false. Never put service account credentials here.

```sh
firebase login
firebase deploy --only firestore:rules,storage --project YOUR_PROJECT_ID
flutter run --dart-define-from-file=live.json
```

Deploy to a dedicated project because the rules replace existing access policies. The demo script always uses localhost.

## Checks

```sh
dart format lib test
flutter analyze
flutter test
flutter build apk --debug
```

Find a successful build at `build/app/outputs/flutter-apk/app-debug.apk`. For live builds pass the same live JSON flag. Configure release signing before distribution.

## Code map

- `lib/main.dart` initializes Firebase, handles sessions and routes, and provides shared widgets.
- `lib/profiles.dart` contains dashboards, search and profile screens.
- `lib/forms.dart` handles data entry and authenticated image uploads.
- `lib/workflows.dart` contains orders, hiring, chat and reviews.
- `tool/demo.mjs` tests the Firebase backend directly with the client SDK. It does not drive Android screens.

Public provider listings and reviews are visible to signed-in users. Customer details stay private. Orders, references, applications and chat are participant-only. Removing a portfolio item unlists it. Storage objects are immutable and require administrative cleanup if abandoned.
