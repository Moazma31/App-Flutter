
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class LocalDatabase {
  LocalDatabase._privateConstructor();

  static final LocalDatabase instance =
  LocalDatabase._privateConstructor();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initializeDatabase();
    return _database!;
  }

  Future<Database> _initializeDatabase() async {
    final databasePath = await getDatabasesPath();
    final fullPath = path.join(databasePath, 'career_pipeline.db');

    return await openDatabase(
      fullPath,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE,
            role TEXT NOT NULL,
            created_at TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE resumes (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            file_name TEXT NOT NULL,
            file_path TEXT NOT NULL,
            extracted_text TEXT,
            ats_score REAL DEFAULT 0,
            skills TEXT,
            analysis TEXT,
            uploaded_at TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE internships (
            id TEXT PRIMARY KEY,
            recruiter_id TEXT NOT NULL,
            title TEXT NOT NULL,
            company TEXT NOT NULL,
            description TEXT,
            required_skills TEXT,
            location TEXT,
            deadline TEXT,
            is_active INTEGER DEFAULT 1,
            created_at TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE applications (
            id TEXT PRIMARY KEY,
            student_id TEXT NOT NULL,
            internship_id TEXT NOT NULL,
            status TEXT DEFAULT 'pending',
            match_percentage REAL DEFAULT 0,
            applied_at TEXT,
            updated_at TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE notifications (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            title TEXT NOT NULL,
            message TEXT NOT NULL,
            is_read INTEGER DEFAULT 0,
            created_at TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE sync_queue (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            collection_name TEXT NOT NULL,
            document_id TEXT NOT NULL,
            operation TEXT NOT NULL,
            payload TEXT NOT NULL,
            created_at TEXT
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_resumes_user ON resumes(user_id)',
        );

        await db.execute(
          'CREATE INDEX idx_applications_student ON applications(student_id)',
        );

        await db.execute(
          'CREATE INDEX idx_internships_active ON internships(is_active)',
        );

        await db.execute(
          'CREATE INDEX idx_notifications_user ON notifications(user_id)',
        );
      },
    );
  }

  // USER OPERATIONS

  Future<void> saveUser(Map<String, dynamic> user) async {
    final db = await database;

    await db.insert(
      'users',
      user,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> getUser(String userId) async {
    final db = await database;

    final result = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );

    return result.isEmpty ? null : result.first;
  }

  // RESUME OPERATIONS

  Future<void> saveResume(Map<String, dynamic> resume) async {
    final db = await database;

    await db.insert(
      'resumes',
      resume,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> getResume(String userId) async {
    final db = await database;

    final result = await db.query(
      'resumes',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'uploaded_at DESC',
      limit: 1,
    );

    return result.isEmpty ? null : result.first;
  }

  // NEW: GET ALL RESUME HISTORY

  Future<List<Map<String, dynamic>>> getResumeHistory(
      String userId,
      ) async {
    final db = await database;

    return await db.query(
      'resumes',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'uploaded_at DESC',
    );
  }

  Future<int> deleteResume(String resumeId) async {
    final db = await database;

    return await db.delete(
      'resumes',
      where: 'id = ?',
      whereArgs: [resumeId],
    );
  }

  // INTERNSHIP OPERATIONS

  Future<void> saveInternship(
      Map<String, dynamic> internship,
      ) async {
    final db = await database;

    await db.insert(
      'internships',
      internship,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getAllInternships() async {
    final db = await database;

    return await db.query(
      'internships',
      where: 'is_active = ?',
      whereArgs: [1],
      orderBy: 'created_at DESC',
    );
  }

  Future<int> updateInternship(
      String internshipId,
      Map<String, dynamic> data,
      ) async {
    final db = await database;

    return await db.update(
      'internships',
      data,
      where: 'id = ?',
      whereArgs: [internshipId],
    );
  }

  // APPLICATION OPERATIONS

  Future<void> saveApplication(
      Map<String, dynamic> application,
      ) async {
    final db = await database;

    await db.insert(
      'applications',
      application,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getStudentApplications(
      String studentId,
      ) async {
    final db = await database;

    return await db.query(
      'applications',
      where: 'student_id = ?',
      whereArgs: [studentId],
      orderBy: 'applied_at DESC',
    );
  }

  Future<int> updateApplicationStatus(
      String applicationId,
      String status,
      ) async {
    final db = await database;

    return await db.update(
      'applications',
      {
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [applicationId],
    );
  }

  // NOTIFICATION OPERATIONS

  Future<void> saveNotification(
      Map<String, dynamic> notification,
      ) async {
    final db = await database;

    await db.insert(
      'notifications',
      notification,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getUserNotifications(
      String userId,
      ) async {
    final db = await database;

    return await db.query(
      'notifications',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
  }

  Future<int> markNotificationAsRead(
      String notificationId,
      ) async {
    final db = await database;

    return await db.update(
      'notifications',
      {'is_read': 1},
      where: 'id = ?',
      whereArgs: [notificationId],
    );
  }

  // OFFLINE SYNC QUEUE OPERATIONS

  Future<int> addToSyncQueue(
      Map<String, dynamic> operation,
      ) async {
    final db = await database;

    return await db.insert(
      'sync_queue',
      operation,
    );
  }

  Future<List<Map<String, dynamic>>> getPendingSyncItems() async {
    final db = await database;

    return await db.query(
      'sync_queue',
      orderBy: 'id ASC',
    );
  }

  Future<int> removeSyncItem(int id) async {
    final db = await database;

    return await db.delete(
      'sync_queue',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // DATABASE INFORMATION

  Future<void> closeDatabase() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
