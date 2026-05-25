import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../learning/behavior_tracker.dart';

/// 本地存储服务（SQLite）
class StorageService {
  static Database? _database;
  
  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'mindpet.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        // 交互事件表
        await db.execute('''
          CREATE TABLE interactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            event_id TEXT UNIQUE,
            timestamp TEXT,
            trigger TEXT,
            context TEXT,
            action_decided TEXT,
            action_params TEXT,
            execution_success INTEGER,
            frames_played TEXT,
            duration_ms INTEGER,
            user_feedback TEXT,
            mood_delta REAL
          )
        ''');

        // 偏好设置表
        await db.execute('''
          CREATE TABLE preferences (
            id INTEGER PRIMARY KEY,
            data TEXT
          )
        ''');

        // Q 表
        await db.execute('''
          CREATE TABLE qtable (
            id INTEGER PRIMARY KEY,
            data TEXT
          )
        ''');
      },
    );
  }

  /// 保存交互事件
  Future<void> saveInteractions(List<InteractionEvent> events) async {
    final db = await database;
    
    final batch = db.batch();
    for (final event in events) {
      batch.insert('interactions', {
        'event_id': event.eventId,
        'timestamp': event.timestamp.toIso8601String(),
        'trigger': event.trigger,
        'context': jsonEncode(event.context),
        'action_decided': event.actionDecided,
        'action_params': jsonEncode(event.actionParams),
        'execution_success': event.executionSuccess ? 1 : 0,
        'frames_played': jsonEncode(event.framesPlayed),
        'duration_ms': event.durationMs,
        'user_feedback': event.userFeedback,
        'mood_delta': event.moodDelta,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    
    await batch.commit();
  }

  /// 加载交互事件
  Future<List<InteractionEvent>> loadInteractions() async {
    final db = await database;
    final maps = await db.query('interactions', orderBy: 'timestamp DESC');

    return maps.map((map) => InteractionEvent(
      eventId: map['event_id'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String),
      trigger: map['trigger'] as String,
      context: jsonDecode(map['context'] as String),
      actionDecided: map['action_decided'] as String,
      actionParams: jsonDecode(map['action_params'] as String),
      executionSuccess: (map['execution_success'] as int) == 1,
      framesPlayed: List<String>.from(jsonDecode(map['frames_played'] as String)),
      durationMs: map['duration_ms'] as int,
      userFeedback: map['user_feedback'] as String?,
      moodDelta: map['mood_delta'] as double,
    )).toList();
  }

  /// 保存偏好设置
  Future<void> savePreferences(Map<String, dynamic> data) async {
    final db = await database;
    await db.insert('preferences', {
      'id': 1,
      'data': jsonEncode(data),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// 加载偏好设置
  Future<Map<String, dynamic>> loadPreferences() async {
    final db = await database;
    final maps = await db.query('preferences', where: 'id = ?', whereArgs: [1]);

    if (maps.isEmpty) return {};
    return jsonDecode(maps.first['data'] as String);
  }

  /// 保存 Q 表
  Future<void> saveQTable(Map<String, dynamic> data) async {
    final db = await database;
    await db.insert('qtable', {
      'id': 1,
      'data': jsonEncode(data),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// 加载 Q 表
  Future<Map<String, dynamic>> loadQTable() async {
    final db = await database;
    final maps = await db.query('qtable', where: 'id = ?', whereArgs: [1]);

    if (maps.isEmpty) return {};
    return jsonDecode(maps.first['data'] as String);
  }

  /// 获取统计信息
  Future<Map<String, dynamic>> getStats() async {
    final db = await database;
    
    final totalCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM interactions')
    ) ?? 0;

    final successCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM interactions WHERE execution_success = 1')
    ) ?? 0;

    return {
      'total_interactions': totalCount,
      'successful_actions': successCount,
      'success_rate': totalCount > 0 ? successCount / totalCount : 0.0,
    };
  }
}