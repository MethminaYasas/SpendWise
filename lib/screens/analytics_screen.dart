import 'package:flutter/material.dart';

import '../models/transaction_model.dart';
import '../widgets/expense_chart.dart';
import '../widgets/monthly_comparison_chart.dart';

class AnalyticsScreen extends StatefulWidget {
  final List<TransactionModel> transactions;

  const AnalyticsScreen({super.key, required this.transactions});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  List<TransactionModel> get _monthlyTransactions {
    return widget.transactions.where((transaction) {
      return transaction.date.year == _selectedMonth.year &&
          transaction.date.month == _selectedMonth.month;
    }).toList();
  }

  double get _income {
    return _monthlyTransactions
        .where((t) => t.type == TransactionType.income)
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double get _expenses {
    return _monthlyTransactions
        .where((t) => t.type == TransactionType.expense)
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double get _balance => _income - _expenses;

  Map<String, double> get _categoryTotals {
    final Map<String, double> totals = {};

    for (final transaction in _monthlyTransactions) {
      if (transaction.type == TransactionType.expense) {
        totals[transaction.category] =
            (totals[transaction.category] ?? 0) + transaction.amount;
      }
    }

    return totals;
  }

  String get _highestCategory {
    final totals = _categoryTotals;

    if (totals.isEmpty) {
      return 'No expenses yet';
    }

    final highest = totals.entries.reduce((a, b) => a.value >= b.value ? a : b);

    return highest.key;
  }

  double get _highestCategoryAmount {
    final totals = _categoryTotals;

    if (totals.isEmpty) return 0;

    return totals.values.reduce((a, b) => a >= b ? a : b);
  }

  String get _monthTitle {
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

    return '${months[_selectedMonth.month - 1]} ${_selectedMonth.year}';
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();

    return _selectedMonth.year == now.year && _selectedMonth.month == now.month;
  }

  void _changeMonth(int difference) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + difference,
      );
    });
  }

  String _formatMoney(double amount) {
    return 'LKR ${amount.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    final monthlyTransactions = _monthlyTransactions;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),

          const Text(
            'Analytics',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 6),

          Text(
            'Understand your financial activity',
            style: TextStyle(color: Colors.grey.shade600),
          ),

          const SizedBox(height: 24),

          // Month selector.
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => _changeMonth(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),

                  Column(
                    children: [
                      Text(
                        _monthTitle,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Monthly overview',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),

                  IconButton(
                    onPressed: _isCurrentMonth ? null : () => _changeMonth(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Monthly financial summary.
          _buildSummaryCard(
            title: 'Total Income',
            amount: _income,
            icon: Icons.arrow_downward,
            color: const Color(0xFF16A34A),
          ),

          const SizedBox(height: 12),

          _buildSummaryCard(
            title: 'Total Expenses',
            amount: _expenses,
            icon: Icons.arrow_upward,
            color: const Color(0xFFDC2626),
          ),

          const SizedBox(height: 12),

          _buildSummaryCard(
            title: 'Monthly Balance',
            amount: _balance,
            icon: Icons.account_balance_wallet_outlined,
            color: const Color(0xFF2563EB),
          ),

          const SizedBox(height: 28),

          // Spending insights.
          const Text(
            'Spending Insights',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          _buildInsightCard(
            icon: Icons.shopping_bag_outlined,
            color: const Color(0xFFF59E0B),
            title: 'Highest spending category',
            value: _highestCategory,
            description: _categoryTotals.isEmpty
                ? 'Add expenses to see your top category.'
                : _formatMoney(_highestCategoryAmount),
          ),

          const SizedBox(height: 12),

          _buildInsightCard(
            icon: Icons.lightbulb_outline,
            color: const Color(0xFF6366F1),
            title: 'Financial overview',
            value: _expenses == 0
                ? 'No spending recorded'
                : _income >= _expenses
                ? 'You are within your income'
                : 'Expenses exceed income',
            description: _expenses == 0
                ? 'Your spending insights will appear here.'
                : _income >= _expenses
                ? 'You have ${_formatMoney(_balance)} remaining.'
                : 'You spent ${_formatMoney(_expenses - _income)} more than your income.',
          ),

          const SizedBox(height: 28),

          // Category chart for selected month.
          const Text(
            'Category Breakdown',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          ExpenseChart(transactions: monthlyTransactions),

          const SizedBox(height: 28),

          // Six-month comparison chart.
          const Text(
            'Six-Month Comparison',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          MonthlyComparisonChart(transactions: widget.transactions),

          const SizedBox(height: 28),
        ],
      ),
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required double amount,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
                const SizedBox(height: 5),
                Text(
                  _formatMoney(amount),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInsightCard({
    required IconData icon,
    required Color color,
    required String title,
    required String value,
    required String description,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
