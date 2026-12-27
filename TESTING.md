# Testing Air Link Chat

## A. Automated (on your computer, no phones needed)
```
flutter pub get
flutter analyze        # must finish with "No issues found" (info-level lints are OK)
flutter test           # framing, crypto and message-format tests
```
If `flutter analyze` reports errors, they are mismatches with the installed package versions: send me the text.

## B. Manual checklist (2 real phones, A and B; a 3rd phone C for multi-hop)
Tick each line. "Expect" is the result that proves the feature works.

| # | Do this | Expect |
|---|---|---|
| 1 | Open app on A and B with Bluetooth and Location on; grant the requested Nearby devices and Location permissions | status changes from "Waiting for Bluetooth" to "Mesh online"; within ~20 s each shows `1+ links` and people icon shows 1 |
| 2 | A sends a public message | appears on B (green) and on A (orange) with ✓ |
| 3 | Send a 200-character message | arrives complete (tests frame splitting) |
| 4 | People icon → pick the other phone → send private message | arrives on the other phone in purple; sender shows ✓✓ within seconds |
| 5 | Close and reopen the app on A | old messages are still there (SQLite) |
| 6 | B is viewing another chat, A sends | B sees a "New … message" banner and "N new" badge in the people list; badge clears when the chat is opened |
| 7 | Menu → Change nickname on A | B sees the new name within ~15 s |
| 8 | Menu → Clear this chat | messages in that chat disappear on this phone only |
| 9 | **Firebase on**, both phones online: copy A's ID (people icon), on B use *Add contact by ID* | "Contact added"; status bar shows `cloud on` |
| 10 | Turn Bluetooth OFF on both (keep internet), B sends private message to A | B shows ⏳ → ✓ ☁ ; A receives it; B then shows ✓✓ ☁ |
| 11 | Firebase console → Firestore: watch `inbox/<A's id>/msgs` while step 10 runs | a document appears, then disappears after A fetches it; its `ct` field is unreadable ciphertext |
| 12 | Turn off internet and Bluetooth on B, send to A | message stays ⏳; turn internet on: it goes through by itself |
| 13 | Deny Bluetooth permission on a fresh install | status "Bluetooth permission denied" and an *Open settings* button |
| 14 | Place A — B — C in a line with A and C out of direct range. Send a public message from A to C. For a private test, ensure A already has C's public key/contact, disable internet, and send A-to-C. | Public arrives through B. The encrypted private message can also relay through B when C is known to A; B cannot decrypt it. |
| 15 | Menu → Wipe all data (confirm) | app closes; reopening gives a new ID and empty history; the old profile is gone from `profiles` in the console |
| 16 | With internet off, queue a private message while B is unavailable, then bring B back into BLE range while both apps are open | A retries when B's BLE identity becomes available; the message leaves pending without waiting for the 10-second retry. |

## D. Database checks

### D1. Local database (SQLite), automatic
```
flutter test test/store_test.dart
```
13 tests on an in-memory SQLite: table creation, duplicate-ID protection, pending/sent/delivered status, the retry queue, unread counts, quotes/Urdu/emoji/SQL-looking text, the **newest 300 messages stay visible** (regression test), clear chat, wipe, contacts, settings, and **data surviving a close and reopen**. Needs no phone. With `sqflite_common_ffi` 2.4+ SQLite is bundled; on an older SDK on Linux install it once: `sudo apt-get install libsqlite3-0 libsqlite3-dev`.

### D2. Firebase security rules (Firebase console, no code)
Firestore Database -> Rules -> **Rules Playground**. First create `profiles/B` in the console with field `uid` = `userB`. Then simulate:

| # | Operation | Signed in as | Data | Expect |
|---|---|---|---|---|
| 1 | get `/profiles/B` | not signed in | | Denied |
| 2 | get `/profiles/B` | any user | | Allowed |
| 3 | update `/profiles/B` | uid `userC` | `{uid:'userC'}` | Denied |
| 4 | update `/profiles/B` | uid `userB` | `{uid:'userB', nick:'x'}` | Allowed |
| 5 | create `/inbox/B/msgs/m1` | uid `userA` | `{to:'B', from:'A', ct:'abc', ts:1}` | Allowed |
| 6 | create `/inbox/B/msgs/m2` | uid `userA` | same but `to:'C'` | Denied |
| 7 | create `/inbox/B/msgs/m3` | uid `userA` | no `ct` field | Denied |
| 8 | get `/inbox/B/msgs/m1` | uid `userA` | | Denied (A does not own profile B) |
| 9 | get `/inbox/B/msgs/m1` | uid `userB` | | Allowed |
| 10 | delete `/inbox/B/msgs/m1` | `userA` / `userB` | | Denied / Allowed |

### D3. Firebase with real phones
Checklist steps 9-12 above. In the console also confirm: `profiles/<id>` appears for each phone; inbox documents contain only unreadable `ct` text and disappear after delivery; after *Wipe all data* the profile document is gone.

## C. If something fails
- Nothing found nearby: check Bluetooth and Location are on, grant Nearby devices and Location permissions, and set battery saver to "No restrictions"; use the nRF Connect app to see if the phone advertises UUID `f47b5e2d-4a9e-…`.
- `cloud off` stays off: check Anonymous sign-in is enabled, rules are published, `flutterfire configure` was run, and the phone has internet.
- Send me: the failing step number, the status bar text, and any red error from `flutter run`.
