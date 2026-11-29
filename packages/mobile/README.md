# cryptavault_mobile

CryptaVault zero-knowledge Flutter client for Android, iOS, Linux, and Web. It is a full client, not a web wrapper: PBKDF2 and AES-GCM `CVW1` crypto run on the device, and the API receives only ciphertext, wrapped keys, sealed manifests, and policy.

## Features

- Register/login with a locally derived auth verifier; vault check under `cryptavault:verifier:v1`.
- Upload/download with profile and folder selection, SHA-256 verification, version lists, search, trash/restore/permanent delete.
- Shares with recipient email, auto-assigned/custom 8-digit PIN, optional password, expiry, max uses, client-side QR, native share sheet, PIN change, regeneration, revocation, and **Shared with me**.
- Share viewer for pasted links and Android deep links; exact original filename from the URL fragment.
- Workspaces, dashboard, status/diagnostics, crypto self-test, and admin user/flag controls.
- Tokens in `flutter_secure_storage`; share capabilities stored locally, never on the server.

## Flutter environment

On this machine Flutter is permanently installed at `~/.local/share/rd-flutter` and added to fish, bash, and profile startup files. On a fresh machine, follow [docs/install.md](../../docs/install.md).

```bash
flutter --version          # verified with Flutter 3.47+/Dart 3.13+
flutter doctor
flutter doctor --android-licenses
```

## Build and test

```bash
cd packages/mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build web --release
flutter build linux --release

adb devices
adb -s <device-serial> install -r build/app/outputs/flutter-apk/app-release.apk
```

The APK is at `build/app/outputs/flutter-apk/app-release.apk`. Flutter tests include live-API interop when the API is running.

## Connection and deep links

The default server URL is `https://cryptavault.dhruvmulani.com`. For a local or LAN API, change it under **Settings → Connection**; a phone cannot reach the host via `localhost`. Android share links are handled by the `com.cryptavault/deeplink` method channel, so opening a full share URL launches the app and its viewer.

## Layout

```text
lib/
├── main.dart, app.dart               # bootstrap and themed MaterialApp
├── models/types.dart                 # API/container models
├── services/crypto_service.dart      # CVW1 container + PBKDF2/AES-GCM helpers
├── services/api_service.dart         # FastAPI client
├── services/preferences_service.dart # secure token store + share capabilities
├── state/vault_provider.dart         # auth/master-key/workspace state
└── screens/                          # auth, vault, shares, share viewer, status, settings
```

See [docs/portal.md](../../docs/portal.md) for web/app sharing parity and [docs/security_model.md](../../docs/security_model.md) for the zero-knowledge boundary.
