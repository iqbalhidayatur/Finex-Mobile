import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SavedAccount {
  const SavedAccount({required this.name, required this.email});

  final String name;
  final String email;

  Map<String, dynamic> toMap() => {'name': name, 'email': email};

  factory SavedAccount.fromMap(Map<String, dynamic> map) => SavedAccount(
        name: (map['name'] ?? '') as String,
        email: (map['email'] ?? '') as String,
      );
}

/// Mengelola profil user, password, tema (Light/Dark), dan akun aktif.
class AppSettingsController extends ChangeNotifier {
  AppSettingsController({SharedPreferences? prefs}) : _prefs = prefs;

  static final AppSettingsController shared = AppSettingsController();

  static const _keyName = 'finex_user_name_v1';
  static const _keyEmail = 'finex_user_email_v1';
  static const _keyPassword = 'finex_user_password_v1';
  static const _keyDarkMode = 'finex_dark_mode_v1';
  static const _keyExportPath = 'finex_export_path_v1';
  static const _keyAccounts = 'finex_saved_accounts_v1';

  SharedPreferences? _prefs;
  bool _initialized = false;

  String _name = 'Serenity Dev.';
  String _email = 'serenity@gmail.com';
  String _password = 'password123';
  bool _isDarkMode = false;
  String? _exportPath;
  List<SavedAccount> _accounts = const [
    SavedAccount(name: 'Serenity Dev.', email: 'serenity@gmail.com'),
  ];

  String get name => _name;
  String get email => _email;
  bool get isDarkMode => _isDarkMode;
  String? get exportPath => _exportPath;
  ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;
  List<SavedAccount> get accounts => _accounts;

  Future<SharedPreferences> get _instance async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<void> ensureInitialized() {
    return _initialized ? Future<void>.value() : init();
  }

  Future<void> init() async {
    final prefs = await _instance;
    _name = prefs.getString(_keyName) ?? _name;
    _email = prefs.getString(_keyEmail) ?? _email;
    _password = prefs.getString(_keyPassword) ?? _password;
    _isDarkMode = prefs.getBool(_keyDarkMode) ?? false;
    final savedExportPath = prefs.getString(_keyExportPath);
    _exportPath = (savedExportPath != null && savedExportPath.trim().isNotEmpty)
        ? savedExportPath.trim()
        : null;

    final rawAccounts = prefs.getString(_keyAccounts);
    if (rawAccounts != null && rawAccounts.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawAccounts) as List<dynamic>;
        _accounts = decoded
            .map((e) => SavedAccount.fromMap(e as Map<String, dynamic>))
            .toList(growable: false);
      } catch (_) {
        _accounts = [SavedAccount(name: _name, email: _email)];
      }
    } else {
      _accounts = [SavedAccount(name: _name, email: _email)];
    }

    _initialized = true;
    notifyListeners();
  }

  Future<void> updateProfile({
    required String name,
    required String email,
  }) async {
    final nextName = name.trim();
    final nextEmail = email.trim();
    final oldEmail = _email;
    _name = nextName;
    _email = nextEmail;

    final updatedAccounts = _accounts
        .map(
          (a) => a.email == oldEmail
              ? SavedAccount(name: nextName, email: nextEmail)
              : a,
        )
        .toList(growable: false);
    if (!updatedAccounts.any((a) => a.email == nextEmail)) {
      _accounts = [
        ...updatedAccounts,
        SavedAccount(name: nextName, email: nextEmail),
      ];
    } else {
      _accounts = updatedAccounts;
    }

    notifyListeners();
    final prefs = await _instance;
    await prefs.setString(_keyName, _name);
    await prefs.setString(_keyEmail, _email);
    await _saveAccounts(prefs);
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (currentPassword != _password) {
      return false;
    }
    _password = newPassword;
    final prefs = await _instance;
    await prefs.setString(_keyPassword, _password);
    return true;
  }

  Future<void> setDarkMode(bool value) async {
    if (_isDarkMode == value) return;
    _isDarkMode = value;
    notifyListeners();
    final prefs = await _instance;
    await prefs.setBool(_keyDarkMode, _isDarkMode);
  }

  Future<void> setExportPath(String? path) async {
    final trimmed = path?.trim();
    _exportPath = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    notifyListeners();
    final prefs = await _instance;
    if (_exportPath == null) {
      await prefs.remove(_keyExportPath);
    } else {
      await prefs.setString(_keyExportPath, _exportPath!);
    }
  }

  Future<void> switchAccount({
    required String name,
    required String email,
  }) async {
    final nextName = name.trim();
    final nextEmail = email.trim();
    _name = nextName;
    _email = nextEmail;

    if (!_accounts.any((a) => a.email == nextEmail)) {
      _accounts = [
        ..._accounts,
        SavedAccount(name: nextName, email: nextEmail),
      ];
    }

    notifyListeners();
    final prefs = await _instance;
    await prefs.setString(_keyName, _name);
    await prefs.setString(_keyEmail, _email);
    await _saveAccounts(prefs);
  }

  Future<void> _saveAccounts(SharedPreferences prefs) async {
    await prefs.setString(
      _keyAccounts,
      jsonEncode(_accounts.map((a) => a.toMap()).toList(growable: false)),
    );
  }
}
