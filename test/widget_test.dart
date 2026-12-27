// Replaces the default test created by `flutter create` (it refers to a MyApp that this project does not have).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:air_link_chat/main.dart';
import 'package:air_link_chat/mesh.dart';

void main() {
  testWidgets('loading screen shows the portrait artwork and progress', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoadingScreen()));

    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Starting AirLink Chat'), findsOneWidget);
  });

  testWidgets('contacts show names, reveal IDs, and can be removed', (
    tester,
  ) async {
    const contactId = '0123456789abcdef';
    var removals = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ContactsPage(
          contacts: const [
            {'id': contactId, 'nick': 'Alice', 'pub': 'hidden key'},
          ],
          onRemove: (_) async {
            removals++;
            return true;
          },
          onMessage: (_) {},
          onExchangeQr: () async => [],
        ),
      ),
    );

    expect(find.text('Alice'), findsOneWidget);
    expect(find.text(contactId), findsNothing);
    expect(find.text('Saved Contacts (1)'), findsOneWidget);
    expect(find.text('Local SQLite'), findsNothing);
    expect(find.text('Remove'), findsOneWidget);
    await tester.tap(find.text('Alice'));
    await tester.pumpAndSettle();
    expect(find.text(contactId), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(removals, 1);
    expect(find.text('No saved contacts yet.'), findsOneWidget);
  });

  testWidgets('contact message action selects the contact ID', (tester) async {
    const contactId = '0123456789abcdef';
    Map<String, Object?>? messagedContact;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder:
              (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () {
                      Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder:
                              (_) => ContactsPage(
                                contacts: const [
                                  {'id': contactId, 'nick': 'Bob'},
                                ],
                                onRemove: (_) async => false,
                                onMessage:
                                    (contact) => messagedContact = contact,
                                onExchangeQr: () async => [],
                              ),
                        ),
                      );
                    },
                    child: const Text('Open contacts'),
                  ),
                ),
              ),
        ),
      ),
    );

    await tester.tap(find.text('Open contacts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Message'));
    await tester.pumpAndSettle();

    expect(messagedContact?['id'], contactId);
    expect(messagedContact?['nick'], 'Bob');
    expect(find.text('Open contacts'), findsOneWidget);
  });

  testWidgets('welcome page shows AirLink Chat and a way to start', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: WelcomePage()));

    expect(find.text('AirLink Chat'), findsOneWidget);
    expect(find.text('Stay connected, wherever you are.'), findsOneWidget);
    expect(find.text('Start chatting'), findsOneWidget);
  });

  test('Msg survives a JSON round trip', () {
    final m = Msg(
      id: 'abc',
      from: 'f1',
      nick: 'ann',
      text: 'hi',
      to: 'f2',
      pub: 'KEY',
      ttl: 5,
      ts: 99,
    );
    final j = Msg.fromJson(m.toJson());
    expect(
      [j.id, j.from, j.nick, j.text, j.to, j.pub, j.ttl, j.ts, j.kind],
      ['abc', 'f1', 'ann', 'hi', 'f2', 'KEY', 5, 99, 'm'],
    );
  });

  test('relayed copy lowers TTL and keeps everything else', () {
    final m = Msg(id: 'x', from: 'a', nick: 'n', text: 't', pub: 'P', ttl: 7);
    final r = m.relayed();
    expect(r.ttl, 6);
    expect([r.id, r.from, r.text, r.pub], ['x', 'a', 't', 'P']);
  });

  test('private and acknowledgement copies remain relayable', () {
    final privateMsg = Msg(
      id: 'private',
      from: 'a',
      nick: 'n',
      text: 'ciphertext',
      to: 'b',
      ttl: 3,
    );
    final ack = Msg(
      id: 'ack',
      from: 'b',
      nick: 'n',
      text: 'private',
      kind: 'a',
      to: 'a',
      ttl: 3,
    );

    expect(privateMsg.relayed().to, 'b');
    expect(privateMsg.relayed().ttl, 2);
    expect(ack.relayed().kind, 'a');
    expect(ack.relayed().to, 'a');
  });

  test('public message has no recipient and a unique id generator', () {
    expect(Msg(id: '1', from: 'a', nick: 'n', text: 't').to, isNull);
    expect(newMsgId() == newMsgId(), false);
    expect(newMsgId().length, 12);
  });
}
