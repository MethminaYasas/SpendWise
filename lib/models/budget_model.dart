class BudgetModel {
  final String id;
  final String category;
  final double monthlyLimit;
  final int month;
  final int year;

  const BudgetModel({
    required this.id,
    required this.category,
    required this.monthlyLimit,
    required this.month,
    required this.year,
  });

  double get remaining => monthlyLimit;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'category': category,
      'monthly_limit': monthlyLimit,
      'month': month,
      'year': year,
    };
  }

  factory BudgetModel.fromMap(Map<String, dynamic> map) {
    return BudgetModel(
      id: map['id'] as String,
      category: map['category'] as String,
      monthlyLimit: (map['monthly_limit'] as num).toDouble(),
      month: map['month'] as int,
      year: map['year'] as int,
    );
  }
}
