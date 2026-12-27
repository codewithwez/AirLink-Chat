# AirLink Chat

AirLink Chat is a Flutter messaging app built around nearby Bluetooth Low Energy (BLE). It keeps a local message queue when nobody is reachable, forwards messages across the mesh when peers reconnect, and can use Firebase as an internet fallback for private conversations.

![AirLink Chat app icon](assets/branding/airlink_app_icon.png)

**Version:** 1.0.0 (build 3) · **Flutter:** 3.29+ · **Dart:** 3.7+

## Highlights

- Nearby public chat over a BLE mesh, including TTL-limited relaying and packet fragmentation.
- Private text and voice messages protected end-to-end with X25519, HKDF-SHA256, and AES-256-GCM.
- Store-and-forward: outgoing messages are saved locally and retried when a BLE peer becomes available; private messages can also use Firebase when configured.
- Contact exchange by QR code without internet, or by AirLink ID using the Firebase profile directory.
- Local message history, contacts, unread counts, delivery state, search, and a queued-message filter.
- Voice notes up to 10 seconds and 20 KiB.

## Screens and navigation

The bottom navigation has four main screens:

| Screen | What it does |
|---|---|
| **Messages** | Lists local conversations; search messages, filter queued conversations, see unread counts and delivery state, and start a conversation. |
| **Nearby** | Shows Bluetooth/permission/scanning status, the mesh radar, direct GATT peers, discovered AirLink contacts, and unidentified nearby devices. |
| **Channels** | Opens **Everyone**, the public nearby chat, and **Contacts**, the saved-contact list. |
| **Settings** | Shows/copies your AirLink ID, changes your nickname, shares or scans a contact QR, adds a contact by ID, displays app information, and wipes local data. |

Other views:

- **Loading:** branded startup artwork while Firebase initializes, then the Messages dashboard.
- **Conversation:** public or private thread with pending/sent/delivered state, route indication, voice-note playback/recording, and chat actions.
- **Contacts:** reveal a saved contact's ID, message them, remove them, or exchange QR codes.
- **Scan contact QR:** camera view that reads the AirLink contact payload.

The [loading artwork](assets/branding/airlink_loading_screen.png) and [app icon](assets/branding/airlink_app_icon.png) are in `assets/branding/`.

## App screenshots

Real-device captures, with personal names, IDs, and message text anonymized for privacy.

| Startup | Messages | Nearby |
|---|---|---|
| <img src="assets/screenshots/startup-splash.png" alt="AirLink Chat startup screen" width="180"> | <img src="assets/screenshots/messages.png" alt="Messages screen" width="180"> | <img src="assets/screenshots/nearby.png" alt="Nearby BLE screen" width="180"> |

| Everyone chat | Contacts | Settings |
|---|---|---|
| <img src="assets/screenshots/everyone-chat.png" alt="Everyone public chat" width="180"> | <img src="assets/screenshots/contacts.png" alt="Saved contacts screen" width="180"> | <img src="assets/screenshots/settings.png" alt="Settings screen" width="180"> |

| Offline queue |
|---|
| <img src="assets/screenshots/offline-queue.png" alt="Offline queued messages" width="180"> |

## Demo walkthrough

See [DEMO.md](DEMO.md) for step-by-step walkthroughs of first launch, offline BLE chat, multi-hop relay, private messaging, offline queue/reconnect, Firebase fallback, contacts/QR, voice notes, and data management.

## Technology stack

| Area | Technology |
|---|---|
| App and UI | Flutter / Dart, Material |
| Nearby transport | `bluetooth_low_energy` BLE GATT central + peripheral, with Android connection arbitration |
| Mesh framing | `lib/mesh.dart`, `lib/framing.dart`: flooding, duplicate suppression, fragmentation/reassembly, and TTL |
| Local persistence | SQLite via `sqflite` and `path` |
| Identity and private-message cryptography | `cryptography` (X25519, HKDF-SHA256, AES-256-GCM); private key in `flutter_secure_storage` |
| Internet fallback | Firebase Core, anonymous Firebase Authentication, Cloud Firestore |
| Contact exchange | `qr_flutter` and `mobile_scanner` |
| Voice notes | `record`, `audioplayers`, and `path_provider` |
| Permissions and app runtime | `permission_handler`, `wakelock_plus` |
| Automated tests | `flutter_test`, `sqflite_common_ffi` |

Dependency versions are maintained in [`pubspec.yaml`](pubspec.yaml).

## Message delivery and privacy

1. Outgoing messages are saved to the local SQLite database before routing.
2. Public messages are broadcast and relayed over BLE with a maximum TTL of 7. Public messages are **not encrypted** and are not sent through Firebase.
3. Private message contents are encrypted for the recipient. BLE mesh is attempted when the recipient is known; an available Firebase inbox is the fallback. Intermediate BLE peers relay ciphertext and cannot decrypt it.
4. If there is no route, the message remains pending. A newly available BLE peer triggers an immediate retry; a periodic retry also runs while the app is active.
5. The receiver stores the message locally and acknowledges it. The sender displays pending, sent, or delivered state; a cloud route is also indicated.
6. Firebase private inbox messages are deleted after fetch and have a seven-day expiry field. Public profiles expose nickname and public key to authenticated app users.

AirLink IDs are derived from the public key. Private keys are stored using platform secure storage. Private conversation history is stored locally in the app database; end-to-end encryption protects private messages in transit and in the cloud, not the local message database.

## Project layout

| Path | Purpose |
|---|---|
| `lib/main.dart` | App startup, navigation, screens, and chat interactions |
| `lib/mesh.dart` | BLE discovery, links, peer identity, mesh routing, and message relay |
| `lib/framing.dart` | BLE frame splitting and reassembly |
| `lib/hub.dart` | Message persistence, encryption/routing, acknowledgements, and retry policy |
| `lib/crypto.dart` | AirLink identity and private-message cryptography |
| `lib/store.dart` | SQLite schema and local messages/contacts/settings |
| `lib/cloud.dart` | Anonymous Firebase auth and Firestore profiles/inboxes |
| `lib/voice_note.dart` | Voice-note encoding limits and payload helpers |
| `firestore.rules` | Firestore authorization and message-size constraints |
| `test/` | Unit, database, framing, crypto, and widget tests |
| `platform/` | Reference Android permissions and iOS plist entries |

## Requirements and setup

- Flutter 3.29 or newer and Dart 3.7 or newer.
- Android minimum SDK 24. BLE needs real phones; an Android emulator cannot validate phone-to-phone BLE.
- iOS BLE builds require macOS, Xcode, an Apple signing setup, and physical iPhones for BLE testing.

From a clone of this repository:

```sh
flutter pub get
flutter run
```

Bluetooth-only operation does not require Firebase. Android Firebase client configuration is currently present in this project. The checked-in FlutterFire options are configured for **Android only**; Firebase calls on other platforms fall back to BLE-only behavior until that platform is configured.

To configure Firebase for your own project or enable iOS cloud fallback:

1. Create a Firebase project and register each platform app.
2. Enable **Anonymous** sign-in and create a Firestore database.
3. Install/configure FlutterFire CLI, then run `flutterfire configure` from the project root. For Android, ensure the generated `google-services.json` is in `android/app/`; for iOS, add the generated `GoogleService-Info.plist` to the Runner target in Xcode.
4. Publish this project's [`firestore.rules`](firestore.rules) (or rules reviewed for your own deployment).
5. Optionally configure a Firestore TTL policy for collection group `msgs`, field `exp`.

Firebase client configuration is not a server credential. Do not add Firebase service-account JSON files, private keys, signing keystores, or other server secrets to the repository. Restrict API keys where applicable and keep Firestore rules enabled.

## Run checks and build

```sh
flutter analyze
flutter test
```

Build Android ABI-split release APKs:

```sh
flutter build apk --release --split-per-abi
```

Output files are written under `build/app/outputs/flutter-apk/`. The current Android release build uses the debug signing key for direct testing; it is **not** signed for Play Store or other production distribution. Set a unique application ID and configure a private release key before publishing.

See [TESTING.md](TESTING.md) for automated tests and the two-/three-phone manual test checklist.

## Current limitations

- The BLE mesh is intended to run while the app is active. Mobile operating systems may restrict BLE work in the background.
- Internet fallback requires Firebase setup, authentication, published rules, and internet connectivity. It does not provide push notifications.
- Contact lookup by ID requires internet; QR contact exchange works offline.
- Public chat is nearby BLE only and unencrypted.
- The repository's current Firebase options configure Android only. Configure iOS separately before expecting Firebase fallback there.
- A debug-signed release APK is suitable for local testing, not for store publication.
