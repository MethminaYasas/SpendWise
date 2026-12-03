import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/database/database_helper.dart';
import '../models/transaction_model.dart';
import '../models/budget_model.dart';

class GoogleSheetsService {
  GoogleSheetsService._();

  static final GoogleSheetsService instance = GoogleSheetsService._();

  static const String _scriptUrl =
      'https://script.google.com/macros/s/AKfycbycxYbcqnVVva_Lo7by80YmKU3cfRKxuwlldXPOWuX4p6Ofz39GQgEHBcjBiB6kRDIUZw/exec';

  // Keep your existing private API secret here.
  static const String _apiSecret = 'spendwise';

  static const String _lastBackupKey = 'last_successful_backup';

  Future<http.Response> _sendWithRedirects(
    http.Client client,
    Map<String, dynamic> data,
  ) async {
    var uri = Uri.parse(_scriptUrl);
    var method = 'POST';

    final body = jsonEncode(data);

    for (int i = 0; i < 5; i++) {
      final request = http.Request(method, uri);

      request.followRedirects = false;

      if (method == 'POST') {
        request.headers['Content-Type'] = 'application/json';
        request.body = body;
      }

      final streamedResponse = await client.send(request);
      final response = await http.Response.fromStream(streamedResponse);

      final status = response.statusCode;

      if (status == 301 ||
          status == 302 ||
          status == 303 ||
          status == 307 ||
          status == 308) {
        final location = response.headers['location'];

        if (location == null) {
          throw Exception('Google returned a redirect without a location.');
        }

        uri = uri.resolve(location);

        if (status == 303 ||
            ((status == 301 || status == 302) && method == 'POST')) {
          method = 'GET';
        }

        continue;
      }

      return response;
    }

    throw Exception('Too many Google Sheets redirects.');
  }

  Future<Map<String, dynamic>> _sendRequest(Map<String, dynamic> data) async {
    final client = http.Client();

    try {
      final response = await _sendWithRedirects(client, data);

      if (response.statusCode != 200) {
        throw Exception(
          'Google Sheets request failed. HTTP ${response.statusCode}',
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map) {
        throw Exception('Invalid response from Google Sheets.');
      }

      final result = Map<String, dynamic>.from(decoded);

      if (result['success'] != true) {
        throw Exception(
          result['message']?.toString() ?? 'Google Sheets request failed.',
        );
      }

      return result;
    } finally {
      client.close();
    }
  }

  // Get the date and time of the last successful backup.
  Future<DateTime?> getLastBackupTime() async {
    final preferences = await SharedPreferences.getInstance();

    final savedTime = preferences.getString(_lastBackupKey);

    if (savedTime == null) return null;

    return DateTime.tryParse(savedTime);
  }

  // Prevent multiple backups from running simultaneously.
  Future<void>? _backupInProgress;

  Future<void> backup() async {
    while (_backupInProgress != null) {
      await _backupInProgress;
    }

    final operation = _performBackup();
    _backupInProgress = operation;

    try {
      await operation;
    } finally {
      _backupInProgress = null;
    }
  }

  Future<void> _performBackup() async {
    if (_apiSecret == 'PASTE_YOUR_API_SECRET_HERE' ||
        _apiSecret.trim().isEmpty) {
      throw Exception('Please enter your Google Apps Script API secret.');
    }

    final transactions = await DatabaseHelper.instance.getTransactions();

    final budgets = await DatabaseHelper.instance.getAllBudgets();

    final transactionData = transactions.map((transaction) {
      return {
        'id': transaction.id,
        'title': transaction.title,
        'category': transaction.category,
        'amount': transaction.amount,
        'date': transaction.date.toIso8601String(),
        'type': transaction.type.name,
      };
    }).toList();

    final budgetData = budgets.map((budget) {
      return budget.toMap();
    }).toList();

    await _sendRequest({
      'action': 'backup',
      'token': _apiSecret,
      'transactions': transactionData,
      'budgets': budgetData,
    });

    // Save backup time only after Google confirms success.
    final preferences = await SharedPreferences.getInstance();

    await preferences.setString(
      _lastBackupKey,
      DateTime.now().toIso8601String(),
    );
  }

  Future<Map<String, int>> restore() async {
    if (_apiSecret == 'PASTE_YOUR_API_SECRET_HERE' ||
        _apiSecret.trim().isEmpty) {
      throw Exception('Please enter your Google Apps Script API secret.');
    }

    final result = await _sendRequest({
      'action': 'restore',
      'token': _apiSecret,
    });

    final transactionData = (result['transactions'] as List<dynamic>? ?? []);

    final budgetData = (result['budgets'] as List<dynamic>? ?? []);

    int restoredTransactions = 0;
    int restoredBudgets = 0;

    for (final item in transactionData) {
      final map = Map<String, dynamic>.from(item as Map);

      final transaction = TransactionModel(
        id: map['id'].toString(),
        title: map['title'].toString(),
        category: map['category'].toString(),
        amount: (map['amount'] as num).toDouble(),
        date: DateTime.parse(map['date'].toString()),
        type: map['type'].toString() == 'income'
            ? TransactionType.income
            : TransactionType.expense,
      );

      await DatabaseHelper.instance.insertTransaction(transaction);
      restoredTransactions++;
    }

    for (final item in budgetData) {
      final map = Map<String, dynamic>.from(item as Map);

      final budget = BudgetModel(
        id: map['id'].toString(),
        category: map['category'].toString(),
        monthlyLimit: (map['monthly_limit'] as num).toDouble(),
        month: (map['month'] as num).toInt(),
        year: (map['year'] as num).toInt(),
      );

      await DatabaseHelper.instance.insertBudget(budget);
      restoredBudgets++;
    }

    return {'transactions': restoredTransactions, 'budgets': restoredBudgets};
  }
}
