import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../controllers/auth_controller.dart';
import '../models/models.dart';

/// Penyimpanan lokal saving goals berbasis SharedPreferences (JSON) per user.
class SavingGoalLocalStorage {
  SavingGoalLocalStorage({
    SharedPreferences? prefs,
    String Function()? userIdProvider,
  })  : _prefs = prefs,
        _userIdProvider = userIdProvider;

  static const storageKey = 'finex_saving_goals_v1';

  static const defaultGoal = SavingGoal(
    id: 'goal-main',
    title: 'Saving Goals',
    targetAmount: 5000000000,
    savedAmount: 0,
  );

  SharedPreferences? _prefs;
  final String Function()? _userIdProvider;

  String get _userId =>
      _userIdProvider?.call() ?? AuthController.shared.currentUserId;

  String get _userStorageKey => '${storageKey}_$_userId';

  Future<SharedPreferences> get _instance async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<List<SavingGoal>> loadGoals() async {
    final prefs = await _instance;
    final raw = prefs.getString(_userStorageKey);
    if (raw == null || raw.isEmpty) return const [defaultGoal];

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => SavingGoal.fromMap(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [defaultGoal];
    }
  }

  Future<void> saveGoals(List<SavingGoal> goals) async {
    final prefs = await _instance;
    await prefs.setString(
      _userStorageKey,
      jsonEncode(goals.map((g) => g.toMap()).toList(growable: false)),
    );
  }
}
