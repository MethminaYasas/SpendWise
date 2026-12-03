import 'dart:async';

import 'package:flutter/material.dart';

import '../data/database/database_helper.dart';
import '../data/sample_transactions.dart';
import '../models/transaction_model.dart';
import '../services/budget_alert_service.dart';
import '../services/google_sheets_service.dart';
import '../widgets/add_transaction_sheet.dart';
import '../widgets/balance_card.dart';
import '../widgets/expense_chart.dart';
import '../widgets/monthly_comparison_chart.dart';
import '../widgets/summary_card.dart';
import '../widgets/transaction_tile.dart';

import 'analytics_screen.dart';
import 'history_screen.dart';
import 'budgets_screen.dart';
import 'profile_screen.dart';
import 'receipt_scanner_screen.dart';
import 'monthly_report_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<TransactionModel> _transactions = [];

  int _selectedIndex = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  // Load transactions from SQLite.
  Future<void> _loadTransactions() async {
    try {
      final transactions = await DatabaseHelper.instance.getTransactions();

      if (!mounted) return;

      setState(() {
        _transactions = transactions.isEmpty
            ? List<TransactionModel>.from(sampleTransactions)
            : transactions;

        _isLoading = false;
      });

      // Add sample transactions only when the database is empty.
      if (transactions.isEmpty) {
        for (final transaction in sampleTransactions) {
          await DatabaseHelper.instance.insertTransaction(transaction);
        }
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _transactions = List<TransactionModel>.from(sampleTransactions);
        _isLoading = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Database error: $error')));
    }
  }

  // Automatically back up data to Google Sheets.
  // Local SQLite saving is not affected if cloud backup fails.
  Future<void> _backupAfterChange() async {
    try {
      await GoogleSheetsService.instance.backup();

      debugPrint('Automatic Google Sheets backup successful.');
    } catch (error) {
      debugPrint('Automatic Google Sheets backup failed: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Saved on this device, but cloud backup failed. '
            'Check your internet connection.',
          ),
        ),
      );
    }
  }

  // Calculate total income.
  double get _income {
    return _transactions
        .where((t) => t.type == TransactionType.income)
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  // Calculate total expenses.
  double get _expenses {
    return _transactions
        .where((t) => t.type == TransactionType.expense)
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  // Calculate available balance.
  double get _balance => _income - _expenses;

  // Add a new transaction and check budget alerts.
  Future<void> _addTransaction(TransactionModel transaction) async {
    try {
      await DatabaseHelper.instance.insertTransaction(transaction);

      if (!mounted) return;

      setState(() {
        _transactions.insert(0, transaction);
      });

      // Automatically back up the transaction.
      unawaited(_backupAfterChange());

      // Check budget alerts after saving an expense.
      if (transaction.type == TransactionType.expense) {
        try {
          await BudgetAlertService.instance.checkBudgetAlerts(_transactions);
        } catch (alertError) {
          debugPrint('Budget alert error: $alertError');
        }
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaction saved successfully.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save transaction: $error')),
      );

      rethrow;
    }
  }

  // Delete a transaction.
  Future<void> _deleteTransaction(String id) async {
    try {
      await DatabaseHelper.instance.deleteTransaction(id);

      if (!mounted) return;

      setState(() {
        _transactions.removeWhere((transaction) => transaction.id == id);
      });

      // Automatically back up after deletion.
      unawaited(_backupAfterChange());

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaction deleted successfully.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete transaction: $error')),
      );
    }
  }

  // Edit an existing transaction.
  Future<void> _editTransaction(TransactionModel transaction) async {
    try {
      await DatabaseHelper.instance.updateTransaction(transaction);

      if (!mounted) return;

      setState(() {
        final index = _transactions.indexWhere(
          (item) => item.id == transaction.id,
        );

        if (index != -1) {
          _transactions[index] = transaction;
        }
      });

      // Automatically back up after editing.
      unawaited(_backupAfterChange());

      // Recheck budget alerts after editing an expense.
      if (transaction.type == TransactionType.expense) {
        try {
          await BudgetAlertService.instance.checkBudgetAlerts(_transactions);
        } catch (alertError) {
          debugPrint('Budget alert error: $alertError');
        }
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaction updated successfully.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update transaction: $error')),
      );
    }
  }

  // Open Add Transaction dialog.
  void _openAddTransactionSheet() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AddTransactionSheet(onSave: _addTransaction);
      },
    );
  }

  // Open Receipt Scanner.
  void _openReceiptScanner() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) {
          return ReceiptScannerScreen(onSave: _addTransaction);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHomeContent(),

      HistoryScreen(
        transactions: _transactions,
        onDelete: _deleteTransaction,
        onEdit: _editTransaction,
      ),

      const BudgetsScreen(),

      AnalyticsScreen(transactions: _transactions),

      MonthlyReportScreen(transactions: _transactions),

      ProfileScreen(
        onDataRestored: () async {
          final transactions = await DatabaseHelper.instance.getTransactions();

          if (!mounted) return;

          setState(() {
            _transactions = transactions;
          });
        },
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : pages[_selectedIndex],
      ),

      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton(
              onPressed: _openAddTransactionSheet,
              backgroundColor: const Color(0xFF176B55),
              foregroundColor: Colors.white,
              child: const Icon(Icons.add),
            )
          : null,

      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Budgets',
          ),
          NavigationDestination(
            icon: Icon(Icons.analytics_outlined),
            selectedIcon: Icon(Icons.analytics),
            label: 'Analytics',
          ),
          NavigationDestination(
            icon: Icon(Icons.picture_as_pdf_outlined),
            selectedIcon: Icon(Icons.picture_as_pdf),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  // Home dashboard content.
  Widget _buildHomeContent() {
    final now = DateTime.now();

    // Get only transactions from the current month.
    final currentMonthTransactions = _transactions.where((transaction) {
      return transaction.date.year == now.year &&
          transaction.date.month == now.month;
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),

          const Text(
            'Welcome to SpendWise',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 6),

          const Text(
            'Here is your financial overview',
            style: TextStyle(color: Colors.grey),
          ),

          const SizedBox(height: 18),

          // Scan Receipt button.
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _openReceiptScanner,
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Scan Receipt'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF176B55),
                padding: const EdgeInsets.symmetric(vertical: 14),
                side: const BorderSide(color: Color(0xFF176B55)),
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Balance card.
          BalanceCard(balance: _balance),

          const SizedBox(height: 20),

          // Income and expense cards.
          Row(
            children: [
              SummaryCard(
                title: 'Income',
                amount: _income,
                icon: Icons.arrow_downward,
                color: Colors.green,
              ),

              const SizedBox(width: 12),

              SummaryCard(
                title: 'Expenses',
                amount: _expenses,
                icon: Icons.arrow_upward,
                color: Colors.red,
              ),
            ],
          ),

          const SizedBox(height: 28),

          // Expense category chart.
          ExpenseChart(transactions: currentMonthTransactions),

          const SizedBox(height: 20),

          // Monthly comparison chart.
          MonthlyComparisonChart(transactions: _transactions),

          const SizedBox(height: 28),

          // Recent transactions heading.
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent Transactions',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),

              TextButton(
                onPressed: () {
                  setState(() {
                    _selectedIndex = 1;
                  });
                },
                child: const Text('See all'),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Recent transaction list.
          if (_transactions.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No transactions yet.'),
              ),
            )
          else
            ..._transactions.take(5).map((transaction) {
              return TransactionTile(transaction: transaction);
            }),

          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
