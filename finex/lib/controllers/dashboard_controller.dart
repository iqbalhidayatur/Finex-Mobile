import 'package:flutter/foundation.dart';

import '../core/currency_formatter.dart';
import '../data/saving_goal_local_storage.dart';
import '../data/transaction_local_storage.dart';
import '../data/wallet_local_storage.dart';
import '../models/models.dart';
import 'auth_controller.dart';

class MonthlyStat {
  const MonthlyStat({
    required this.label,
    required this.income,
    required this.expense,
  });

  final String label;
  final int income;
  final int expense;

  int get net => income - expense;
  bool get hasActivity => income > 0 || expense > 0;
}

/// Hasil pengecekan saldo sebelum menyimpan outcome.
class OutcomeCheck {
  const OutcomeCheck({
    required this.canProceed,
    this.shortfall = 0,
    this.mainAvailable = 0,
    this.reason,
  });

  final bool canProceed;
  final int shortfall;
  final int mainAvailable;
  final String? reason;

  bool get needsMainConfirmation => canProceed && shortfall > 0;
}

/// Controller dashboard: mengelola income/outcome, saving goals, wallet,
/// statistik bulanan, dan penyimpanan lokal.
class DashboardController extends ChangeNotifier {
  DashboardController({
    TransactionLocalStorage? storage,
    SavingGoalLocalStorage? goalStorage,
    WalletLocalStorage? walletStorage,
  })  : _storage = storage ?? TransactionLocalStorage(),
        _goalStorage = goalStorage ?? SavingGoalLocalStorage(),
        _walletStorage = walletStorage ?? WalletLocalStorage();

  /// Instance bersama yang dipakai Dashboard & Report agar tetap sinkron.
  static final DashboardController shared = DashboardController();

  final TransactionLocalStorage _storage;
  final SavingGoalLocalStorage _goalStorage;
  final WalletLocalStorage _walletStorage;

  bool _initialized = false;
  Future<void>? _inFlightInit;

  static const _monthLabels = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  List<Transaction> _transactions = const [];
  List<SavingGoal> _goals = const [];
  List<Wallet> _wallets = const [];
  bool _isLoading = false;

  List<Transaction> get transactions => _transactions;
  List<SavingGoal> get goals => _goals;
  List<Wallet> get wallets => _wallets;
  bool get isLoading => _isLoading;

  /// Goal utama (pertama) yang ditampilkan di kartu Saving Goals.
  SavingGoal? get primaryGoal => _goals.isEmpty ? null : _goals.first;

  int get totalIncome => _transactions
      .where((t) => t.isIncome)
      .fold(0, (sum, t) => sum + t.amount);

  int get totalExpense => _transactions
      .where((t) => t.isExpense)
      .fold(0, (sum, t) => sum + t.amount);

  /// Total saldo dihitung murni dari transaksi (wallet hanya container,
  /// tidak menambah income maupun saldo saat ditambahkan).
  int get balance => totalIncome - totalExpense;

  /// Wallet utama (tipe [WalletType.main]) yang menutup kekurangan saldo.
  Wallet? get mainWallet {
    for (final w in _wallets) {
      if (w.type == WalletType.main) return w;
    }
    return null;
  }

  /// Alokasi perubahan saldo sebuah transaksi ke wallet-wallet.
  /// Untuk outcome yang kekurangan, `coveredByMain` dibebankan ke wallet utama
  /// sehingga total pengeluaran tetap dihitung tepat satu kali.
  Map<String, int> _allocation(Transaction t) {
    if (t.isIncome) return {t.walletId: t.amount};
    final cover = t.coveredByMain ?? 0;
    final main = mainWallet;
    if (cover > 0 && main != null && main.id != t.walletId) {
      return {
        t.walletId: -(t.amount - cover),
        main.id: -cover,
      };
    }
    return {t.walletId: -t.amount};
  }

  int _walletBalanceExcluding(
    String walletId, {
    String? excludeId,
    List<Transaction>? transactions,
  }) {
    final list = transactions ?? _transactions;
    return list
        .where((t) => t.id != excludeId)
        .fold(0, (sum, t) => sum + (_allocation(t)[walletId] ?? 0));
  }

  /// Saldo satu wallet = akumulasi transaksi yang dialokasikan ke [walletId].
  /// [excludeId] dipakai saat menghitung ulang saat edit transaksi.
  int walletBalance(String walletId, {String? excludeId}) =>
      _walletBalanceExcluding(walletId, excludeId: excludeId);

  /// Cek apakah [candidate] bisa disimpan tanpa membuat saldo wallet minus.
  /// Dipakai saat menambah maupun mengedit transaksi (`excludeId` = id lama).
  OutcomeCheck checkOutcome(
    Transaction candidate, {
    String? excludeId,
  }) {
    if (candidate.isIncome) return const OutcomeCheck(canProceed: true);

    final available =
        _walletBalanceExcluding(candidate.walletId, excludeId: excludeId);
    if (candidate.amount <= available) {
      return const OutcomeCheck(canProceed: true);
    }

    final shortfall = candidate.amount - available;
    final main = mainWallet;
    if (main == null) {
      return const OutcomeCheck(
        canProceed: false,
        reason: 'Wallet utama (Main) tidak ditemukan.',
      );
    }
    if (main.id == candidate.walletId) {
      return OutcomeCheck(
        canProceed: false,
        reason: 'Saldo ${main.name} tidak mencukupi untuk transaksi ini.',
      );
    }

    final mainAvailable =
        _walletBalanceExcluding(main.id, excludeId: excludeId);
    if (mainAvailable < shortfall) {
      return OutcomeCheck(
        canProceed: false,
        shortfall: shortfall,
        mainAvailable: mainAvailable,
        reason:
            'Saldo ${main.name} tidak mencukupi (butuh ${formatRupiah(shortfall)}, tersedia ${formatRupiah(mainAvailable)}).',
      );
    }

    return OutcomeCheck(
      canProceed: true,
      shortfall: shortfall,
      mainAvailable: mainAvailable,
    );
  }

  /// 5 transaksi terakhir diurutkan berdasarkan tanggal terbaru.
  List<Transaction> recentTransactions({int limit = 5}) {
    final sorted = [..._transactions]..sort((a, b) => b.date.compareTo(a.date));
    return sorted.take(limit).toList();
  }

  /// Statistik income & expense untuk [months] bulan terakhir (termasuk bulan ini).
  List<MonthlyStat> monthlyStats({int months = 5}) {
    final now = DateTime.now();
    return List.generate(months, (i) {
      final month = DateTime(now.year, now.month - (months - 1) + i, 1);
      final inMonth = _transactions.where(
        (t) => t.date.year == month.year && t.date.month == month.month,
      );
      final income =
          inMonth.where((t) => t.isIncome).fold(0, (sum, t) => sum + t.amount);
      final expense =
          inMonth.where((t) => t.isExpense).fold(0, (sum, t) => sum + t.amount);
      return MonthlyStat(
        label: _monthLabels[month.month - 1],
        income: income,
        expense: expense,
      );
    });
  }

  Future<void> init() async {
    if (_inFlightInit != null) return _inFlightInit!;
    _inFlightInit = _runInit();
    try {
      await _inFlightInit;
    } finally {
      _inFlightInit = null;
    }
  }

  Future<void> _runInit() async {
    _isLoading = true;
    try {
      final results = await Future.wait([
        _storage.loadTransactions(),
        _goalStorage.loadGoals(),
        _walletStorage.loadWallets(),
      ]);
      _transactions = results[0] as List<Transaction>;
      _goals = results[1] as List<SavingGoal>;
      _wallets = results[2] as List<Wallet>;
      _initialized = true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Memuat data sekali saja; aman dipanggil dari beberapa halaman.
  Future<void> ensureInitialized() {
    return _initialized ? Future<void>.value() : init();
  }

  /// Memuat ulang database lokal untuk user yang sedang aktif.
  Future<void> reloadForUser() async {
    _initialized = false;
    _transactions = const [];
    _goals = const [];
    _wallets = const [];
    await init();
  }

  Future<void> _commitTransactions(List<Transaction> next) async {
    final previous = _transactions;
    _transactions = next;
    notifyListeners();
    try {
      await _storage.saveTransactions(next);
    } catch (_) {
      _transactions = previous;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> addTransaction(Transaction transaction) async {
    await _commitTransactions([..._transactions, transaction]);
  }

  Future<void> updateTransaction(Transaction updated) async {
    await _commitTransactions(
      _transactions
          .map((t) => t.id == updated.id ? updated : t)
          .toList(growable: false),
    );
  }

  Future<void> deleteTransaction(String id) async {
    await _commitTransactions(
      _transactions.where((t) => t.id != id).toList(growable: false),
    );
  }

  Future<void> _commitGoals(List<SavingGoal> next) async {
    final previous = _goals;
    _goals = next;
    notifyListeners();
    try {
      await _goalStorage.saveGoals(next);
    } catch (_) {
      _goals = previous;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> createGoal({
    required String title,
    required int targetAmount,
  }) async {
    final goal = SavingGoal(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title.trim(),
      targetAmount: targetAmount,
    );
    await _commitGoals([..._goals, goal]);
  }

  Future<void> updateGoalTarget(
    String goalId, {
    required int targetAmount,
    String? title,
  }) async {
    await _commitGoals(
      _goals
          .map(
            (g) => g.id == goalId
                ? g.copyWith(
                    targetAmount: targetAmount,
                    title: title?.trim() ?? g.title,
                  )
                : g,
          )
          .toList(growable: false),
    );
  }

  Future<void> addSaving(String goalId, int amount) async {
    await _commitGoals(
      _goals
          .map(
            (g) => g.id == goalId
                ? g.copyWith(savedAmount: g.savedAmount + amount)
                : g,
          )
          .toList(growable: false),
    );
  }

  Future<void> _commitWallets(List<Wallet> next) async {
    final previous = _wallets;
    _wallets = next;
    notifyListeners();
    try {
      await _walletStorage.saveWallets(next);
    } catch (_) {
      _wallets = previous;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> addWallet({
    required String name,
    required WalletType type,
  }) async {
    final wallet = Wallet(
      id: 'wallet-${DateTime.now().microsecondsSinceEpoch}',
      userId: AuthController.shared.currentUserId,
      name: name.trim(),
      type: type,
      balance: 0,
    );
    await _commitWallets([..._wallets, wallet]);
  }

  Future<void> updateWallet(
    String id, {
    required String name,
    required WalletType type,
  }) async {
    await _commitWallets(
      _wallets
          .map(
            (w) => w.id == id
                ? w.copyWith(
                    name: name.trim(),
                    type: type,
                  )
                : w,
          )
          .toList(growable: false),
    );
  }

  Future<void> deleteWallet(String id) async {
    await _commitWallets(
      _wallets.where((w) => w.id != id).toList(growable: false),
    );
  }
}
