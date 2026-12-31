import 'dart:convert';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/focus_session.dart';
import '../models/study_video.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;

  AppDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('refocus_again.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE focus_sessions (
        id TEXT PRIMARY KEY,
        start_time INTEGER NOT NULL,
        planned_end_time INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL,
        status TEXT NOT NULL,
        is_strict INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        completed_at INTEGER,
        blocked_apps_json TEXT NOT NULL,
        label TEXT,
        blocked_attempts INTEGER NOT NULL DEFAULT 0,
        unprotected_seconds INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE blocked_apps (
        package_name TEXT PRIMARY KEY,
        app_name TEXT NOT NULL,
        is_selected INTEGER NOT NULL DEFAULT 1,
        added_at INTEGER NOT NULL
      )
    ''');
    await _createVideoTable(db);
  }

  Future<void> _createVideoTable(DatabaseExecutor db) => db.execute('''
      CREATE TABLE study_videos (
        id TEXT PRIMARY KEY,
        is_playlist INTEGER NOT NULL DEFAULT 0,
        title TEXT NOT NULL,
        author TEXT NOT NULL DEFAULT '',
        added_at INTEGER NOT NULL
      )
    ''');

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE focus_sessions ADD COLUMN blocked_attempts INTEGER NOT NULL DEFAULT 0');
      await db.execute('ALTER TABLE focus_sessions ADD COLUMN unprotected_seconds INTEGER NOT NULL DEFAULT 0');
      await _createVideoTable(db);
    }
  }

  // Study videos
  Future<List<StudyVideo>> getStudyVideos() async {
    final db = await database;
    final rows = await db.query('study_videos', orderBy: 'added_at DESC');
    return rows.map(StudyVideo.fromMap).toList();
  }

  Future<void> saveStudyVideo(StudyVideo video) async {
    final db = await database;
    await db.insert('study_videos', video.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteStudyVideo(String id) async {
    final db = await database;
    await db.delete('study_videos', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearHistory() async {
    final db = await database;
    await db.delete('focus_sessions', where: 'status != ?', whereArgs: ['active']);
  }

  // Focus Session Operations
  Future<void> insertSession(FocusSessionModel session) async {
    final db = await database;
    await db.insert(
      'focus_sessions',
      {
        'id': session.id,
        'start_time': session.startTime.millisecondsSinceEpoch,
        'planned_end_time': session.plannedEndTime.millisecondsSinceEpoch,
        'duration_seconds': session.durationSeconds,
        'status': session.status.name,
        'is_strict': session.strictModeType.toInt(),
        'created_at': session.createdAt.millisecondsSinceEpoch,
        'completed_at': session.completedAt?.millisecondsSinceEpoch,
        'blocked_apps_json': jsonEncode(session.blockedApps),
        'label': session.label,
        'blocked_attempts': session.blockedAttempts,
        'unprotected_seconds': session.unprotectedSeconds,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateSessionStatus(String id, SessionStatus status,
      {DateTime? completedAt, int? blockedAttempts, int? unprotectedSeconds}) async {
    final db = await database;
    final endedAt = completedAt ?? (status == SessionStatus.completed ? DateTime.now() : null);
    await db.update(
      'focus_sessions',
      {
        'status': status.name,
        'completed_at': endedAt?.millisecondsSinceEpoch,
        'blocked_attempts': ?blockedAttempts,
        'unprotected_seconds': ?unprotectedSeconds,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<FocusSessionModel?> getActiveSession() async {
    final db = await database;
    final results = await db.query(
      'focus_sessions',
      where: 'status = ?',
      whereArgs: ['active'],
      orderBy: 'start_time DESC',
      limit: 1,
    );

    if (results.isEmpty) return null;
    return _mapSession(results.first);
  }

  Future<List<FocusSessionModel>> getAllSessions() async {
    final db = await database;
    final results = await db.query(
      'focus_sessions',
      orderBy: 'start_time DESC',
    );
    return results.map(_mapSession).toList();
  }

  // Blocked Apps Operations
  Future<List<String>> getSelectedBlockedPackageNames() async {
    final db = await database;
    final results = await db.query(
      'blocked_apps',
      columns: ['package_name'],
      where: 'is_selected = ?',
      whereArgs: [1],
    );
    return results.map((row) => row['package_name'] as String).toList();
  }

  Future<void> setAppBlocked(String packageName, String appName, bool isSelected) async {
    final db = await database;
    await db.insert(
      'blocked_apps',
      {
        'package_name': packageName,
        'app_name': appName,
        'is_selected': isSelected ? 1 : 0,
        'added_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  FocusSessionModel _mapSession(Map<String, dynamic> map) {
    List<String> packages = [];
    try {
      final jsonStr = map['blocked_apps_json'] as String? ?? '[]';
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        packages = decoded.map((e) => e.toString()).toList();
      }
    } catch (_) {}

    final strictVal = map['is_strict'] as int? ?? 0;

    return FocusSessionModel(
      id: map['id'] as String,
      startTime: DateTime.fromMillisecondsSinceEpoch(map['start_time'] as int),
      plannedEndTime: DateTime.fromMillisecondsSinceEpoch(map['planned_end_time'] as int),
      durationSeconds: map['duration_seconds'] as int,
      status: SessionStatus.fromString(map['status'] as String),
      strictModeType: StrictModeType.fromInt(strictVal),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      completedAt: map['completed_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['completed_at'] as int)
          : null,
      blockedApps: packages,
      label: map['label'] as String?,
      blockedAttempts: map['blocked_attempts'] as int? ?? 0,
      unprotectedSeconds: map['unprotected_seconds'] as int? ?? 0,
    );
  }
}
