import 'transaction.dart';

enum WalletType { main, monthlyExpense, savings, other }

extension WalletTypeLabel on WalletType {
  String get label {
    switch (this) {
      case WalletType.main:
        return 'Main Wallet';
      case WalletType.monthlyExpense:
        return 'Monthly Expense';
      case WalletType.savings:
        return 'Savings';
      case WalletType.other:
        return 'Other';
    }
  }
}

class Wallet {
  const Wallet({
    required this.id,
    required this.name,
    required this.userId,
    this.type = WalletType.other,
    this.balance = 0,
    this.transactions = const [],
  });

  final String id;
  final String name;

  /// Relasi ke [User].
  final String userId;

  final WalletType type;
  final int balance;

  /// Relasi ke [Transaction] yang dimiliki wallet ini.
  final List<Transaction> transactions;

  int get totalIncome =>
      transactions.where((t) => t.isIncome).fold(0, (sum, t) => sum + t.amount);

  int get totalExpense => transactions
      .where((t) => t.isExpense)
      .fold(0, (sum, t) => sum + t.amount);

  /// Saldo akhir berdasarkan saldo awal + transaksi.
  int get computedBalance => balance + totalIncome - totalExpense;

  Wallet copyWith({
    String? id,
    String? name,
    String? userId,
    WalletType? type,
    int? balance,
    List<Transaction>? transactions,
  }) {
    return Wallet(
      id: id ?? this.id,
      name: name ?? this.name,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      balance: balance ?? this.balance,
      transactions: transactions ?? this.transactions,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'userId': userId,
      'type': type.name,
      'balance': balance,
      'transactions': transactions.map((t) => t.toMap()).toList(),
    };
  }

  factory Wallet.fromMap(Map<String, dynamic> map) {
    return Wallet(
      id: map['id'] as String,
      name: (map['name'] ?? '') as String,
      userId: map['userId'] as String,
      type: WalletType.values.byName((map['type'] ?? 'other') as String),
      balance: (map['balance'] as num?)?.toInt() ?? 0,
      transactions: (map['transactions'] as List<dynamic>? ?? [])
          .map((e) => Transaction.fromMap(e as Map<String, dynamic>))
          .toList(),
    );
  }

  @override
  String toString() {
    return 'Wallet(id: $id, name: $name, userId: $userId, type: ${type.name}, balance: $balance, transactions: ${transactions.length})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Wallet && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
