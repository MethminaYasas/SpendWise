import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../data/database/database_helper.dart';
import '../models/transaction_model.dart';
import '../models/budget_model.dart';

class CsvService {
  CsvService._();

  static final CsvService instance = CsvService._();

  // EXPORT TRANSACTIONS AND BUDGETS
  Future<void> exportBackup() async {
    final transactions = await DatabaseHelper.instance.getTransactions();

    final budgets = await DatabaseHelper.instance.getAllBudgets();

    final rows = <List<dynamic>>[
      [
        'record_type',
        'id',
        'title',
        'category',
        'amount',
        'date',
        'transaction_type',
        'monthly_limit',
        'month',
        'year',
      ],
    ];

    for (final transaction in transactions) {
      rows.add([
        'transaction',
        transaction.id,
        transaction.title,
        transaction.category,
        transaction.amount,
        transaction.date.toIso8601String(),
        transaction.type.name,
        '',
        '',
        '',
      ]);
    }

    for (final budget in budgets) {
      rows.add([
        'budget',
        budget.id,
        '',
        budget.category,
        '',
        '',
        '',
        budget.monthlyLimit,
        budget.month,
        budget.year,
      ]);
    }

    final csvContent = csv.encode(rows);
    final bytes = utf8.encode('\uFEFF$csvContent');

    final file = XFile.fromData(
      bytes,
      name: 'spendwise_backup.csv',
      mimeType: 'text/csv',
    );

    await SharePlus.instance.share(
      ShareParams(
        files: [file],
        subject: 'SpendWise CSV Backup',
        text: 'My SpendWise transactions and budgets backup.',
      ),
    );
  }

  // IMPORT TRANSACTIONS AND BUDGETS
  Future<Map<String, int>?> importBackup() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );

    if (files.isEmpty) {
      return null;
    }

    final bytes = await files.first.readAsBytes();

    var csvContent = utf8.decode(bytes);
    csvContent = csvContent.replaceFirst('\uFEFF', '');

    final rows = csv.decode(csvContent);

    if (rows.length < 2) {
      throw Exception('The CSV file does not contain backup records.');
    }

    final headers = rows.first
        .map((value) => value.toString().trim().toLowerCase())
        .toList();

    int columnIndex(String name) {
      final index = headers.indexOf(name);

      if (index == -1) {
        throw Exception('Invalid CSV file. Missing column: $name');
      }

      return index;
    }

    final recordTypeIndex = columnIndex('record_type');
    final idIndex = columnIndex('id');
    final titleIndex = columnIndex('title');
    final categoryIndex = columnIndex('category');
    final amountIndex = columnIndex('amount');
    final dateIndex = columnIndex('date');
    final transactionTypeIndex = columnIndex('transaction_type');
    final monthlyLimitIndex = columnIndex('monthly_limit');
    final monthIndex = columnIndex('month');
    final yearIndex = columnIndex('year');

    String valueAt(List<dynamic> row, int index) {
      if (index >= row.length) return '';

      return row[index].toString().trim();
    }

    // Validate all records before saving anything.
    final importedTransactions = <TransactionModel>[];
    final importedBudgets = <BudgetModel>[];

    for (int i = 1; i < rows.length; i++) {
      final row = rows[i];

      if (row.every((value) => value.toString().trim().isEmpty)) {
        continue;
      }

      final recordType = valueAt(row, recordTypeIndex);
      final id = valueAt(row, idIndex);
      final category = valueAt(row, categoryIndex);

      if (id.isEmpty || category.isEmpty) {
        throw Exception('Invalid record on CSV row ${i + 1}.');
      }

      if (recordType == 'transaction') {
        final title = valueAt(row, titleIndex);
        final amountText = valueAt(row, amountIndex);
        final dateText = valueAt(row, dateIndex);
        final typeText = valueAt(row, transactionTypeIndex);

        final amount = double.tryParse(amountText);
        final date = DateTime.tryParse(dateText);

        if (title.isEmpty ||
            amount == null ||
            amount <= 0 ||
            date == null ||
            (typeText != 'income' && typeText != 'expense')) {
          throw Exception('Invalid transaction on CSV row ${i + 1}.');
        }

        importedTransactions.add(
          TransactionModel(
            id: id,
            title: title,
            category: category,
            amount: amount,
            date: date,
            type: typeText == 'income'
                ? TransactionType.income
                : TransactionType.expense,
          ),
        );
      } else if (recordType == 'budget') {
        final limitText = valueAt(row, monthlyLimitIndex);
        final monthText = valueAt(row, monthIndex);
        final yearText = valueAt(row, yearIndex);

        final limit = double.tryParse(limitText);
        final month = int.tryParse(monthText);
        final year = int.tryParse(yearText);

        if (limit == null ||
            limit <= 0 ||
            month == null ||
            month < 1 ||
            month > 12 ||
            year == null ||
            year < 2000) {
          throw Exception('Invalid budget on CSV row ${i + 1}.');
        }

        importedBudgets.add(
          BudgetModel(
            id: id,
            category: category,
            monthlyLimit: limit,
            month: month,
            year: year,
          ),
        );
      } else {
        throw Exception('Unknown record type on CSV row ${i + 1}.');
      }
    }

    // Save imported records to SQLite.
    for (final transaction in importedTransactions) {
      await DatabaseHelper.instance.insertTransaction(transaction);
    }

    for (final budget in importedBudgets) {
      await DatabaseHelper.instance.insertBudget(budget);
    }

    return {
      'transactions': importedTransactions.length,
      'budgets': importedBudgets.length,
    };
  }
}
