import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../controllers/auth_controller.dart';
import '../models/models.dart';

/// Penyimpanan lokal wallet berbasis SharedPreferences (JSON) per user.
class WalletLocalStorage {
  WalletLocalStorage({
    SharedPreferences? prefs,
    String Function()? userIdProvider,
  })  : _prefs = prefs,
        _userIdProvider = userIdProvider;

  static const storageKey = 'finex_wallets_v1';

  /// Wallet default yang selaras dengan UI dashboard & management.
  static List<Wallet> defaultWalletsFor(String userId) => <Wallet>[
        Wallet(
          id: 'wallet-main',
          userId: userId,
          name: 'Main',
          type: WalletType.main,
        ),
        Wallet(
          id: 'wallet-1',
          userId: userId,
          name: 'Wallet 1',
          type: WalletType.monthlyExpense,
        ),
        Wallet(
          id: 'wallet-2',
          userId: userId,
          name: 'Wallet 2',
          type: WalletType.savings,
        ),
        Wallet(
          id: 'wallet-3',
          userId: userId,
          name: 'Wallet 3',
          type: WalletType.other,
        ),
      ];

  SharedPreferences? _prefs;
  final String Function()? _userIdProvider;

  String get _userId =>
      _userIdProvider?.call() ?? AuthController.shared.currentUserId;

  String get _userStorageKey => '${storageKey}_$_userId';

  Future<SharedPreferences> get _instance async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<List<Wallet>> loadWallets() async {
    final prefs = await _instance;
    final raw = prefs.getString(_userStorageKey);
    if (raw == null || raw.isEmpty) {
      return List.unmodifiable(defaultWalletsFor(_userId));
    }

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => Wallet.fromMap(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return List.unmodifiable(defaultWalletsFor(_userId));
    }
  }

  Future<void> saveWallets(List<Wallet> wallets) async {
    final prefs = await _instance;
    await prefs.setString(
      _userStorageKey,
      jsonEncode(wallets.map((w) => w.toMap()).toList(growable: false)),
    );
  }
}
