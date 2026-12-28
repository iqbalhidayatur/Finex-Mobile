import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'controllers/app_settings_controller.dart';
import 'controllers/auth_controller.dart';
import 'core/app_colors.dart';
import 'core/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    AuthController.shared.ensureInitialized(),
    AppSettingsController.shared.ensureInitialized(),
  ]);
  runApp(const FinanceApp());
}

class FinanceApp extends StatefulWidget {
  const FinanceApp({super.key});

  @override
  State<FinanceApp> createState() => _FinanceAppState();
}

class _FinanceAppState extends State<FinanceApp> {
  final AppSettingsController _settings = AppSettingsController.shared;

  @override
  Widget build(BuildContext context) {
    final lightBase = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
      ),
    );
    final darkBase = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.dark,
      ),
    );

    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => MaterialApp.router(
        debugShowCheckedModeBanner: false,
        title: 'Finance',
        theme: lightBase.copyWith(
          textTheme: GoogleFonts.plusJakartaSansTextTheme(lightBase.textTheme),
        ),
        darkTheme: darkBase.copyWith(
          textTheme: GoogleFonts.plusJakartaSansTextTheme(darkBase.textTheme),
        ),
        themeMode: _settings.themeMode,
        routerConfig: appRouter,
      ),
    );
  }
}
