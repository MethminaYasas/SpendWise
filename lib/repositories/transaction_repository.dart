import '../database/database_helper.dart';
import '../models/transaction_model.dart';

class TransactionRepository {
  final DatabaseHelper _databaseHelper = DatabaseHelper.instance;

  Future<void> insertTransaction(TransactionModel transaction) async {
    final db = await _databaseHelper.database;

    await db.insert('transactions', {
      'id': transaction.id,
      'title': transaction.title,
      'category': transaction.category,
      'amount': transaction.amount,
      'date': transaction.date.toIso8601String(),
      'type': transaction.type.name,
    });
  }

  Future<List<TransactionModel>> getTransactions() async {
    final db = await _databaseHelper.database;

    final List<Map<String, Object?>> maps = await db.query(
      'transactions',
      orderBy: 'date DESC',
    );

    return maps.map((map) {
      return TransactionModel(
        id: map['id'] as String,
        title: map['title'] as String,
        category: map['category'] as String,
        amount: (map['amount'] as num).toDouble(),
        date: DateTime.parse(map['date'] as String),
        type: TransactionType.values.firstWhere(
          (type) => type.name == map['type'],
        ),
      );
    }).toList();
  }

  Future<void> deleteTransaction(String id) async {
    final db = await _databaseHelper.database;

    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }
}
