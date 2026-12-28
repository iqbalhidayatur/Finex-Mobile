enum TransactionType { income, expense }

class Transaction {
  const Transaction({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.walletId,
    required this.date,
    this.walletName,
    this.note,
    this.category,
    this.coveredByMain,
  });

  final String id;
  final String title;
  final int amount;
  final TransactionType type;

  /// Relasi ke [Wallet].
  final String walletId;

  /// Nama wallet untuk tampilan (denormalized dari Wallet).
  final String? walletName;

  final DateTime date;
  final String? note;
  final String? category;

  /// Bagian dari outcome yang ditutup dari wallet utama (Main)
  /// saat saldo wallet tujuan tidak mencukupi.
  final int? coveredByMain;

  bool get isIncome => type == TransactionType.income;
  bool get isExpense => type == TransactionType.expense;

  /// Amount with sign, useful for balance calculations.
  int get signedAmount => isIncome ? amount : -amount;

  Transaction copyWith({
    String? id,
    String? title,
    int? amount,
    TransactionType? type,
    String? walletId,
    String? walletName,
    DateTime? date,
    String? note,
    String? category,
    int? coveredByMain,
  }) {
    return Transaction(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      walletId: walletId ?? this.walletId,
      walletName: walletName ?? this.walletName,
      date: date ?? this.date,
      note: note ?? this.note,
      category: category ?? this.category,
      coveredByMain: coveredByMain ?? this.coveredByMain,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'amount': amount,
      'type': type.name,
      'walletId': walletId,
      'walletName': walletName,
      'date': date.toIso8601String(),
      'note': note,
      'category': category,
      'coveredByMain': coveredByMain,
    };
  }

  factory Transaction.fromMap(Map<String, dynamic> map) {
    return Transaction(
      id: map['id'] as String,
      title: (map['title'] ?? '') as String,
      amount: (map['amount'] as num).toInt(),
      type: TransactionType.values.byName(map['type'] as String),
      walletId: (map['walletId'] ?? '') as String,
      walletName: map['walletName'] as String?,
      date: DateTime.parse(map['date'] as String),
      note: map['note'] as String?,
      category: map['category'] as String?,
      coveredByMain: (map['coveredByMain'] as num?)?.toInt(),
    );
  }

  @override
  String toString() {
    return 'Transaction(id: $id, title: $title, amount: $amount, type: ${type.name}, walletId: $walletId, coveredByMain: $coveredByMain, date: $date)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Transaction && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
