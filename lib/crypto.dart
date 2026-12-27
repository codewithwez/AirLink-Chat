// Identity + end-to-end encryption for private messages.
// X25519 key agreement -> HKDF-SHA256 -> AES-256-GCM.
// Your ID = first 8 bytes of SHA-256(public key), so it can't be forged.
import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Crypto {
  final _x = X25519();
  final _aes = AesGcm.with256bits();
  final _ss = const FlutterSecureStorage();
  late SimpleKeyPair kp;
  late String pubB64, id;

  Future<void> init() async {
    final priv = await _ss.read(key: 'priv'), pub = await _ss.read(key: 'pub');
    if (priv != null && pub != null) {
      kp = SimpleKeyPairData(base64Decode(priv),
          publicKey: SimplePublicKey(base64Decode(pub), type: KeyPairType.x25519),
          type: KeyPairType.x25519);
      pubB64 = pub;
    } else {
      kp = await _x.newKeyPair();
      final d = await kp.extract();
      pubB64 = base64Encode(d.publicKey.bytes);
      await _ss.write(key: 'priv', value: base64Encode(await d.extractPrivateKeyBytes()));
      await _ss.write(key: 'pub', value: pubB64);
    }
    id = await idOf(pubB64);
  }

  /// In-memory keys, for unit tests only (nothing is stored).
  Future<void> initEphemeral() async {
    kp = await _x.newKeyPair();
    pubB64 = base64Encode((await kp.extract()).publicKey.bytes);
    id = await idOf(pubB64);
  }

  Future<void> wipe() => _ss.deleteAll();

  Future<String> idOf(String pub) async {
    final h = await Sha256().hash(base64Decode(pub));
    return h.bytes.take(8).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<SecretKey> _key(String theirPub) async {
    final shared = await _x.sharedSecretKey(keyPair: kp,
        remotePublicKey: SimplePublicKey(base64Decode(theirPub), type: KeyPairType.x25519));
    return Hkdf(hmac: Hmac.sha256(), outputLength: 32)
        .deriveKey(secretKey: shared, info: utf8.encode('air-link-chat-dm'));
  }

  Future<String> encrypt(String text, String theirPub) async {
    final box = await _aes.encrypt(utf8.encode(text), secretKey: await _key(theirPub));
    return base64Encode(box.concatenation());
  }

  Future<String?> decrypt(String b64, String theirPub) async {
    try {
      final box = SecretBox.fromConcatenation(base64Decode(b64), nonceLength: 12, macLength: 16);
      return utf8.decode(await _aes.decrypt(box, secretKey: await _key(theirPub)));
    } catch (_) {
      return null;
    }
  }
}
