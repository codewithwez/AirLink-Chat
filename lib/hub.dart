// Brings everything together and decides the route for each message:
//   1. recipient reachable over Bluetooth mesh -> send there
//   2. otherwise -> Firebase inbox
//   3. otherwise -> stay "pending" and retry
// Status: pending -> sent -> delivered (ack from recipient).
import 'dart:async';
import 'dart:convert';
import 'cloud.dart';
import 'crypto.dart';
import 'mesh.dart';
import 'store.dart';
import 'voice_note.dart';

class Hub {
  final store = Store();
  final crypto = Crypto();
  late final Mesh mesh;
  late final Cloud cloud;
  late final String myId;
  String nick = '';
  bool ready = false, _busy = false;
  bool _tickAgain = false;
  final updates = StreamController<void>.broadcast();
  final incoming =
      StreamController<Map<String, Object?>>.broadcast(); // new message banner

  Future<void> init() async {
    await store.open();
    await crypto.init();
    myId = crypto.id;
    nick = await store.get('nick') ?? 'anon${myId.substring(0, 4)}';
    mesh = Mesh(myId, nick, crypto.pubB64);
    cloud = Cloud(myId);
    mesh.messages.stream.listen((m) => _onIncoming(m, 'bluetooth'));
    mesh.changed.stream.listen((_) => _ping());
    mesh.peerAvailable.stream.listen((_) => _requestTick());
    ready = true;
  }

  void _ping() => updates.add(null);
  Future<void> startMesh() => mesh.start();
  void startLoops() {
    Timer.periodic(const Duration(seconds: 10), (_) => _requestTick());
    _requestTick();
  }

  void _requestTick() {
    if (_busy) {
      _tickAgain = true;
      return;
    }
    unawaited(_tick());
  }

  Future<void> setNick(String n) async {
    nick = n;
    mesh.nick = n;
    await store.put('nick', n);
    await cloud.setNick(n);
  }

  Future<void> _tick() async {
    if (_busy) {
      _tickAgain = true;
      return;
    }
    _busy = true;
    try {
      do {
        _tickAgain = false;
        try {
          for (final e in mesh.peerKeys.entries.toList()) {
            final n = mesh.peers[e.key];
            if (n != null) await store.savePeer(e.key, n, e.value);
          }
          await _retry(); // Bluetooth retries must not wait for a slow cloud sign-in
          if (!cloud.ready) {
            await cloud.init(nick, crypto.pubB64);
            if (cloud.ready) {
              cloud.listen((m) => _onIncoming(m, 'internet'));
              await _retry();
            }
          }
        } catch (_) {}
      } while (_tickAgain);
    } finally {
      _busy = false;
      _ping();
    }
  }

  Future<void> _retry() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final r in await store.unsentPublic()) {
      final m = Msg(
        id: r['id'] as String,
        from: myId,
        nick: r['nick'] as String,
        text: r['text'] as String,
        kind: r['kind'] as String? ?? 'm',
        ts: r['ts'] as int,
      );
      if (await mesh.sendMsg(m)) {
        await store.setStatus(m.id, 'sent', route: 'bluetooth');
      }
    }
    for (final r in await store.unsent()) {
      final age = now - (r['ts'] as int);
      if (r['status'] == 'pending') {
        await _deliver(r);
      } else if (r['route'] == 'bluetooth' && age > 25000) {
        await _deliver(
          r,
          forceCloud: true,
        ); // no ack over mesh -> try internet too
      }
    }
  }

  Future<String?> _route(Msg m, {bool forceCloud = false}) async {
    if (!forceCloud && mesh.reaches(m.to!)) {
      if (await mesh.sendMsg(m)) return 'bluetooth';
    }
    if (!cloud.ready) return null;
    try {
      await cloud.put(m);
      return 'internet';
    } catch (_) {
      return null;
    }
  }

  Future<String?> _pubOf(String id) async {
    final k = mesh.peerKeys[id];
    if (k != null) return k;
    final p = await store.peer(id);
    if (p != null) return p['pub'] as String;
    final prof = await cloud.profile(id);
    if (prof == null) return null;
    await store.savePeer(id, prof['nick'] ?? '?', prof['pub']);
    return prof['pub'] as String;
  }

  Future<void> _deliver(
    Map<String, Object?> r, {
    bool forceCloud = false,
  }) async {
    final peer = r['peer'] as String;
    final pub = await _pubOf(peer);
    if (pub == null) return;
    final m = Msg(
      id: r['id'] as String,
      from: myId,
      nick: nick,
      to: peer,
      text: await crypto.encrypt(r['text'] as String, pub),
      kind: r['kind'] as String? ?? 'm',
      pub: crypto.pubB64,
      ts: r['ts'] as int,
    );
    final route = await _route(m, forceCloud: forceCloud);
    if (route != null) await store.setStatus(m.id, 'sent', route: route);
  }

  Future<void> sendPublic(String text) async {
    final m = Msg(id: newMsgId(), from: myId, nick: nick, text: text);
    await store.save({
      'id': m.id,
      'peer': '*',
      'mine': 1,
      'nick': nick,
      'text': text,
      'ts': m.ts,
      'status': 'pending',
      'route': '',
    });
    if (await mesh.sendMsg(m)) {
      await store.setStatus(m.id, 'sent', route: 'bluetooth');
    }
    _ping();
  }

  Future<String?> sendPublicVoice(List<int> bytes) async {
    if (bytes.isEmpty || bytes.length > maxVoiceNoteBytes) {
      return 'Voice note must be between 1 byte and ${maxVoiceNoteBytes ~/ 1024} KB.';
    }
    final m = Msg(
      id: newMsgId(),
      from: myId,
      nick: nick,
      text: encodeVoiceNote(bytes),
      kind: 'v',
    );
    await store.save({
      'id': m.id,
      'peer': '*',
      'mine': 1,
      'nick': nick,
      'text': m.text,
      'kind': m.kind,
      'ts': m.ts,
      'status': 'pending',
      'route': '',
    });
    if (await mesh.sendMsg(m)) {
      await store.setStatus(m.id, 'sent', route: 'bluetooth');
    }
    _ping();
    return null;
  }

  /// Returns an error message, or null on success.
  Future<String?> sendPrivate(String peer, String text) async {
    if (await _pubOf(peer) == null) {
      return 'No key for this contact yet. Wait until they are nearby, or add them by ID.';
    }
    final id = newMsgId(), ts = DateTime.now().millisecondsSinceEpoch;
    final row = <String, Object?>{
      'id': id,
      'peer': peer,
      'mine': 1,
      'nick': nick,
      'text': text,
      'ts': ts,
      'status': 'pending',
      'route': '',
    };
    await store.save(row); // saved first, so nothing is lost if sending fails
    _ping();
    await _deliver(row);
    _ping();
    return null;
  }

  Future<String?> sendPrivateVoice(String peer, List<int> bytes) async {
    if (bytes.isEmpty || bytes.length > maxVoiceNoteBytes) {
      return 'Voice note must be between 1 byte and ${maxVoiceNoteBytes ~/ 1024} KB.';
    }
    if (await _pubOf(peer) == null) {
      return 'No key for this contact yet. Wait until they are nearby, or add them by ID.';
    }
    final row = <String, Object?>{
      'id': newMsgId(),
      'peer': peer,
      'mine': 1,
      'nick': nick,
      'text': encodeVoiceNote(bytes),
      'kind': 'v',
      'ts': DateTime.now().millisecondsSinceEpoch,
      'status': 'pending',
      'route': '',
    };
    await store.save(row);
    _ping();
    await _deliver(row);
    _ping();
    return null;
  }

  Future<void> _ack(Msg m) => _route(
    Msg(
      id: newMsgId(),
      from: myId,
      nick: nick,
      text: m.id,
      kind: 'a',
      to: m.from,
    ),
  );

  Future<void> _onIncoming(Msg m, String route) async {
    try {
      if (m.kind == 'a') {
        await store.setStatus(m.text, 'delivered');
        return;
      }
      if (m.kind != 'm' && m.kind != 'v') return;
      if (await store.has(m.id)) {
        if (m.to != null) await _ack(m); // our earlier ack may have been lost
        return;
      }
      var text = m.text, peer = '*';
      if (m.to != null) {
        if (m.pub == null || await crypto.idOf(m.pub!) != m.from)
          return; // key must match sender ID
        final t = await crypto.decrypt(m.text, m.pub!);
        if (t == null) return;
        text = t;
        peer = m.from;
        await store.savePeer(m.from, m.nick, m.pub!);
      }
      if (m.kind == 'v' && decodeVoiceNote(text) == null) return;
      final row = <String, Object?>{
        'id': m.id,
        'peer': peer,
        'mine': 0,
        'nick': m.nick,
        'text': text,
        'kind': m.kind,
        'ts': m.ts,
        'status': 'delivered',
        'route': route,
        'read': 0,
      };
      await store.save(row);
      incoming.add(row);
      if (m.to != null) await _ack(m);
    } catch (_) {
    } finally {
      _ping();
    }
  }

  /// Add a contact by ID using the Firebase profile (needs internet). Returns error or null.
  Future<String?> addContact(String id) async {
    id = id.trim().toLowerCase();
    if (!cloud.ready)
      return 'Cloud is offline. Check your internet and Firebase setup.';
    final prof = await cloud.profile(id);
    if (prof == null)
      return 'Not found. You need internet, and they must have opened the app online once.';
    final pub = prof['pub'] as String?;
    if (pub == null || await crypto.idOf(pub) != id) return 'Invalid profile.';
    await store.savePeer(id, prof['nick'] ?? '?', pub, restoreHidden: true);
    return null;
  }

  /// Adds a peer whose verified public key was learned over the mesh.
  Future<String?> addNearbyContact(String id) async {
    final pub = mesh.peerKeys[id];
    final peerNick = mesh.peers[id];
    if (pub == null || peerNick == null) {
      return "Waiting for this peer's identity. Try again when it is connected.";
    }
    if (await crypto.idOf(pub) != id)
      return 'This peer has an invalid identity.';
    await store.savePeer(id, peerNick, pub, restoreHidden: true);
    _ping();
    return null;
  }

  /// Adds a contact from a QR payload after verifying its public-key-derived ID.
  Future<String?> addContactFromQr(String payload) async {
    dynamic data;
    try {
      data = jsonDecode(payload);
    } on FormatException {
      return 'This is not a valid AirLink Chat contact QR code.';
    }
    if (data is! Map ||
        data['v'] != 1 ||
        data['id'] is! String ||
        data['nick'] is! String ||
        data['pub'] is! String) {
      return 'This is not a valid AirLink Chat contact QR code.';
    }

    final id = data['id'] as String;
    final nick = (data['nick'] as String).trim();
    final pub = data['pub'] as String;
    if (!RegExp(r'^[0-9a-f]{16}$').hasMatch(id)) {
      return 'This is not a valid AirLink Chat contact QR code.';
    }
    try {
      if (base64Decode(pub).length != 32 || await crypto.idOf(pub) != id) {
        return 'This contact QR code has an invalid identity key.';
      }
    } on FormatException {
      return 'This contact QR code has an invalid identity key.';
    }
    if (id == myId) return 'That QR code belongs to you.';

    await store.savePeer(
      id,
      nick.isEmpty
          ? '?'
          : nick.substring(0, nick.length > 20 ? 20 : nick.length),
      pub,
      restoreHidden: true,
    );
    return null;
  }

  Future<void> removeContact(String id) async {
    await store.removePeer(id);
    _ping();
  }

  Future<void> clearChat(String peer) async {
    await store.clearChat(peer);
    _ping();
  }

  /// Delete all local data, keys and the cloud profile. The app must be restarted afterwards.
  Future<void> wipe() async {
    await cloud.deleteProfile();
    await store.wipe();
    await crypto.wipe();
  }
}
