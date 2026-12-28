import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../controllers/auth_controller.dart';
import '../models/models.dart';
import 'dummy_transactions.dart';

/// Penyimpanan lokal transaksi berbasis SharedPreferences (JSON) per user.
class TransactionLocalStorage {
  TransactionLocalStorage({
    SharedPreferences? prefs,
    String Function()? userIdProvider,
  })  : _prefs = prefs,
        _userIdProvider = userIdProvider;

  static const storageKey = 'finex_transactions_v1';
  static const dummySeededKey = 'finex_dummy_seeded_v1';

  SharedPreferences? _prefs;
  final String Function()? _userIdProvider;

  String get _userId =>
      _userIdProvider?.call() ?? AuthController.shared.currentUserId;

  String get _userStorageKey => '${storageKey}_$_userId';
  String get _userDummySeededKey => '${dummySeededKey}_$_userId';

  Future<SharedPreferences> get _instance async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<List<Transaction>> loadTransactions() async {
    final prefs = await _instance;
    final raw = prefs.getString(_userStorageKey);

    List<Transaction> existing = const [];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        existing = decoded
            .map((e) => Transaction.fromMap(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        existing = const [];
      }
    }

    // Seed data dummy tepat satu kali khusus untuk akun demo.
    if (_userId == AuthController.demoUserId &&
        prefs.getBool(_userDummySeededKey) != true) {
      final seed = dummyTransactions();
      final existingIds = existing.map((t) => t.id).toSet();
      final merged = [
        ...existing,
        ...seed.where((t) => !existingIds.contains(t.id)),
      ];
      await saveTransactions(merged);
      await prefs.setBool(_userDummySeededKey, true);
      return merged;
    }

    return existing;
  }

  Future<void> saveTransactions(List<Transaction> transactions) async {
    final prefs = await _instance;
    final encoded = jsonEncode(
      transactions.map((t) => t.toMap()).toList(growable: false),
    );
    await prefs.setString(_userStorageKey, encoded);
  }
}
