# Cloth Crafter Online · Android 1.2.0

[Download the signed Android APK](https://github.com/garganurag2005/Cloth-Crafter-Flutter/raw/refs/heads/main/Cloth-Crafter-Online-1.2.0.apk) · [Download the source ZIP](./Cloth-Crafter-Online-1.2.0-source.zip) · [Developer setup](./cloth_crafter/README.md)

Cloth Crafter connects customers, tailors and boutiques. Customers can request custom clothing, compare a quote with a delivery date, chat about an order and review delivered work. Boutiques can post openings and manage tailor applications.

## Use the online app

1. Install **Cloth-Crafter-Online-1.2.0.apk** on each Android phone and open **Cloth Crafter Online**.
2. Choose **Create an account** on the first phone. Select your role carefully because it is permanent for that account.
3. On another phone, choose **Sign in** with the same email and password.

The online app works over Wi-Fi or mobile data without a laptop or USB connection. Demo accounts, portfolios and orders stay in the local emulator. The older USB and debug APKs are for local testing only.

## For developers

Open the [Flutter project](./cloth_crafter/) for the current source, Firebase rules, tests and setup guide. The signed APK uses Firebase Authentication and Cloud Firestore. Compressed photos are limited to 900 KB each. The app records agreed quotes in whole Indian rupees and does not collect payments.

The online package is `com.clothcrafter.cloth_crafter.online`. The APK is stored with Git LFS. Its SHA-256 checksum is `7afb0516aed57a23bc08df7d189b65b3097ff753abadb0ca736da0b051a16ca9`.

