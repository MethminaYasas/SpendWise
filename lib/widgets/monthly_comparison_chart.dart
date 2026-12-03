import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/transaction_model.dart';

class MonthlyComparisonChart extends StatelessWidget {
  final List<TransactionModel> transactions;

  const MonthlyComparisonChart({super.key, required this.transactions});

  static const Color incomeColor = Color(0xFF16A34A);
  static const Color expenseColor = Color(0xFFDC2626);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    // Prepare data for the last six months.
    final List<_MonthlyData> monthlyData = [];

    for (int i = 5; i >= 0; i--) {
      final monthDate = DateTime(now.year, now.month - i, 1);

      double income = 0;
      double expenses = 0;

      for (final transaction in transactions) {
        if (transaction.date.year == monthDate.year &&
            transaction.date.month == monthDate.month) {
          if (transaction.type == TransactionType.income) {
            income += transaction.amount;
          } else {
            expenses += transaction.amount;
          }
        }
      }

      monthlyData.add(
        _MonthlyData(
          month: _monthName(monthDate.month),
          income: income,
          expenses: expenses,
        ),
      );
    }

    final maxValue = monthlyData.fold<double>(0, (maximum, data) {
      final currentMaximum = data.income > data.expenses
          ? data.income
          : data.expenses;

      return currentMaximum > maximum ? currentMaximum : maximum;
    });

    final chartMaximum = maxValue == 0 ? 1000.0 : maxValue * 1.25;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Income vs Expenses',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 6),

            Text(
              'Your financial activity over the last 6 months',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),

            const SizedBox(height: 20),

            // Chart legend.
            Wrap(
              spacing: 20,
              children: const [
                _LegendItem(color: incomeColor, label: 'Income'),
                _LegendItem(color: expenseColor, label: 'Expenses'),
              ],
            ),

            const SizedBox(height: 24),

            SizedBox(
              height: 230,
              child: BarChart(
                BarChartData(
                  maxY: chartMaximum,
                  minY: 0,
                  alignment: BarChartAlignment.spaceAround,
                  groupsSpace: 18,

                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: chartMaximum / 4,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(
                        color: Colors.grey.shade200,
                        strokeWidth: 1,
                      );
                    },
                  ),

                  borderData: FlBorderData(show: false),

                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 48,
                        getTitlesWidget: (value, meta) {
                          return Text(
                            _formatAmount(value),
                            style: TextStyle(
                              fontSize: 9,
                              color: Colors.grey.shade600,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();

                          if (index < 0 || index >= monthlyData.length) {
                            return const SizedBox.shrink();
                          }

                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              monthlyData[index].month,
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  barGroups: List.generate(monthlyData.length, (index) {
                    final data = monthlyData[index];

                    return BarChartGroupData(
                      x: index,
                      barsSpace: 5,
                      barRods: [
                        BarChartRodData(
                          toY: data.income,
                          color: incomeColor,
                          width: 9,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                        BarChartRodData(
                          toY: data.expenses,
                          color: expenseColor,
                          width: 9,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return months[month - 1];
  }

  static String _formatAmount(double amount) {
    if (amount >= 1000000) {
      return '${(amount / 1000000).toStringAsFixed(1)}M';
    }

    if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(0)}K';
    }

    return amount.toStringAsFixed(0);
  }
}

class _MonthlyData {
  final String month;
  final double income;
  final double expenses;

  const _MonthlyData({
    required this.month,
    required this.income,
    required this.expenses,
  });
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}
