import 'package:flutter/material.dart';

import '../models/transaction_model.dart';

class TransactionTile extends StatelessWidget {
  final TransactionModel transaction;

  const TransactionTile({super.key, required this.transaction});

  @override
  Widget build(BuildContext context) {
    final bool isIncome = transaction.type == TransactionType.income;

    final Color color = isIncome
        ? const Color(0xFF21966F)
        : const Color(0xFFE05D5D);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),

      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.12),
        child: Icon(
          isIncome ? Icons.arrow_downward : Icons.arrow_upward,
          color: color,
        ),
      ),

      title: Text(
        transaction.title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),

      subtitle: Text(transaction.category),

      trailing: Text(
        '${isIncome ? '+' : '-'} LKR ${transaction.amount.toStringAsFixed(2)}',
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}
