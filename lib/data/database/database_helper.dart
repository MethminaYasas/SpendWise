import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/transaction_model.dart';
import '../../models/budget_model.dart';

class DatabaseHelper {
  DatabaseHelper._privateConstructor();

  static final DatabaseHelper instance = DatabaseHelper._privateConstructor();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initDatabase();
    return _database!;
  }

  // Initialize SQLite database.
  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'spendwise.db');

    return await openDatabase(
      path,
      version: 3,
      onCreate: _createDatabase,
      onUpgrade: _upgradeDatabase,
    );
  }

  // Create database tables.
  Future<void> _createDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        type TEXT NOT NULL
      )
    ''');

    await _createBudgetsTable(db);
    await _createBudgetAlertsTable(db);
  }

  // Upgrade database when needed.
  Future<void> _upgradeDatabase(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createBudgetsTable(db);
    }

    if (oldVersion < 3) {
      await _createBudgetAlertsTable(db);
    }
  }

  // Create budgets table.
  Future<void> _createBudgetsTable(Database db) async {
    await db.execute('''
      CREATE TABLE budgets (
        id TEXT PRIMARY KEY,
        category TEXT NOT NULL,
        monthly_limit REAL NOT NULL,
        month INTEGER NOT NULL,
        year INTEGER NOT NULL
      )
    ''');
  }

  // Create budget alerts table.
  Future<void> _createBudgetAlertsTable(Database db) async {
    await db.execute('''
      CREATE TABLE budget_alerts (
        budget_id TEXT NOT NULL,
        threshold INTEGER NOT NULL,
        month INTEGER NOT NULL,
        year INTEGER NOT NULL,
        PRIMARY KEY (budget_id, threshold, month, year)
      )
    ''');
  }

  // ==========================================
  // TRANSACTION METHODS
  // ==========================================

  // Insert a transaction.
  Future<void> insertTransaction(TransactionModel transaction) async {
    final db = await database;

    await db.insert('transactions', {
      'id': transaction.id,
      'title': transaction.title,
      'category': transaction.category,
      'amount': transaction.amount,
      'date': transaction.date.toIso8601String(),
      'type': transaction.type.name,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // Get all transactions.
  Future<List<TransactionModel>> getTransactions() async {
    final db = await database;

    final maps = await db.query('transactions', orderBy: 'date DESC');

    return maps.map((map) {
      return TransactionModel(
        id: map['id'] as String,
        title: map['title'] as String,
        category: map['category'] as String,
        amount: (map['amount'] as num).toDouble(),
        date: DateTime.parse(map['date'] as String),
        type: map['type'] == 'income'
            ? TransactionType.income
            : TransactionType.expense,
      );
    }).toList();
  }

  // Update a transaction.
  Future<void> updateTransaction(TransactionModel transaction) async {
    final db = await database;

    await db.update(
      'transactions',
      {
        'title': transaction.title,
        'category': transaction.category,
        'amount': transaction.amount,
        'date': transaction.date.toIso8601String(),
        'type': transaction.type.name,
      },
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
  }

  // Delete a transaction.
  Future<void> deleteTransaction(String id) async {
    final db = await database;

    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  // ==========================================
  // BUDGET METHODS
  // ==========================================

  // Insert a budget.
  Future<void> insertBudget(BudgetModel budget) async {
    final db = await database;

    await db.insert(
      'budgets',
      budget.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Get budgets for a selected month.
  Future<List<BudgetModel>> getBudgets(int month, int year) async {
    final db = await database;

    final maps = await db.query(
      'budgets',
      where: 'month = ? AND year = ?',
      whereArgs: [month, year],
      orderBy: 'category ASC',
    );

    return maps.map(BudgetModel.fromMap).toList();
  }

  // Get ALL budgets from every month.
  // Used for Google Sheets cloud backup.
  Future<List<BudgetModel>> getAllBudgets() async {
    final db = await database;

    final maps = await db.query(
      'budgets',
      orderBy: 'year DESC, month DESC, category ASC',
    );

    return maps.map(BudgetModel.fromMap).toList();
  }

  // Update a budget.
  Future<void> updateBudget(BudgetModel budget) async {
    final db = await database;

    await db.update(
      'budgets',
      budget.toMap(),
      where: 'id = ?',
      whereArgs: [budget.id],
    );
  }

  // Delete a budget and its related alert history.
  Future<void> deleteBudget(String id) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete(
        'budget_alerts',
        where: 'budget_id = ?',
        whereArgs: [id],
      );

      await txn.delete('budgets', where: 'id = ?', whereArgs: [id]);
    });
  }

  // ==========================================
  // BUDGET ALERT METHODS
  // ==========================================

  // Check whether a budget alert has already been sent.
  Future<bool> hasBudgetAlertBeenSent({
    required String budgetId,
    required int threshold,
    required int month,
    required int year,
  }) async {
    final db = await database;

    final result = await db.query(
      'budget_alerts',
      where: '''
        budget_id = ?
        AND threshold = ?
        AND month = ?
        AND year = ?
      ''',
      whereArgs: [budgetId, threshold, month, year],
      limit: 1,
    );

    return result.isNotEmpty;
  }

  // Mark a budget alert as sent.
  Future<void> markBudgetAlertAsSent({
    required String budgetId,
    required int threshold,
    required int month,
    required int year,
  }) async {
    final db = await database;

    await db.insert('budget_alerts', {
      'budget_id': budgetId,
      'threshold': threshold,
      'month': month,
      'year': year,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }
}
