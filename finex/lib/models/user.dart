import 'wallet.dart';

class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
    this.wallets = const [],
  });

  final String id;
  final String name;
  final String email;
  final String? avatarUrl;

  /// Relasi ke [Wallet] yang dimiliki user ini.
  final List<Wallet> wallets;

  /// Total saldo dari seluruh wallet.
  int get totalBalance => wallets.fold(0, (sum, w) => sum + w.computedBalance);

  /// Total pemasukan dari seluruh wallet.
  int get totalIncome => wallets.fold(0, (sum, w) => sum + w.totalIncome);

  /// Total pengeluaran dari seluruh wallet.
  int get totalExpense => wallets.fold(0, (sum, w) => sum + w.totalExpense);

  User copyWith({
    String? id,
    String? name,
    String? email,
    String? avatarUrl,
    List<Wallet>? wallets,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      wallets: wallets ?? this.wallets,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'avatarUrl': avatarUrl,
      'wallets': wallets.map((w) => w.toMap()).toList(),
    };
  }

  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'] as String,
      name: (map['name'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      avatarUrl: map['avatarUrl'] as String?,
      wallets: (map['wallets'] as List<dynamic>? ?? [])
          .map((e) => Wallet.fromMap(e as Map<String, dynamic>))
          .toList(),
    );
  }

  @override
  String toString() {
    return 'User(id: $id, name: $name, email: $email, wallets: ${wallets.length})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is User && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
