# AirLink Chat demo walkthrough

Use two physical phones, **A** and **B**. For multi-hop, use a third phone **C**. Keep AirLink Chat open on the devices during BLE demonstrations. BLE range and discovery time vary by phone and environment.

## 1. First launch and permissions

1. Install and open the app on both phones.
2. Wait for the branded loading artwork to finish; the app opens to **Messages**.
3. Allow the Bluetooth/Nearby Devices permissions requested by the operating system. On Android versions that request Location for BLE scanning, enable Location as well.
4. Open **Nearby** and confirm scanning is active. Keep the phones close until they identify each other.
5. Check the connection summary for BLE links and the Nearby screen for direct peers.

**Expected:** both devices can discover one another; an unavailable permission is reported with an action to open system settings.

## 2. Public offline message

1. Turn off Wi-Fi and cellular data on both phones; leave Bluetooth enabled.
2. On A, open **Channels → Everyone** and send a short message.
3. On B, open **Channels → Everyone**.

**Expected:** the message arrives over BLE, with a sent state on A. Public messages are not encrypted.

## 3. Private message and delivery acknowledgement

1. With both phones nearby, open **Nearby** and add the discovered peer as a contact, or exchange contact QR codes (see section 7).
2. Open a new conversation with that contact and send a private message.
3. Check B for the message, then check A for the delivery acknowledgement.

**Expected:** the recipient sees the decrypted message and the sender moves from pending/sent to delivered. Private content is end-to-end encrypted.

## 4. Mesh relay (three phones)

1. Place B between A and C so A and C can each reach B, but cannot directly reach one another.
2. Keep the app open and Bluetooth enabled on all phones.
3. Send a public **Everyone** message from A.
4. For a private relay test, make sure A has C saved with C's public key before taking the phones offline; then send a private message to C from A.

**Expected:** B forwards BLE mesh traffic. A sees C as reachable only when C's identity has propagated through the mesh. The private payload stays encrypted while B relays it.

## 5. Offline store-and-forward and BLE reconnect

1. With A and B paired and offline from the internet, move B out of BLE range or stop its app.
2. Send a private message from A to B. Make sure the recipient's contact key is already saved so the message can be encrypted.
3. Confirm the conversation is marked **QUEUED** or pending in Messages.
4. Bring B back into range and reopen the app if needed.

**Expected:** A retries as soon as a BLE peer is identified; the message should leave the pending queue and reach B without waiting for the periodic retry. The app also retries periodically while active.

## 6. Firebase fallback

This demo requires Firebase configured on both phones and internet access.

1. Configure Firebase, enable Anonymous Authentication, publish `firestore.rules`, and launch both phones online.
2. Add the other phone by AirLink ID using **Settings → Add contact by ID**.
3. Turn Bluetooth off on both phones while keeping internet on.
4. Send a private message from one phone to the other.

**Expected:** the private message uses the Firebase inbox and is acknowledged after delivery. Firestore stores ciphertext, not the private plaintext. Public messages do not use the Firebase fallback.

## 7. Contacts and QR exchange

1. On A, open **Settings → Share contact QR**.
2. On B, open **Settings → Scan contact QR** and scan A's code.
3. Open **Channels → Contacts**. Tap the contact name to reveal the AirLink ID.
4. Use **Message** to open the private conversation or **Remove** to remove the saved contact.
5. Alternatively, use **Add contact by ID** while online to find a profile through Firebase.

**Expected:** QR exchange adds the contact without internet. Removing a contact hides it from the saved list but keeps local conversation history.

## 8. Voice note

1. Open a public or private conversation.
2. Tap the microphone, record a short note, stop, and send it.
3. Tap the play control on the received note.

**Expected:** the receiver can play the note. Notes are limited to 10 seconds and 20 KiB; private voice-note payloads follow the private-message encryption and routing path.

## 9. Messages screen and local data

1. Send a few messages and return to **Messages**.
2. Search by contact or message text; use **Queued** to filter conversations that have pending messages.
3. Open a conversation, then return to Messages.
4. Close and reopen the app.
5. In a conversation, use the menu to **Clear this chat**. For a full reset, use **Wipe all data** and confirm.

**Expected:** local history remains after normal app restarts. Clear chat affects the selected local conversation. Wipe all data deletes local messages, contacts, and identity keys; it also attempts to delete the Firebase profile.

## 10. Screenshot gallery

These are real-device captures. Personal names, AirLink IDs, and message text have been anonymized for privacy.

| Startup | Messages | Nearby |
|---|---|---|
| <img src="assets/screenshots/startup-splash.png" alt="AirLink Chat startup screen" width="180"> | <img src="assets/screenshots/messages.png" alt="Messages screen" width="180"> | <img src="assets/screenshots/nearby.png" alt="Nearby BLE screen" width="180"> |

| Everyone chat | Contacts | Settings |
|---|---|---|
| <img src="assets/screenshots/everyone-chat.png" alt="Everyone public chat" width="180"> | <img src="assets/screenshots/contacts.png" alt="Saved contacts screen" width="180"> | <img src="assets/screenshots/settings.png" alt="Settings screen" width="180"> |

| Offline queue |
|---|
| <img src="assets/screenshots/offline-queue.png" alt="Offline queued messages" width="180"> |
