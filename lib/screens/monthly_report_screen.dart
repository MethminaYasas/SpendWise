import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/transaction_model.dart';

class MonthlyReportScreen extends StatefulWidget {
  final List<TransactionModel> transactions;

  const MonthlyReportScreen({super.key, required this.transactions});

  @override
  State<MonthlyReportScreen> createState() => _MonthlyReportScreenState();
}

class _MonthlyReportScreenState extends State<MonthlyReportScreen> {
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

  double get _savings => _income - _expenses;

  double get _savingsRate {
    if (_income <= 0) return 0;
    return (_savings / _income) * 100;
  }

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

  List<MapEntry<String, double>> get _sortedCategories {
    final entries = _categoryTotals.entries.toList();

    entries.sort((a, b) => b.value.compareTo(a.value));

    return entries;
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

    return now.year == _selectedMonth.year && now.month == _selectedMonth.month;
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

  Future<void> _exportPdf() async {
    final pdf = pw.Document();

    final categories = _sortedCategories;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          return [
            pw.Text(
              'SpendWise',
              style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold),
            ),

            pw.SizedBox(height: 6),

            pw.Text(
              'Monthly Financial Report',
              style: const pw.TextStyle(fontSize: 18),
            ),

            pw.SizedBox(height: 8),

            pw.Text(_monthTitle, style: const pw.TextStyle(fontSize: 14)),

            pw.Divider(),

            pw.SizedBox(height: 12),

            pw.Text(
              'Financial Summary',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),

            pw.SizedBox(height: 12),

            _pdfSummaryRow('Total Income', _formatMoney(_income)),

            _pdfSummaryRow('Total Expenses', _formatMoney(_expenses)),

            _pdfSummaryRow('Monthly Savings', _formatMoney(_savings)),

            _pdfSummaryRow(
              'Savings Rate',
              '${_savingsRate.toStringAsFixed(1)}%',
            ),

            pw.SizedBox(height: 24),

            pw.Text(
              'Expenses by Category',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),

            pw.SizedBox(height: 12),

            if (categories.isEmpty)
              pw.Text('No expenses recorded for this month.')
            else
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.grey200,
                    ),
                    children: [
                      _pdfCell('Category', bold: true),
                      _pdfCell('Amount', bold: true),
                      _pdfCell('Percentage', bold: true),
                    ],
                  ),

                  ...categories.map((entry) {
                    final percentage = _expenses > 0
                        ? entry.value / _expenses * 100
                        : 0.0;

                    return pw.TableRow(
                      children: [
                        _pdfCell(entry.key),
                        _pdfCell(_formatMoney(entry.value)),
                        _pdfCell('${percentage.toStringAsFixed(1)}%'),
                      ],
                    );
                  }),
                ],
              ),

            pw.SizedBox(height: 24),

            pw.Divider(),

            pw.Text(
              'Generated by SpendWise',
              style: const pw.TextStyle(fontSize: 10),
            ),
          ];
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  pw.Widget _pdfSummaryRow(String title, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(title),
          pw.Text(value, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  pw.Widget _pdfCell(String value, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        value,
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),

          const Text(
            'Monthly Report',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 6),

          Text(
            'Your monthly financial summary',
            style: TextStyle(color: Colors.grey.shade600),
          ),

          const SizedBox(height: 24),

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

                  Text(
                    _monthTitle,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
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
            title: 'Monthly Savings',
            amount: _savings,
            icon: Icons.savings_outlined,
            color: const Color(0xFF2563EB),
          ),

          const SizedBox(height: 12),

          _buildSummaryCard(
            title: 'Savings Rate',
            amount: _savingsRate,
            icon: Icons.percent,
            color: const Color(0xFF8B5CF6),
            isPercentage: true,
          ),

          const SizedBox(height: 28),

          const Text(
            'Expenses by Category',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          if (_sortedCategories.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: Text('No expenses recorded this month.')),
              ),
            )
          else
            ..._sortedCategories.map((entry) {
              final percentage = _expenses > 0 ? entry.value / _expenses : 0.0;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          entry.key,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),

                        Text(
                          _formatMoney(entry.value),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    LinearProgressIndicator(
                      value: percentage.clamp(0.0, 1.0),
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(10),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      '${(percentage * 100).toStringAsFixed(1)}% of expenses',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            }),

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _exportPdf,
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Export Monthly Report as PDF'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),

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
    bool isPercentage = false,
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
                  isPercentage
                      ? '${amount.toStringAsFixed(1)}%'
                      : _formatMoney(amount),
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
}
