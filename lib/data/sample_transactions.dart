import '../models/transaction_model.dart';

final List<TransactionModel> sampleTransactions = [
  TransactionModel(
    id: '1',
    title: 'Monthly Salary',
    category: 'Salary',
    amount: 85000,
    date: DateTime.now(),
    type: TransactionType.income,
  ),
  TransactionModel(
    id: '2',
    title: 'Supermarket',
    category: 'Shopping',
    amount: 12500,
    date: DateTime.now(),
    type: TransactionType.expense,
  ),
  TransactionModel(
    id: '3',
    title: 'Fuel',
    category: 'Transport',
    amount: 5000,
    date: DateTime.now(),
    type: TransactionType.expense,
  ),
  TransactionModel(
    id: '4',
    title: 'Lunch',
    category: 'Food',
    amount: 1800,
    date: DateTime.now(),
    type: TransactionType.expense,
  ),
  TransactionModel(
    id: '5',
    title: 'Electricity Bill',
    category: 'Bills',
    amount: 4500,
    date: DateTime.now(),
    type: TransactionType.expense,
  ),
];
