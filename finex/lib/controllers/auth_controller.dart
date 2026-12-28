import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthAccount {
  const AuthAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
  });

  final String id;
  final String name;
  final String email;
  final String password;

  AuthAccount copyWith({
    String? id,
    String? name,
    String? email,
    String? password,
  }) {
    return AuthAccount(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      password: password ?? this.password,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'email': email,
        'password': password,
      };

  factory AuthAccount.fromMap(Map<String, dynamic> map) => AuthAccount(
        id: (map['id'] ?? '') as String,
        name: (map['name'] ?? '') as String,
        email: (map['email'] ?? '') as String,
        password: (map['password'] ?? '') as String,
      );
}

/// Mengelola autentikasi, akun demo, dan user session di SharedPreferences.
class AuthController extends ChangeNotifier {
  AuthController({SharedPreferences? prefs}) : _prefs = prefs;

  static final AuthController shared = AuthController();

  static const demoUserId = 'demo-user';
  static const demoEmail = 'user@gmail.com';
  static const demoPassword = 'user1234';
  static const demoAccount = AuthAccount(
    id: demoUserId,
    name: 'Demo User',
    email: demoEmail,
    password: demoPassword,
  );

  static const _keyAccounts = 'finex_auth_accounts_v1';
  static const _keyLoggedInIds = 'finex_logged_in_account_ids_v1';
  static const _keySessionUserId = 'finex_active_session_user_id_v1';
  static const _keyRememberedEmail = 'finex_remembered_email_v1';

  SharedPreferences? _prefs;
  bool _initialized = false;

  List<AuthAccount> _accounts = const [demoAccount];
  Set<String> _loggedInIds = <String>{};
  String? _activeUserId;
  String? _rememberedEmail;

  List<AuthAccount> get accounts => _accounts;
  List<AuthAccount> get loggedInAccounts => _accounts
      .where((a) => _loggedInIds.contains(a.id) || a.id == _activeUserId)
      .toList(growable: false);
  String? get rememberedEmail => _rememberedEmail;

  AuthAccount? get currentAccount {
    if (_activeUserId == null) return null;
    for (final a in _accounts) {
      if (a.id == _activeUserId) return a;
    }
    return null;
  }

  bool get isAuthenticated => currentAccount != null;
  String get currentUserId => currentAccount?.id ?? demoUserId;

  Future<SharedPreferences> get _instance async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<void> ensureInitialized() =>
      _initialized ? Future<void>.value() : init();

  Future<void> init() async {
    final prefs = await _instance;
    final rawAccounts = prefs.getString(_keyAccounts);

    List<AuthAccount> loaded = const [];
    if (rawAccounts != null && rawAccounts.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawAccounts) as List<dynamic>;
        loaded = decoded
            .map((e) => AuthAccount.fromMap(e as Map<String, dynamic>))
            .where((a) => a.id.isNotEmpty && a.email.isNotEmpty)
            .toList();
      } catch (_) {
        loaded = const [];
      }
    }

    // Pastikan akun demo selalu tersedia.
    final hasDemo =
        loaded.any((a) => a.email.toLowerCase() == demoEmail.toLowerCase());
    if (!hasDemo) {
      loaded = [demoAccount, ...loaded];
      await prefs.setString(
        _keyAccounts,
        jsonEncode(loaded.map((a) => a.toMap()).toList(growable: false)),
      );
    }

    _accounts = List.unmodifiable(loaded);
    _activeUserId = prefs.getString(_keySessionUserId);
    _loggedInIds = (prefs.getStringList(_keyLoggedInIds) ?? const <String>[])
        .toSet();
    if (_activeUserId != null) {
      _loggedInIds.add(_activeUserId!);
    }
    _rememberedEmail = prefs.getString(_keyRememberedEmail);
    _initialized = true;
    notifyListeners();
  }

  Future<void> _saveAccounts(SharedPreferences prefs) async {
    await prefs.setString(
      _keyAccounts,
      jsonEncode(_accounts.map((a) => a.toMap()).toList(growable: false)),
    );
  }

  Future<void> _saveLoggedInIds(SharedPreferences prefs) async {
    await prefs.setStringList(_keyLoggedInIds, _loggedInIds.toList());
  }

  /// Login dengan email & password. Mengembalikan pesan error atau `null` jika berhasil.
  Future<String?> login({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    await ensureInitialized();
    final normalizedEmail = email.trim().toLowerCase();
    AuthAccount? matched;
    for (final a in _accounts) {
      if (a.email.toLowerCase() == normalizedEmail) {
        matched = a;
        break;
      }
    }

    if (matched == null || matched.password != password) {
      return 'Email atau password salah.';
    }

    _activeUserId = matched.id;
    _loggedInIds.add(matched.id);
    final prefs = await _instance;
    await prefs.setString(_keySessionUserId, matched.id);
    await _saveLoggedInIds(prefs);
    if (rememberMe) {
      _rememberedEmail = matched.email;
      await prefs.setString(_keyRememberedEmail, matched.email);
    } else {
      _rememberedEmail = null;
      await prefs.remove(_keyRememberedEmail);
    }
    notifyListeners();
    return null;
  }

  /// Registrasi akun baru dan langsung memulai session.
  Future<String?> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await ensureInitialized();
    final normalizedEmail = email.trim().toLowerCase();
    final exists =
        _accounts.any((a) => a.email.toLowerCase() == normalizedEmail);
    if (exists) {
      return 'Email sudah terdaftar.';
    }

    final account = AuthAccount(
      id: 'user-${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      email: email.trim(),
      password: password,
    );

    _accounts = List.unmodifiable([..._accounts, account]);
    _activeUserId = account.id;
    _loggedInIds.add(account.id);

    final prefs = await _instance;
    await _saveAccounts(prefs);
    await _saveLoggedInIds(prefs);
    await prefs.setString(_keySessionUserId, account.id);
    notifyListeners();
    return null;
  }

  Future<void> switchAccount(AuthAccount account) async {
    await ensureInitialized();
    if (!_accounts.any((a) => a.id == account.id)) {
      _accounts = List.unmodifiable([..._accounts, account]);
    }
    _activeUserId = account.id;
    _loggedInIds.add(account.id);
    final prefs = await _instance;
    await _saveAccounts(prefs);
    await _saveLoggedInIds(prefs);
    await prefs.setString(_keySessionUserId, account.id);
    notifyListeners();
  }

  Future<String?> updateCurrentProfile({
    required String name,
    required String email,
  }) async {
    final current = currentAccount;
    if (current == null) return 'Sesi tidak ditemukan.';

    final normalizedEmail = email.trim().toLowerCase();
    final duplicate = _accounts.any(
      (a) => a.id != current.id && a.email.toLowerCase() == normalizedEmail,
    );
    if (duplicate) return 'Email sudah digunakan akun lain.';

    final updated = current.copyWith(
      name: name.trim(),
      email: email.trim(),
    );
    _accounts = List.unmodifiable(
      _accounts.map((a) => a.id == current.id ? updated : a),
    );
    notifyListeners();

    final prefs = await _instance;
    await _saveAccounts(prefs);
    return null;
  }

  Future<bool> changeCurrentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final current = currentAccount;
    if (current == null || current.password != currentPassword) {
      return false;
    }
    final updated = current.copyWith(password: newPassword);
    _accounts = List.unmodifiable(
      _accounts.map((a) => a.id == current.id ? updated : a),
    );
    notifyListeners();

    final prefs = await _instance;
    await _saveAccounts(prefs);
    return true;
  }

  Future<void> logout() async {
    _activeUserId = null;
    final prefs = await _instance;
    await prefs.remove(_keySessionUserId);
    notifyListeners();
  }
}
