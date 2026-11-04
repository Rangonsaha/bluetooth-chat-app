import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:bluetooth_chat_app/domain/entities/conversation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class ChatDatabase {
  static final ChatDatabase instance = ChatDatabase._init();
  static Database? _database;

  ChatDatabase._init();

  static String normalizeAddress(String address) {
    return address.trim().toUpperCase();
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('bluetooth_chat.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 4,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await _createSettingsTable(db);
    await db.execute('''
      CREATE TABLE conversations (
        address TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        last_message TEXT NOT NULL,
        last_timestamp INTEGER NOT NULL,
        unread_count INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE messages (
        id TEXT PRIMARY KEY,
        conversation_address TEXT NOT NULL,
        text TEXT NOT NULL,
        is_me INTEGER NOT NULL,
        timestamp INTEGER NOT NULL,
        status TEXT NOT NULL,
        reaction TEXT,
        reply_to_id TEXT,
        reply_to_text TEXT,
        reply_to_sender TEXT,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        attachment_kind TEXT,
        attachment_name TEXT,
        attachment_size INTEGER,
        attachment_path TEXT,
        attachment_duration_ms INTEGER,
        FOREIGN KEY (conversation_address) REFERENCES conversations (address) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> saveMessage(ChatMessage message, {String? senderName}) async {
    final cleanAddress = normalizeAddress(message.conversationAddress);
    if (cleanAddress.isEmpty || cleanAddress == '02:00:00:00:00:00') {
      return; // Ignore dummy Android privacy MAC address
    }

    final normalizedMessage = message.copyWith(
      conversationAddress: cleanAddress,
    );

    final db = await instance.database;

    await db.insert(
      'messages',
      normalizedMessage.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    // Update or create conversation summary
    final String displayName = (senderName != null && senderName.isNotEmpty && senderName != cleanAddress)
        ? senderName
        : cleanAddress;

    final existingConv = await db.query(
      'conversations',
      where: 'address = ?',
      whereArgs: [cleanAddress],
    );

    int currentUnread = 0;
    if (existingConv.isNotEmpty) {
      currentUnread = (existingConv.first['unread_count'] as int?) ?? 0;
    }

    if (!message.isMe) {
      currentUnread += 1;
    }

    final convMap = {
      'address': cleanAddress,
      'name': displayName,
      'last_message': message.previewText,
      'last_timestamp': message.timestamp.millisecondsSinceEpoch,
      'unread_count': currentUnread,
    };

    await db.insert(
      'conversations',
      convMap,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ConversationEntity>> getConversations() async {
    final db = await instance.database;
    // Clean up dummy 02:00:00:00:00:00 or empty conversations if any exist
    await db.delete(
      'conversations',
      where: 'address = ? OR address = ? OR address IS NULL',
      whereArgs: ['02:00:00:00:00:00', ''],
    );

    final result = await db.query(
      'conversations',
      orderBy: 'last_timestamp DESC',
    );

    return result.map((map) => ConversationEntity.fromMap(map)).toList();
  }

  Future<List<ChatMessage>> getMessages(String address) async {
    final cleanAddress = normalizeAddress(address);
    if (cleanAddress.isEmpty || cleanAddress == '02:00:00:00:00:00') {
      return const [];
    }

    final db = await instance.database;
    final result = await db.query(
      'messages',
      where: 'conversation_address = ?',
      whereArgs: [cleanAddress],
      orderBy: 'timestamp ASC, rowid ASC',
    );

    return result.map((map) => ChatMessage.fromMap(map)).toList();
  }

  Future<void> updateMessageStatus(String messageId, MessageDeliveryStatus status) async {
    final db = await instance.database;
    await db.update(
      'messages',
      {'status': status.name},
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  Future<ChatMessage?> getMessage(String messageId) async {
    final db = await instance.database;
    final rows = await db.query('messages', where: 'id = ?', whereArgs: [messageId], limit: 1);
    return rows.isEmpty ? null : ChatMessage.fromMap(rows.first);
  }

  Future<void> updateAttachmentPath(String messageId, String path) async {
    final db = await instance.database;
    await db.update(
      'messages',
      {'attachment_path': path},
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  Future<void> updateMessageReaction(String messageId, String? reaction) async {
    final db = await instance.database;
    await db.update(
      'messages',
      {'reaction': reaction},
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  Future<void> markMessageDeleted(String messageId) async {
    final db = await instance.database;
    await db.update(
      'messages',
      {
        'text': 'This message was deleted',
        'is_deleted': 1,
      },
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  Future<void> deleteMessageLocally(String messageId) async {
    final db = await instance.database;
    await db.delete(
      'messages',
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  Future<void> clearUnreadCount(String address) async {
    final cleanAddress = normalizeAddress(address);
    if (cleanAddress.isEmpty) return;

    final db = await instance.database;
    await db.update(
      'conversations',
      {'unread_count': 0},
      where: 'address = ?',
      whereArgs: [cleanAddress],
    );
  }

  Future<void> updateConversationName(String address, String name) async {
    final cleanAddress = normalizeAddress(address);
    if (cleanAddress.isEmpty || name.isEmpty) return;

    final db = await instance.database;
    await db.update(
      'conversations',
      {'name': name},
      where: 'address = ?',
      whereArgs: [cleanAddress],
    );
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createSettingsTable(db);
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE messages ADD COLUMN attachment_kind TEXT');
      await db.execute('ALTER TABLE messages ADD COLUMN attachment_name TEXT');
      await db.execute('ALTER TABLE messages ADD COLUMN attachment_size INTEGER');
      await db.execute('ALTER TABLE messages ADD COLUMN attachment_path TEXT');
    }
    if (oldVersion < 4) {
      await db.execute('ALTER TABLE messages ADD COLUMN attachment_duration_ms INTEGER');
    }
  }

  Future<void> _createSettingsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<String?> getSetting(String key) async {
    final db = await instance.database;
    final rows = await db.query('app_settings', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await instance.database;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
