import 'package:flutter/material.dart';

import '../models/transaction_model.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/edit_transaction_sheet.dart';

class HistoryScreen extends StatelessWidget {
  final List<TransactionModel> transactions;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function(TransactionModel transaction) onEdit;

  const HistoryScreen({
    super.key,
    required this.transactions,
    required this.onDelete,
    required this.onEdit,
  });

  void _openEditSheet(BuildContext context, TransactionModel transaction) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return EditTransactionSheet(
          transaction: transaction,
          onSave: (updatedTransaction) {
            onEdit(updatedTransaction);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Transaction History',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: transactions.isEmpty
          ? const Center(child: Text('No transactions yet.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: transactions.length,
              itemBuilder: (context, index) {
                final transaction = transactions[index];

                return Dismissible(
                  key: ValueKey(transaction.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (_) {
                    onDelete(transaction.id);
                  },
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      _openEditSheet(context, transaction);
                    },
                    child: TransactionTile(transaction: transaction),
                  ),
                );
              },
            ),
    );
  }
}
