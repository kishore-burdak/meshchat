import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();
  DatabaseService._internal();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'meshchat.db');

    return await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        // Table for decrypted personal chat history
        await db.execute('''
          CREATE TABLE messages (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            contact_uuid TEXT NOT NULL,
            text TEXT NOT NULL,
            is_me INTEGER NOT NULL,
            timestamp INTEGER NOT NULL,
            hops INTEGER NOT NULL,
            is_read INTEGER NOT NULL DEFAULT 1
          )
        ''');

        // message store kar ke baadd me bhejne ke liye hai ye
        await db.execute('''
          CREATE TABLE relay_pool (
            msg_id TEXT PRIMARY KEY,
            payload TEXT NOT NULL,
            expires_at INTEGER NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE messages ADD COLUMN is_read INTEGER NOT NULL DEFAULT 1');
        }
      },
    );
  }

  // relay pool mai bhejne ke liye 

  Future<bool> hasRelayPayload(String msgId) async {
    final db = await database;
    final maps = await db.query(
      'relay_pool',
      where: 'msg_id = ?',
      whereArgs: [msgId],
      limit: 1,
    );
    return maps.isNotEmpty;
  }

  Future<void> saveRelayPayload(String msgId, String payloadJson) async {
    final db = await database;
    // 5 days from now
    final expiresAt = DateTime.now().add(const Duration(days: 5)).millisecondsSinceEpoch;
    
    await db.insert(
      'relay_pool',
      {
        'msg_id': msgId,
        'payload': payloadJson,
        'expires_at': expiresAt,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<String>> getActiveRelayPayloads() async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    
    final maps = await db.query(
      'relay_pool',
      columns: ['payload'],
      where: 'expires_at > ?',
      whereArgs: [now],
    );
    
    return maps.map((e) => e['payload'] as String).toList();
  }

  Future<void> cleanupExpiredRelayPayloads() async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.delete(
      'relay_pool',
      where: 'expires_at <= ?',
      whereArgs: [now],
    );
  }

  // personal msg 

  Future<void> saveMessage(String contactUuid, String text, bool isMe, {int? timestamp, int hops = 0, bool isRead = true}) async {
    final db = await database;
    await db.insert(
      'messages',
      {
        'contact_uuid': contactUuid,
        'text': text,
        'is_me': isMe ? 1 : 0,
        'timestamp': timestamp ?? DateTime.now().millisecondsSinceEpoch,
        'hops': hops,
        'is_read': isRead ? 1 : 0,
      },
    );
  }

  Future<void> markMessagesAsRead(String contactUuid) async {
    final db = await database;
    await db.update(
      'messages',
      {'is_read': 1},
      where: 'contact_uuid = ? AND is_me = 0',
      whereArgs: [contactUuid],
    );
  }

  Future<Map<String, dynamic>> getChatStats(String contactUuid) async {
    final db = await database;
    
    // Get latest message timestamp and text
    final latestMaps = await db.query(
      'messages',
      columns: ['timestamp', 'text'],
      where: 'contact_uuid = ?',
      whereArgs: [contactUuid],
      orderBy: 'timestamp DESC',
      limit: 1,
    );
    
    int latestTimestamp = 0;
    String latestText = "";
    if (latestMaps.isNotEmpty) {
      latestTimestamp = latestMaps.first['timestamp'] as int;
      latestText = latestMaps.first['text'] as String;
    }
    
    // chat screen mai unread message mai counter
    final unreadCountResult = await db.rawQuery(
      'SELECT COUNT(*) FROM messages WHERE contact_uuid = ? AND is_read = 0 AND is_me = 0',
      [contactUuid]
    );
    int unreadCount = Sqflite.firstIntValue(unreadCountResult) ?? 0;
    
    return {
      'latestTimestamp': latestTimestamp,
      'latestText': latestText,
      'unreadCount': unreadCount,
    };
  }

  Future<List<Map<String, dynamic>>> getChatHistory(String contactUuid) async {
    final db = await database;
    final maps = await db.query(
      'messages',
      where: 'contact_uuid = ?',
      whereArgs: [contactUuid],
      orderBy: 'timestamp ASC',
    );
    
    return maps.map((e) => {
      'text': e['text'],
      'isMe': e['is_me'] == 1,
      'timestamp': e['timestamp'],
      'hops': e['hops'],
    }).toList();
  }
}
