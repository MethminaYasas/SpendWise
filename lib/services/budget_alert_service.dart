import '../data/database/database_helper.dart';
import '../models/budget_model.dart';
import '../models/transaction_model.dart';
import 'notification_service.dart';

class BudgetAlertService {
  BudgetAlertService._();

  static final BudgetAlertService instance = BudgetAlertService._();

  Future<void> checkBudgetAlerts(List<TransactionModel> transactions) async {
    final now = DateTime.now();

    final budgets = await DatabaseHelper.instance.getBudgets(
      now.month,
      now.year,
    );

    for (final budget in budgets) {
      await _checkSingleBudget(
        budget: budget,
        transactions: transactions,
        month: now.month,
        year: now.year,
      );
    }
  }

  Future<void> _checkSingleBudget({
    required BudgetModel budget,
    required List<TransactionModel> transactions,
    required int month,
    required int year,
  }) async {
    final spent = transactions
        .where((transaction) {
          return transaction.type == TransactionType.expense &&
              transaction.category == budget.category &&
              transaction.date.month == month &&
              transaction.date.year == year;
        })
        .fold<double>(0, (sum, transaction) => sum + transaction.amount);

    final percentage = spent / budget.monthlyLimit * 100;

    // Check the 80% warning.
    if (percentage >= 80) {
      await _sendAlertIfNeeded(
        budget: budget,
        threshold: 80,
        month: month,
        year: year,
        title: 'Budget Warning: ${budget.category}',
        body: 'You have used 80% of your ${budget.category} budget.',
      );
    }

    // Check the 100% budget limit.
    if (percentage >= 100) {
      await _sendAlertIfNeeded(
        budget: budget,
        threshold: 100,
        month: month,
        year: year,
        title: 'Budget Limit Reached!',
        body: 'You have reached or exceeded your ${budget.category} budget.',
      );
    }
  }

  Future<void> _sendAlertIfNeeded({
    required BudgetModel budget,
    required int threshold,
    required int month,
    required int year,
    required String title,
    required String body,
  }) async {
    final alreadySent = await DatabaseHelper.instance.hasBudgetAlertBeenSent(
      budgetId: budget.id,
      threshold: threshold,
      month: month,
      year: year,
    );

    if (alreadySent) return;

    await NotificationService.instance.showNotification(
      id: _notificationId(budget.id, threshold, month, year),
      title: title,
      body: body,
    );

    await DatabaseHelper.instance.markBudgetAlertAsSent(
      budgetId: budget.id,
      threshold: threshold,
      month: month,
      year: year,
    );
  }

  int _notificationId(String budgetId, int threshold, int month, int year) {
    final value = '$budgetId-$threshold-$month-$year';

    return value.hashCode & 0x7fffffff;
  }
}
