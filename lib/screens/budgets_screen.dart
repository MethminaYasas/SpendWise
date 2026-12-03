import 'dart:async';

import 'package:flutter/material.dart';

import '../data/database/database_helper.dart';
import '../models/budget_model.dart';
import '../models/transaction_model.dart';
import '../services/google_sheets_service.dart';

class BudgetsScreen extends StatefulWidget {
  const BudgetsScreen({super.key});

  @override
  State<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends State<BudgetsScreen> {
  List<BudgetModel> _budgets = [];
  List<TransactionModel> _transactions = [];

  bool _isLoading = true;

  final List<String> _categories = [
    'Food',
    'Shopping',
    'Transport',
    'Bills',
    'Health',
    'Entertainment',
    'Education',
    'Other',
  ];

  int get _currentMonth => DateTime.now().month;
  int get _currentYear => DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  // Automatically back up data to Google Sheets.
  // A cloud failure will not affect the local database.
  Future<void> _backupAfterChange() async {
    try {
      await GoogleSheetsService.instance.backup();

      debugPrint('Automatic budget backup successful.');
    } catch (error) {
      debugPrint('Automatic budget backup failed: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Budget saved on this device, but cloud backup failed. '
            'Check your internet connection.',
          ),
        ),
      );
    }
  }

  // Load budgets and transactions.
  Future<void> _loadData() async {
    try {
      final budgets = await DatabaseHelper.instance.getBudgets(
        _currentMonth,
        _currentYear,
      );

      final transactions = await DatabaseHelper.instance.getTransactions();

      if (!mounted) return;

      setState(() {
        _budgets = budgets;
        _transactions = transactions;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not load budgets: $error')));
    }
  }

  // Calculate category spending.
  double _getCategorySpending(String category) {
    return _transactions
        .where((transaction) {
          return transaction.type == TransactionType.expense &&
              transaction.category == category &&
              transaction.date.month == _currentMonth &&
              transaction.date.year == _currentYear;
        })
        .fold(0.0, (sum, transaction) {
          return sum + transaction.amount;
        });
  }

  double get _totalBudget {
    return _budgets.fold(0.0, (sum, budget) => sum + budget.monthlyLimit);
  }

  double get _totalSpent {
    return _budgets.fold(0.0, (sum, budget) {
      return sum + _getCategorySpending(budget.category);
    });
  }

  // Add or update a budget.
  Future<void> _saveBudget(String category, double amount) async {
    try {
      final existingIndex = _budgets.indexWhere(
        (budget) => budget.category == category,
      );

      final budget = BudgetModel(
        id: existingIndex == -1
            ? '${_currentYear}_${_currentMonth}_$category'
            : _budgets[existingIndex].id,
        category: category,
        monthlyLimit: amount,
        month: _currentMonth,
        year: _currentYear,
      );

      if (existingIndex == -1) {
        await DatabaseHelper.instance.insertBudget(budget);
      } else {
        await DatabaseHelper.instance.updateBudget(budget);
      }

      // Automatically back up after the local save succeeds.
      unawaited(_backupAfterChange());

      if (!mounted) return;

      await _loadData();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Budget saved successfully.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save budget: $error')));
    }
  }

  // Delete a budget.
  Future<void> _deleteBudget(String id) async {
    try {
      await DatabaseHelper.instance.deleteBudget(id);

      // Automatically back up after the local deletion succeeds.
      unawaited(_backupAfterChange());

      if (!mounted) return;

      await _loadData();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Budget deleted successfully.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete budget: $error')),
      );
    }
  }

  // Open the budget dialog.
  Future<void> _showBudgetDialog({BudgetModel? existingBudget}) async {
    final result = await showDialog<Map<String, Object>>(
      context: context,
      builder: (dialogContext) {
        return _BudgetDialog(
          categories: _categories,
          initialCategory: existingBudget?.category ?? _categories.first,
          initialAmount: existingBudget?.monthlyLimit.toString() ?? '',
          isEditing: existingBudget != null,
        );
      },
    );

    if (!mounted || result == null) return;

    await _saveBudget(result['category'] as String, result['amount'] as double);
  }

  // Format currency.
  String _formatAmount(double amount) {
    return 'LKR ${amount.toStringAsFixed(2)}';
  }

  String get _monthName {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return months[_currentMonth - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Monthly Budgets',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showBudgetDialog(),
        backgroundColor: const Color(0xFF176B55),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Budget'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: _buildBudgetContent(),
            ),
    );
  }

  Widget _buildBudgetContent() {
    final totalRemaining = _totalBudget - _totalSpent;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
      children: [
        Text(
          '$_monthName $_currentYear',
          style: const TextStyle(color: Colors.grey, fontSize: 14),
        ),

        const SizedBox(height: 16),

        // Total budget overview.
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF176B55),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Total Budget',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),

              const SizedBox(height: 6),

              Text(
                _formatAmount(_totalBudget),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _overviewItem('Spent', _formatAmount(_totalSpent)),
                  _overviewItem('Remaining', _formatAmount(totalRemaining)),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 28),

        const Text(
          'Category Budgets',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 12),

        if (_budgets.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 45,
                  color: Colors.grey,
                ),

                SizedBox(height: 12),

                Text(
                  'No budgets created yet.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),

                SizedBox(height: 6),

                Text(
                  'Tap Add Budget to set your first monthly limit.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          )
        else
          ..._budgets.map(_buildBudgetCard),
      ],
    );
  }

  Widget _overviewItem(String title, String amount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),

        const SizedBox(height: 5),

        Text(
          amount,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildBudgetCard(BudgetModel budget) {
    final spent = _getCategorySpending(budget.category);
    final remaining = budget.monthlyLimit - spent;

    final progress = (spent / budget.monthlyLimit).clamp(0.0, 1.0).toDouble();

    final exceeded = spent > budget.monthlyLimit;
    final warning = progress >= 0.8;

    final Color progressColor = exceeded
        ? Colors.red
        : warning
        ? Colors.orange
        : const Color(0xFF21966F);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  budget.category,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              IconButton(
                tooltip: 'Edit budget',
                onPressed: () {
                  _showBudgetDialog(existingBudget: budget);
                },
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),

              IconButton(
                tooltip: 'Delete budget',
                onPressed: () {
                  _deleteBudget(budget.id);
                },
                icon: const Icon(
                  Icons.delete_outline,
                  color: Colors.red,
                  size: 20,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _formatAmount(spent),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),

              Text(
                'of ${_formatAmount(budget.monthlyLimit)}',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),

          const SizedBox(height: 12),

          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
            ),
          ),

          const SizedBox(height: 10),

          Text(
            exceeded
                ? 'Over budget by ${_formatAmount(-remaining)}'
                : warning
                ? 'Warning: You are close to your budget limit.'
                : '${_formatAmount(remaining)} remaining',
            style: TextStyle(
              color: exceeded || warning ? progressColor : Colors.grey.shade700,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

// Separate dialog widget.
// Its controller is disposed only when the dialog widget is removed.
class _BudgetDialog extends StatefulWidget {
  final List<String> categories;
  final String initialCategory;
  final String initialAmount;
  final bool isEditing;

  const _BudgetDialog({
    required this.categories,
    required this.initialCategory,
    required this.initialAmount,
    required this.isEditing,
  });

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  late final TextEditingController _amountController;

  late String _selectedCategory;

  @override
  void initState() {
    super.initState();

    _amountController = TextEditingController(text: widget.initialAmount);

    _selectedCategory = widget.initialCategory;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _save() {
    final amount = double.tryParse(_amountController.text.trim());

    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid amount greater than zero.'),
        ),
      );
      return;
    }

    Navigator.of(context)
        .pop(<String, Object>{'category': _selectedCategory, 'amount': amount});
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.isEditing ? 'Edit Monthly Budget' : 'Create Monthly Budget',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Category',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 8),

            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              isExpanded: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.category),
              ),
              items: widget.categories.map((category) {
                return DropdownMenuItem<String>(
                  value: category,
                  child: Text(category),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _selectedCategory = value;
                  });
                }
              },
            ),

            const SizedBox(height: 20),

            const Text(
              'Monthly Limit (LKR)',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 8),

            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                hintText: 'Enter budget amount',
                prefixText: 'LKR ',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),

        ElevatedButton(onPressed: _save, child: const Text('Save Budget')),
      ],
    );
  }
}
