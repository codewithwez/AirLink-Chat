import 'package:flutter_test/flutter_test.dart';
import 'package:air_link_chat/crypto.dart';

void main() {
  test('private message round trip between two users', () async {
    final a = Crypto(), b = Crypto();
    await a.initEphemeral();
    await b.initEphemeral();
    final ct = await a.encrypt('hello from A', b.pubB64);
    expect(ct, isNot(contains('hello')));
    expect(await b.decrypt(ct, a.pubB64), 'hello from A');
  });

  test('wrong key or tampered data fails to decrypt', () async {
    final a = Crypto(), b = Crypto(), c = Crypto();
    await a.initEphemeral();
    await b.initEphemeral();
    await c.initEphemeral();
    final ct = await a.encrypt('secret', b.pubB64);
    expect(await c.decrypt(ct, a.pubB64), isNull);
    expect(await b.decrypt('${ct.substring(0, ct.length - 4)}AAAA', a.pubB64), isNull);
  });

  test('ID is derived from the public key', () async {
    final a = Crypto();
    await a.initEphemeral();
    expect(a.id.length, 16);
    expect(await a.idOf(a.pubB64), a.id);
  });
}
