# Cloth Crafter Online · Android 1.7.0

[Download the signed Android APK](https://github.com/garganurag2005/Cloth-Crafter-Flutter/raw/refs/heads/main/Cloth-Crafter-Online-1.7.0.apk) · [Download the source ZIP](./Cloth-Crafter-Online-1.7.0-source.zip) · [Developer setup](./cloth_crafter/README.md)

Cloth Crafter connects customers, tailors and boutiques. Customers can request custom clothing, compare a quote with a delivery date, chat about an order and review delivered work. Boutiques can post openings and manage tailor applications.

The Android APK download is 103.84 MB (99.0 MiB). [Open the website](https://cloth-crafter.web.app/).

## Voice messages and calls on Android

Install v1.7.0 on both phones. Open the same order or job application and scroll to **Conversation**. Allow microphone access when prompted.

- Tap **Voice message**, record up to 20 seconds, then tap **Stop**. Listen before choosing **Send voice** or discard the recording.
- Tap **Voice call** while both people have the chat open. The other person can answer or decline. During a call, either person can mute their microphone or hang up.

Calls use a direct WebRTC connection. There is no background ringing or TURN relay, so some networks may block calls. See the [setup and privacy notes](./cloth_crafter/README.md#voice-messages-and-live-calls).

## Location and photo choices

Tailors and boutiques can save a shop address visible to signed-in users. Customers can tap **Get directions** on the maker profile or order to open Google Maps.

On the dashboard, tap **Edit location**, then **Use my location** to fill in the city on Android, or type it manually. The app requests approximate location and saves only the city when you submit the form.

**Add photo** lets you choose **Allow only while using this app**, **Ask every time**, or **Don't allow**. Use **Change photo permission** to update your choice. Only selected photos are shared with the app.

## Explore sample outfits

In Discover, tap the emerald Anarkali, indigo dress, rose lehenga or burgundy gown to see suggested fabric, measurements, care and example stitching costs. Choose **Use this design** and select a maker to request a quote.

## Use the online app

1. Install **Cloth-Crafter-Online-1.7.0.apk** on each Android phone and open **Cloth Crafter Online**.
2. Choose **Create an account** on the first phone. Select your role carefully because it is permanent for that account.
3. On another phone, choose **Sign in** with the same email and password.

The online app works over Wi-Fi or mobile data without a laptop or USB connection. Demo accounts, portfolios and orders stay in the local emulator. The older USB and debug APKs are for local testing only.

## For developers

Open the [Flutter project](./cloth_crafter/) for the current source, Firebase rules, tests and setup guide. The signed APK uses Firebase Authentication and Cloud Firestore. Compressed photos are limited to 900 KB each. The app records agreed quotes in whole Indian rupees and does not collect payments.

The online package is `com.clothcrafter.cloth_crafter.online`. The APK is stored with Git LFS. Its SHA-256 checksum is `3bd9a0be99c7e6d9a86e71b326cc881eb7c4f1dd51c90c6ad66f669d6e70f1e0`.

