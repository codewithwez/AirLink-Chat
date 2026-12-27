// Local SQLite database: chat history, saved contacts, settings.
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class Store {
  late Database db;

  /// [path] is only for tests (pass `inMemoryDatabasePath`); the app uses the default file.
  Future<void> open({String? path}) async {
    db = await openDatabase(
      path ?? p.join(await getDatabasesPath(), 'air_link_chat.db'),
      version: 3,
      onCreate: (d, _) async {
        await d.execute(
          'CREATE TABLE messages(id TEXT PRIMARY KEY, peer TEXT, '
          'mine INTEGER, nick TEXT, text TEXT, ts INTEGER, status TEXT, route TEXT, '
          "kind TEXT NOT NULL DEFAULT 'm', read INTEGER DEFAULT 1)",
        );
        await d.execute('CREATE INDEX idx_peer ON messages(peer, ts)');
        await d.execute(
          'CREATE TABLE peers(id TEXT PRIMARY KEY, nick TEXT, pub TEXT)',
        );
        await d.execute('CREATE TABLE hidden_peers(id TEXT PRIMARY KEY)');
        await d.execute('CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT)');
      },
      onUpgrade: (d, oldVersion, _) async {
        if (oldVersion < 2) {
          await d.execute('CREATE TABLE hidden_peers(id TEXT PRIMARY KEY)');
        }
        if (oldVersion < 3) {
          await d.execute(
            "ALTER TABLE messages ADD COLUMN kind TEXT NOT NULL DEFAULT 'm'",
          );
        }
      },
    );
  }

  Future<void> close() => db.close();

  Future<String?> get(String k) async {
    final r = await db.query('kv', where: 'k=?', whereArgs: [k]);
    return r.isEmpty ? null : r.first['v'] as String;
  }

  Future<void> put(String k, String v) => db.insert('kv', {
    'k': k,
    'v': v,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<bool> has(String id) async =>
      (await db.query(
        'messages',
        columns: ['id'],
        where: 'id=?',
        whereArgs: [id],
      )).isNotEmpty;

  Future<void> save(Map<String, Object?> row) =>
      db.insert('messages', row, conflictAlgorithm: ConflictAlgorithm.ignore);

  Future<void> setStatus(String id, String status, {String? route}) =>
      db.update(
        'messages',
        {'status': status, if (route != null) 'route': route},
        where: 'id=?',
        whereArgs: [id],
      );

  /// The newest 300 messages of a chat, oldest first.
  Future<List<Map<String, Object?>>> chat(String peer) async {
    final r = await db.query(
      'messages',
      where: 'peer=?',
      whereArgs: [peer],
      orderBy: 'ts DESC, rowid DESC',
      limit: 300,
    );
    return r.reversed.toList();
  }

  Future<List<Map<String, Object?>>> unsent() => db.query(
    'messages',
    where: "mine=1 AND peer!='*' AND status!='delivered'",
  );

  Future<List<Map<String, Object?>>> unsentPublic() => db.query(
    'messages',
    where: "mine=1 AND peer='*' AND status='pending'",
    orderBy: 'ts',
  );

  /// Unread incoming messages per conversation.
  Future<Map<String, int>> unread() async {
    final r = await db.rawQuery(
      'SELECT peer, COUNT(*) AS c FROM messages WHERE mine=0 AND read=0 GROUP BY peer',
    );
    return {for (final x in r) x['peer'] as String: x['c'] as int};
  }

  Future<List<Map<String, Object?>>> conversations() => db.rawQuery('''
    SELECT m.*,
      CASE
        WHEN m.peer='*' THEN 'Everyone'
        ELSE COALESCE(p.nick, CASE WHEN m.mine=0 THEN m.nick ELSE m.peer END)
      END AS conversation_name,
      (SELECT COUNT(*) FROM messages u
       WHERE u.peer=m.peer AND u.mine=0 AND u.read=0) AS unread_count,
      (SELECT COUNT(*) FROM messages q
       WHERE q.peer=m.peer AND q.mine=1 AND q.status='pending') AS queued_count
    FROM messages m
    LEFT JOIN peers p ON p.id=m.peer
    WHERE m.rowid=(
      SELECT m2.rowid FROM messages m2
      WHERE m2.peer=m.peer
      ORDER BY m2.ts DESC, m2.rowid DESC
      LIMIT 1
    )
    ORDER BY m.ts DESC, m.rowid DESC
  ''');

  Future<int> pendingCount() async {
    final result = await db.rawQuery(
      "SELECT COUNT(*) AS c FROM messages WHERE mine=1 AND status='pending'",
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> markRead(String peer) => db.update(
    'messages',
    {'read': 1},
    where: 'peer=? AND read=0',
    whereArgs: [peer],
  );

  Future<void> clearChat(String peer) =>
      db.delete('messages', where: 'peer=?', whereArgs: [peer]);

  Future<void> wipe() async {
    for (final t in ['messages', 'peers', 'hidden_peers', 'kv']) {
      await db.delete(t);
    }
  }

  Future<void> savePeer(
    String id,
    String nick,
    String pub, {
    bool restoreHidden = false,
  }) async {
    if (restoreHidden) {
      await db.delete('hidden_peers', where: 'id=?', whereArgs: [id]);
    } else {
      final hidden = await db.query(
        'hidden_peers',
        where: 'id=?',
        whereArgs: [id],
      );
      if (hidden.isNotEmpty) return;
    }
    await db.insert('peers', {
      'id': id,
      'nick': nick,
      'pub': pub,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> removePeer(String id) => db.transaction((txn) async {
    await txn.delete('peers', where: 'id=?', whereArgs: [id]);
    await txn.insert('hidden_peers', {
      'id': id,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  });

  Future<Map<String, Object?>?> peer(String id) async {
    final r = await db.query('peers', where: 'id=?', whereArgs: [id]);
    return r.isEmpty ? null : r.first;
  }

  Future<List<Map<String, Object?>>> peers() =>
      db.query('peers', orderBy: 'nick');
}
