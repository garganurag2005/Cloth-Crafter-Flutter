# Cloth Crafter

Android marketplace built with Flutter, Riverpod, GoRouter and Firebase. Quotes use whole Indian rupees. No payments are taken. Roles are permanent per account.

## Dress galleries and localhost

The demo portfolios include four AI-generated sample fashion images. Ravi shows the emerald Anarkali and indigo dress. Iris Studio shows the rose lehenga and burgundy gown. Tap a photo to zoom. These are illustrative samples only.

After starting the emulators and seeding demo users below, run `flutter run -d chrome --web-port=5000`. The web demo connects to the local Firebase emulators automatically. To restore just the sample photos to existing demo accounts, run `node tool/photos.mjs` after installing the tool dependencies.

## Local demo

Use Flutter 3.35.7 (Dart 3.9), Android SDK 36, JDK 21, Node 22 and Firebase CLI 14.12.1. Start in the project directory.

```sh
flutter pub get
npx --yes firebase-tools@14.12.1 emulators:start --config firebase.demo.json --only auth,firestore,storage --project demo-cloth
```

Keep that terminal open. In another terminal run the demo smoke test to create three accounts, exercise the rules and seed sample orders and applications.

```sh
npm --prefix tool install
node tool/demo.throttled.mjs
flutter run
```

Sign in as `customer@example.com`, `tailor@example.com` or `boutique@example.com`. All use `CraftDemo42!` on the emulators only. Each test run adds new records. Data disappears on emulator shutdown unless exported.

The supplied debug APK targets the Android emulator at `10.0.2.2`. It requires the three Firebase emulators on the host. For a physical Android phone over USB, use Cloth-Crafter-USB.apk or build with --dart-define=HOST=127.0.0.1. With USB debugging authorized, run adb reverse tcp:9099 tcp:9099 and repeat for 8080 and 9199 after each reconnection. Keep the emulators running and use test credentials.

## Windows workspace

For this laptop, open PowerShell in the outputs folder and run `. .\LocalTools.ps1` to load the local SDKs and enter the project. Use `firebase emulators:start --config firebase.demo.json --only auth,firestore,storage --project demo-cloth` if the services aren't already running. To seed the demo with the installed tools run `node tool/demo.throttled.mjs`.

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

## Online Android edition

Install Cloth-Crafter-Online.apk on each phone and open **Cloth Crafter Online**. Sign up once, then use the same email and password on other devices. Local emulator accounts and photos do not transfer. Keep the old demo app only for testing. The online edition does not require USB, localhost or the laptop.

The release package is com.clothcrafter.cloth_crafter.online. For a separate deployment register that package, enable Email/Password authentication and create the default Firestore database in Native mode. Copy live.example.json to live.json and replace the placeholders with the Firebase client settings. Keep DEMO false. Do not supply service account credentials. Never commit signing keys or passwords.

This edition uses PHOTO_DOCUMENTS=true to store compressed images as separate Firestore documents limited to 900,000 bytes each. The order owner and assigned provider can read reference photos. Signed-in users can read portfolio photos. Use a smaller photo if the compressed file is too large. The original Storage backend is available by setting PHOTO_DOCUMENTS=false with a provisioned bucket and deploying storage.rules. Switching backends does not migrate old files.

Deploy to a dedicated project. Configure CC_STORE as the path to a private PKCS12 signing keystore with alias clothcrafter, and CC_PASSWORD as its password for the build session. Keep a secure backup of the same signing key for future upgrades.

```sh
firebase login
firebase deploy --only auth,firestore:rules --project YOUR_PROJECT_ID
flutter build apk --release --dart-define-from-file=live.json --build-number=2 --build-name=1.1.0
```

The local web demo and USB APKs still use Firebase emulators. Never enter production credentials into those versions.

## Checks

```sh
dart format lib test
flutter analyze
flutter test
flutter build apk --debug
```

Find a successful build at `build/app/outputs/flutter-apk/app-debug.apk`. For live builds pass the same live JSON flag. Use the online edition instructions for release builds.

## Code map

- `lib/main.dart` initializes Firebase, handles sessions and routes, and provides shared widgets.
- `lib/profiles.dart` contains dashboards, search and profile screens.
- `lib/forms.dart` handles data entry and authenticated image uploads.
- `lib/workflows.dart` contains orders, hiring, chat and reviews.
- `tool/demo.throttled.mjs` tests the Firebase backend directly with the client SDK. It does not drive Android screens.

Public provider listings and reviews are visible to signed-in users. Customer details stay private. Orders, references, applications and chat are participant-only. Removing a portfolio item unlists it. Storage objects are immutable and require administrative cleanup if abandoned.

## Version 1.2.0

Discovery searches loaded results with a 320 ms delay. Load more expands the live window by 16 documents. Chat starts with the latest 16. Android attempts WebP on a background worker and keeps the smaller file. Online portfolio photos have a 12-entry memory cache cleared on logout. Private references bypass that cache.

For the local emulator use firebase.demo.json and tool/demo.throttled.mjs together. They test a one-second per-sender cooldown on each conversation. The live APK enforces a UI cooldown. Live rules remain compatible with older clients. The alternate rules require all clients to use --dart-define=CHAT_LIMIT=true first. Never deploy the alternate rules while older clients still need to send messages.

For a local web preview run flutter build web --no-web-resources-cdn and node tool/serve.mjs with Node 22. The preview caches the build in memory and serves Brotli to compatible browsers. After a successful rebuild run New-Item build/web/.ready -ItemType File -Force in PowerShell. Missing or empty entry files keep the previous preview in memory until restart. This check does not detect runtime errors or roll back Android installations.

## Dress inspiration in 1.2.1

From a customer account open Discover and tap a photo. Pinch to zoom. Each illustrated design includes occasion, fabric suggestions, styling, care, measurements and example stitching estimates in INR. Select Use this design, choose an available maker and request the outfit. Enter measurements with units and the preferred date before submitting. Keep the sample code at the start of the instructions so both participants on 1.2.1 can see the image. The four bundled images work without a separate photo download. The maker confirms the actual quote and delivery date.

## Android city detection (1.5.0)

New profile setup offers to find the city. Existing profiles, job creation and customer search have a Use my location button. Continue requests approximate foreground location when Android has not granted it yet. The Android geocoder resolves a city or district. Verify the result before saving. Coordinates are not written to Firebase. Only the city text is submitted when the form is saved. Provider and job cities are visible to signed-in users. Manual entry is available on every platform. Web uses manual entry.

## Photo consent (1.5.2)

Add photo asks before opening the system picker. Allow only while using this app lasts until the app goes into the background or signs out. Opening the system picker itself does not reset it. Ask every time prompts again on the next selection. Don't allow blocks new selections until Change photo permission is used. This is an app preference, not access to the entire gallery.
## Voice messages and live calls

Open an order or job application and scroll to Conversation. Choose Voice message, grant microphone access, then stop and preview the recording before sending. Clips stop after 20 seconds. Only chat participants can access the saved WAV files through Firestore rules. Each second uses about 32 KB of document data. Older clients display the text "Voice message".

For live audio, both participants need to keep the same conversation open on updated clients. Choose Voice call, then Answer on the other device. Use Mute or Hang up during the call. On Android, leaving the app ends the call. Unanswered invitations expire after 45 seconds and a call lasts up to one hour. There are no background notifications. WebRTC uses Google's public STUN service for direct connections. Participants may learn each other's network addresses. There is no TURN relay, so some networks cannot connect. The app does not record calls. Firestore stores the connection details until hangup or replacement of a stale call.

Deploy the matching Firestore rules before testing. Use two accounts in an order or application. Check recording, playback, decline, answer, mute and hangup on the target devices. For the web, use HTTPS or localhost for microphone access.
