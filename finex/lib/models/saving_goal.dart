class SavingGoal {
  const SavingGoal({
    required this.id,
    required this.title,
    required this.targetAmount,
    this.savedAmount = 0,
    this.deadline,
  });

  final String id;
  final String title;
  final int targetAmount;
  final int savedAmount;
  final DateTime? deadline;

  double get progress =>
      targetAmount <= 0 ? 0.0 : (savedAmount / targetAmount).clamp(0.0, 1.0);

  String get progressLabel {
    final pct = progress * 100;
    if (pct <= 0) return '0%';
    if (pct >= 100) return '100%';
    if (pct < 10 && pct != pct.roundToDouble()) {
      return '${pct.toStringAsFixed(1)}%';
    }
    return '${pct.toStringAsFixed(0)}%';
  }

  int get remaining =>
      targetAmount - savedAmount > 0 ? targetAmount - savedAmount : 0;

  bool get isCompleted => savedAmount >= targetAmount;

  SavingGoal copyWith({
    String? id,
    String? title,
    int? targetAmount,
    int? savedAmount,
    DateTime? deadline,
  }) {
    return SavingGoal(
      id: id ?? this.id,
      title: title ?? this.title,
      targetAmount: targetAmount ?? this.targetAmount,
      savedAmount: savedAmount ?? this.savedAmount,
      deadline: deadline ?? this.deadline,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'targetAmount': targetAmount,
      'savedAmount': savedAmount,
      'deadline': deadline?.toIso8601String(),
    };
  }

  factory SavingGoal.fromMap(Map<String, dynamic> map) {
    return SavingGoal(
      id: map['id'] as String,
      title: (map['title'] ?? 'Saving Goals') as String,
      targetAmount: (map['targetAmount'] as num).toInt(),
      savedAmount: (map['savedAmount'] as num?)?.toInt() ?? 0,
      deadline: map['deadline'] != null
          ? DateTime.parse(map['deadline'] as String)
          : null,
    );
  }

  @override
  String toString() {
    return 'SavingGoal(id: $id, title: $title, targetAmount: $targetAmount, savedAmount: $savedAmount)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SavingGoal && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
