import 'dart:convert';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'api.dart';
import 'models.dart';
import 'state.dart';

/// Local SQLite storage:
///  - outbox: entries recorded without internet, each with a client_uuid so a retried
///    sync can never create a duplicate on the server;
///  - cache: last server responses, so the ledger stays readable offline.
class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();
  Database? _db;

  Future<void> open() async {
    _db = await openDatabase(
      p.join(await getDatabasesPath(), 'clearkarat.db'),
      version: 1,
      onCreate: (db, _) async {
        await db.execute('CREATE TABLE outbox (client_uuid TEXT PRIMARY KEY, payload TEXT NOT NULL, created_at TEXT NOT NULL, last_error TEXT)');
        await db.execute('CREATE TABLE cache (key TEXT PRIMARY KEY, json TEXT NOT NULL, saved_at TEXT NOT NULL)');
      },
    );
  }

  Database get db => _db!;

  Future<void> queue(Map<String, dynamic> payload) async {
    await db.insert('outbox', {
      'client_uuid': payload['client_uuid'],
      'payload': jsonEncode(payload),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> outbox() async {
    final rows = await db.query('outbox', orderBy: 'created_at');
    return rows
        .map((r) => {
              ...Map<String, dynamic>.from(jsonDecode(r['payload'] as String) as Map),
              '_error': r['last_error'],
            })
        .toList();
  }

  Future<int> outboxCount() async => Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM outbox')) ?? 0;

  Future<void> discard(String uuid) => db.delete('outbox', where: 'client_uuid = ?', whereArgs: [uuid]);

  Future<void> setError(String uuid, String error) =>
      db.update('outbox', {'last_error': error}, where: 'client_uuid = ?', whereArgs: [uuid]);

  Future<void> put(String key, Object json) => db.insert(
        'cache',
        {'key': key, 'json': jsonEncode(json), 'saved_at': DateTime.now().toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<dynamic> get(String key) async {
    final rows = await db.query('cache', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : jsonDecode(rows.first['json'] as String);
  }

  Future<void> clearCache() async {
    if (_db != null) await db.delete('cache');
  }

  static String encodeMe(dynamic json) => jsonEncode(json);
  static Me decodeMe(String s) => Me.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
}

/// Read-through helper: try the server, fall back to the cached copy when offline.
Future<Map<String, dynamic>> fetchCached(String path, {Map<String, String>? query}) async {
  final key = '$path?${query ?? {}}';
  final state = AppState.instance;
  try {
    final r = await state.api.get(path, query);
    await LocalDb.instance.put(key, r);
    state.setOffline(false);
    return r;
  } on ApiException catch (e) {
    if (!e.isNetwork) rethrow;
    state.setOffline(true);
    final cached = await LocalDb.instance.get(key);
    if (cached == null) rethrow;
    return Map<String, dynamic>.from(cached as Map);
  }
}

class SyncService {
  static bool _running = false;

  /// Push queued entries. Returns how many were accepted by the server.
  static Future<int> pushOutbox() async {
    if (_running) return 0;
    _running = true;
    var accepted = 0;
    try {
      final items = await LocalDb.instance.outbox();
      if (items.isEmpty) return 0;
      final payload = items.map((m) => Map<String, dynamic>.from(m)..remove('_error')).toList();
      final r = await AppState.instance.api.post('/sync/push', {'transactions': payload});
      for (final res in (r['data'] as List)) {
        final m = Map<String, dynamic>.from(res as Map);
        final uuid = m['client_uuid'] as String;
        if (m['result'] == 'created' || m['result'] == 'duplicate') {
          await LocalDb.instance.discard(uuid);
          accepted++;
        } else {
          await LocalDb.instance.setError(uuid, (m['error'] ?? 'Rejected by server').toString());
        }
      }
      AppState.instance.setOffline(false);
      if (accepted > 0) AppState.instance.changed();
    } on ApiException catch (e) {
      if (e.isNetwork) AppState.instance.setOffline(true);
    } finally {
      _running = false;
    }
    return accepted;
  }
}

/// RFC 4122 version-4 UUID.
String uuidV4() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}
