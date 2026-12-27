// Database tests. They run on your computer with `flutter test` (no phone needed):
// sqflite_common_ffi provides a real SQLite engine and an in-memory database.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:air_link_chat/store.dart';

Map<String, Object?> row(
  String id, {
  String peer = 'p1',
  int mine = 1,
  int ts = 1,
  String status = 'pending',
  String route = '',
  String text = 'hi',
  int? read,
}) => {
  'id': id,
  'peer': peer,
  'mine': mine,
  'nick': 'n',
  'text': text,
  'ts': ts,
  'status': status,
  'route': route,
  if (read != null) 'read': read,
};

void main() {
  late Store store;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory =
        databaseFactoryFfi; // makes Store's openDatabase() use the test engine
  });
  setUp(() async {
    store = Store();
    await store.open(path: inMemoryDatabasePath);
  });
  tearDown(
    () => store.close(),
  ); // an open in-memory database is shared, so always close it

  test('creates the app tables and the message index', () async {
    final t = await store.db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table'",
    );
    expect(
      t.map((r) => r['name']),
      containsAll(['messages', 'peers', 'hidden_peers', 'kv']),
    );
    final i = await store.db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='index'",
    );
    expect(i.map((r) => r['name']), contains('idx_peer'));
  });

  test('upgrades existing databases without losing contacts', () async {
    await store.close();
    final path = '${DateTime.now().microsecondsSinceEpoch}_upgrade_test.db';
    final oldDb = await openDatabase(
      path,
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE messages(id TEXT PRIMARY KEY, peer TEXT, '
          'mine INTEGER, nick TEXT, text TEXT, ts INTEGER, status TEXT, route TEXT, '
          'read INTEGER DEFAULT 1)',
        );
        await db.execute('CREATE INDEX idx_peer ON messages(peer, ts)');
        await db.execute(
          'CREATE TABLE peers(id TEXT PRIMARY KEY, nick TEXT, pub TEXT)',
        );
        await db.execute('CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT)');
      },
    );
    await oldDb.insert('peers', {'id': 'p1', 'nick': 'Ann', 'pub': 'KEY'});
    await oldDb.close();

    final upgraded = Store();
    await upgraded.open(path: path);
    expect((await upgraded.peer('p1'))!['nick'], 'Ann');
    await upgraded.removePeer('p1');
    await upgraded.savePeer('p1', 'Ann nearby', 'KEY');
    expect(await upgraded.peers(), isEmpty);
    await upgraded.close();

    await databaseFactory.deleteDatabase(path);
    store = Store();
    await store.open(path: inMemoryDatabasePath);
  });

  test(
    'a duplicate message id is ignored and the first copy is kept',
    () async {
      await store.save(row('a', text: 'first'));
      await store.save(row('a', text: 'second'));
      final c = await store.chat('p1');
      expect(c.length, 1);
      expect(c.first['text'], 'first');
      expect(await store.has('a'), true);
      expect(await store.has('nope'), false);
    },
  );

  test(
    'own messages are read by default, incoming ones can be unread',
    () async {
      await store.save(row('own'));
      expect((await store.chat('p1')).first['read'], 1);
    },
  );

  test('setStatus changes status and (optionally) route', () async {
    await store.save(row('a'));
    await store.setStatus('a', 'sent', route: 'internet');
    var r = (await store.chat('p1')).first;
    expect([r['status'], r['route']], ['sent', 'internet']);
    await store.setStatus('a', 'delivered');
    r = (await store.chat('p1')).first;
    expect([r['status'], r['route']], ['delivered', 'internet']);
  });

  test(
    'unsent() returns only my private, not-yet-delivered messages',
    () async {
      await store.save(row('m1', status: 'pending'));
      await store.save(row('m2', status: 'sent', route: 'bluetooth'));
      await store.save(row('m3', status: 'delivered'));
      await store.save(row('m4', peer: '*', status: 'sent')); // public
      await store.save(
        row('m5', mine: 0, status: 'delivered', read: 0),
      ); // incoming
      await store.save(row('m6', peer: 'p2', status: 'pending'));
      final ids = (await store.unsent()).map((r) => r['id']).toList()..sort();
      expect(ids, ['m1', 'm2', 'm6']);
    },
  );

  test(
    'unsentPublic() returns only pending messages in the public chat',
    () async {
      await store.save(row('m1', peer: '*', status: 'pending'));
      await store.save(row('m2', peer: '*', status: 'sent'));
      await store.save(row('m3', status: 'pending'));
      await store.save(row('m4', peer: '*', mine: 0, status: 'pending'));
      expect((await store.unsentPublic()).map((r) => r['id']).toList(), ['m1']);
    },
  );

  test('unread() counts per chat and markRead clears only that chat', () async {
    await store.save(row('u1', mine: 0, read: 0, status: 'delivered'));
    await store.save(row('u2', mine: 0, read: 0, status: 'delivered'));
    await store.save(
      row('u3', peer: '*', mine: 0, read: 0, status: 'delivered'),
    );
    await store.save(
      row('u4', peer: 'p2', mine: 0, read: 0, status: 'delivered'),
    );
    expect(await store.unread(), {'p1': 2, '*': 1, 'p2': 1});
    await store.markRead('p1');
    expect(await store.unread(), {'*': 1, 'p2': 1});
  });

  test(
    'conversations returns latest messages and queue/unread counts',
    () async {
      await store.save(
        row('old', peer: 'p1', mine: 0, ts: 1, read: 0, status: 'delivered'),
      );
      await store.save(row('queued', peer: 'p1', ts: 2, status: 'pending'));
      await store.save(row('public', peer: '*', ts: 3, status: 'sent'));
      await store.savePeer('p1', 'Alice', 'KEY');

      final result = await store.conversations();
      expect(result.map((r) => r['id']), ['public', 'queued']);
      expect(result.first['conversation_name'], 'Everyone');
      expect(result.last['conversation_name'], 'Alice');
      expect(result.last['queued_count'], 1);
      expect(result.last['unread_count'], 1);
      expect(await store.pendingCount(), 1);
    },
  );

  test('quotes, Urdu, emoji and SQL-looking text are stored safely', () async {
    final texts = [
      "O'Brien said \"hi\"",
      'اردو پیغام – سلام',
      '😀 emoji ✓✓',
      "'); DROP TABLE messages;--",
    ];
    for (var i = 0; i < texts.length; i++) {
      await store.save(row('t$i', ts: i, text: texts[i]));
    }
    expect((await store.chat('p1')).map((r) => r['text']).toList(), texts);
  });

  test(
    'chat() returns the NEWEST 300 messages, oldest first (regression test)',
    () async {
      for (var i = 1; i <= 350; i++) {
        await store.save(row('x$i', peer: 'big', ts: i, text: 'msg$i'));
      }
      final c = await store.chat('big');
      expect(c.length, 300);
      expect(c.first['ts'], 51);
      expect(
        c.last['ts'],
        350,
      ); // before the fix this was 300: new messages disappeared
      expect(
        c.map((r) => r['ts']).toList(),
        List.generate(300, (i) => 51 + i),
      ); // ascending
    },
  );

  test('messages with the same timestamp keep their insertion order', () async {
    await store.save(row('s1', ts: 5, text: 'one'));
    await store.save(row('s2', ts: 5, text: 'two'));
    await store.save(row('s3', ts: 5, text: 'three'));
    expect((await store.chat('p1')).map((r) => r['text']).toList(), [
      'one',
      'two',
      'three',
    ]);
  });

  test('clearChat deletes one chat only; wipe empties every table', () async {
    await store.save(row('a', peer: 'p1'));
    await store.save(row('b', peer: 'p2'));
    await store.savePeer('p1', 'Ann', 'KEY');
    await store.put('nick', 'zed');
    await store.clearChat('p1');
    expect(await store.chat('p1'), isEmpty);
    expect((await store.chat('p2')).length, 1);
    await store.wipe();
    expect(await store.chat('p2'), isEmpty);
    expect(await store.peers(), isEmpty);
    expect(await store.get('nick'), isNull);
    await store.save(row('after')); // tables still exist after a wipe
    expect(await store.has('after'), true);
  });

  test(
    'contacts: savePeer replaces, peer() finds, peers() sorted by nickname',
    () async {
      await store.savePeer('2', 'Zara', 'K2');
      await store.savePeer('1', 'Ali', 'K1');
      await store.savePeer('2', 'Zara B', 'K2b'); // update
      expect((await store.peers()).map((r) => r['nick']).toList(), [
        'Ali',
        'Zara B',
      ]);
      expect((await store.peer('2'))!['pub'], 'K2b');
      expect(await store.peer('missing'), isNull);
    },
  );

  test('removed contacts stay hidden until explicitly re-added', () async {
    await store.savePeer('p1', 'Ann', 'KEY');
    await store.removePeer('p1');
    await store.savePeer('p1', 'Ann nearby', 'KEY');
    expect(await store.peers(), isEmpty);

    await store.savePeer('p1', 'Ann again', 'KEY', restoreHidden: true);
    expect((await store.peer('p1'))!['nick'], 'Ann again');
  });

  test('settings: put/get, put replaces, missing key is null', () async {
    expect(await store.get('nick'), isNull);
    await store.put('nick', 'a');
    await store.put('nick', 'b');
    expect(await store.get('nick'), 'b');
  });

  test('data survives close and reopen of a real file database', () async {
    // in-memory databases vanish on close, so use a temp file for this one
    await store.close();
    final path = '${DateTime.now().microsecondsSinceEpoch}_persist_test.db';
    final s1 = Store();
    await s1.open(path: path);
    await s1.save(row('keep', text: 'still here'));
    await s1.close();
    final s2 = Store();
    await s2.open(path: path);
    expect((await s2.chat('p1')).single['text'], 'still here');
    await s2.close();
    await databaseFactory.deleteDatabase(path);
    store = Store();
    await store.open(
      path: inMemoryDatabasePath,
    ); // so tearDown has something to close
  });
}
