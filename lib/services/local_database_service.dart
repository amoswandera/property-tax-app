import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:property_tax_app/models/payment.dart';
import 'package:property_tax_app/models/taxpayer.dart';
import 'package:property_tax_app/models/user.dart';

class LocalDatabaseService {
  static final LocalDatabaseService _instance = LocalDatabaseService._internal();
  static Database? _database;
  final String _dbName = 'property_tax_app.db';
  final int _dbVersion = 1;

  // Table names
  final String tablePayments = 'payments';
  final String tableTaxpayers = 'taxpayers';
  final String tableSyncQueue = 'sync_queue';

  factory LocalDatabaseService() => _instance;

  LocalDatabaseService._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    Directory documentsDirectory = await getApplicationDocumentsDirectory();
    String path = join(documentsDirectory.path, _dbName);
    
    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // Create payments table
    await db.execute('''
      CREATE TABLE $tablePayments (
        id TEXT PRIMARY KEY,
        amount REAL NOT NULL,
        receiptNumber TEXT NOT NULL,
        paymentDate INTEGER NOT NULL,
        paymentType TEXT NOT NULL,
        status TEXT NOT NULL,
        taxpayerId TEXT NOT NULL,
        collectorId TEXT NOT NULL,
        notes TEXT,
        promiseDate INTEGER,
        refuseReason TEXT,
        isSynced INTEGER DEFAULT 0,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL,
        FOREIGN KEY (taxpayerId) REFERENCES $tableTaxpayers (id) ON DELETE CASCADE
      )
    ''');

    // Create taxpayers table
    await db.execute('''
      CREATE TABLE $tableTaxpayers (
        id TEXT PRIMARY KEY,
        ownerName TEXT NOT NULL,
        propertyNumber TEXT,
        address TEXT,
        mobileNumber TEXT,
        email TEXT,
        districtId TEXT,
        isSynced INTEGER DEFAULT 1,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL
      )
    ''');

    // Create sync queue table
    await db.execute('''
      CREATE TABLE $tableSyncQueue (
        id TEXT PRIMARY KEY,
        tableName TEXT NOT NULL,
        recordId TEXT NOT NULL,
        action TEXT NOT NULL,
        data TEXT NOT NULL,
        retryCount INTEGER DEFAULT 0,
        lastAttempt INTEGER,
        createdAt INTEGER NOT NULL
      )
    ''');

    // Create indexes
    await db.execute('CREATE INDEX idx_payments_taxpayerId ON $tablePayments(taxpayerId)');
    await db.execute('CREATE INDEX idx_payments_synced ON $tablePayments(isSynced)');
    await db.execute('CREATE INDEX idx_sync_queue_retry ON $tableSyncQueue(retryCount)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Handle database upgrades here
    if (oldVersion < 2) {
      // Add any new tables or columns for version 2
    }
  }

  // Payment CRUD operations
  Future<int> insertPayment(Payment payment) async {
    final db = await database;
    return await db.insert(tablePayments, payment.toMap());
  }

  Future<List<Payment>> getUnsyncedPayments() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = 
        await db.query(tablePayments, where: 'isSynced = ?', whereArgs: [0]);
    return List.generate(maps.length, (i) => Payment.fromMap(maps[i]));
  }

  Future<int> updatePaymentSyncStatus(String paymentId, bool isSynced) async {
    final db = await database;
    return await db.update(
      tablePayments,
      {'isSynced': isSynced ? 1 : 0, 'updatedAt': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [paymentId],
    );
  }

  // Taxpayer CRUD operations
  Future<int> insertTaxpayer(Taxpayer taxpayer) async {
    final db = await database;
    return await db.insert(tableTaxpayers, taxpayer.toMap());
  }

  Future<Taxpayer?> getTaxpayer(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = 
        await db.query(tableTaxpayers, where: 'id = ?', whereArgs: [id]);
    if (maps.isNotEmpty) {
      return Taxpayer.fromMap(maps.first);
    }
    return null;
  }

  // Sync queue operations
  Future<int> addToSyncQueue(String tableName, String recordId, String action, Map<String, dynamic> data) async {
    final db = await database;
    return await db.insert(tableSyncQueue, {
      'id': '${DateTime.now().millisecondsSinceEpoch}_${recordId}_$action',
      'tableName': tableName,
      'recordId': recordId,
      'action': action,
      'data': data.toString(),
      'createdAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<Map<String, dynamic>>> getPendingSyncItems() async {
    final db = await database;
    return await db.query(
      tableSyncQueue,
      where: 'retryCount < ?',
      whereArgs: [5], // Max 5 retries
      orderBy: 'createdAt ASC',
    );
  }

  Future<int> updateSyncAttempt(String id, bool success) async {
    final db = await database;
    if (success) {
      return await db.delete(tableSyncQueue, where: 'id = ?', whereArgs: [id]);
    } else {
      return await db.rawUpdate(
        'UPDATE $tableSyncQueue SET retryCount = retryCount + 1, lastAttempt = ? WHERE id = ?',
        [DateTime.now().millisecondsSinceEpoch, id],
      );
    }
  }

  // Check network connectivity
  Future<bool> isConnected() async {
    var connectivityResult = await Connectivity().checkConnectivity();
    return connectivityResult != ConnectivityResult.none;
  }

  // Close the database
  Future<void> close() async {
    final db = await database;
    await db.close();
  }
}

// Singleton instance
final localDB = LocalDatabaseService();
