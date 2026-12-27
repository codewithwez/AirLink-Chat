// Firebase backend: anonymous auth + Firestore.
//   profiles/{id}  -> {uid, nick, pub, seen}      (so people can find your key)
//   inbox/{recipientId}/msgs/{msgId} -> {to, from, nick, k, ct, p, ts, exp}  (encrypted, deleted once fetched)
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'mesh.dart';

const _t = Duration(seconds: 8);

class Cloud {
  final String myId;
  bool ready = false;
  StreamSubscription? _sub;
  Cloud(this.myId);

  Future<void> init(String nick, String pub) async {
    try {
      final auth = FirebaseAuth.instance;
      final user = auth.currentUser ?? (await auth.signInAnonymously().timeout(_t)).user!;
      await FirebaseFirestore.instance.doc('profiles/$myId').set({
        'uid': user.uid, 'nick': nick, 'pub': pub,
        'seen': FieldValue.serverTimestamp(),
      }).timeout(_t);
      ready = true;
    } catch (_) {
      ready = false; // offline or Firebase not configured: mesh still works
    }
  }

  Future<void> put(Msg m) => FirebaseFirestore.instance.doc('inbox/${m.to}/msgs/${m.id}').set({
        'to': m.to, 'from': m.from, 'nick': m.nick, 'k': m.kind, 'ct': m.text,
        'p': m.pub, 'ts': m.ts,
        'exp': Timestamp.fromDate(DateTime.now().add(const Duration(days: 7))),
      }).timeout(const Duration(seconds: 6));

  Future<void> setNick(String nick) async {
    if (!ready) return;
    try {
      await FirebaseFirestore.instance.doc('profiles/$myId').update({'nick': nick}).timeout(_t);
    } catch (_) {}
  }

  Future<void> deleteProfile() async {
    try {
      await _sub?.cancel();
      await FirebaseFirestore.instance.doc('profiles/$myId').delete().timeout(_t);
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> profile(String id) async {
    if (!ready) return null;
    try {
      return (await FirebaseFirestore.instance.doc('profiles/$id').get().timeout(_t)).data();
    } catch (_) {
      return null;
    }
  }

  void listen(Future<void> Function(Msg) onMsg) {
    _sub?.cancel();
    _sub = FirebaseFirestore.instance.collection('inbox/$myId/msgs').snapshots().listen((snap) async {
      for (final c in snap.docChanges) {
        if (c.type != DocumentChangeType.added) continue;
        final d = c.doc.data()!;
        await onMsg(Msg(id: c.doc.id, from: d['from'], nick: d['nick'], text: d['ct'],
            kind: d['k'], to: myId, pub: d['p'], ttl: 0, ts: d['ts']));
        try { await c.doc.reference.delete(); } catch (_) {} // inbox is delete-after-fetch
      }
    });
  }
}
