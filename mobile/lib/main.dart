import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'views/login_view.dart';
import 'views/home_view.dart';
import 'services/api_service.dart';
import 'services/push_notification_service.dart';
import 'services/admob_service.dart';
import 'services/subscription_service.dart';
import 'theme/acid_night_colors.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Carica immediatamente la cache locale di utenti e avatar per rendering istantaneo
  try {
    await ApiService().loadLocalCache();
  } catch (_) {}

  // Inizializza Firebase con tolleranza d'errore (non blocca mai l'avvio della UI)
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase initializeApp notice: $e');
  }

  // Esegui prima l'auto-login così ApiService().currentUser è già pronto
  // quando PushNotificationService intercetta una push cliccata a freddo (app chiusa)!
  bool isLoggedIn = false;
  try {
    final initialUser = await ApiService().tryAutoLogin();
    isLoggedIn = initialUser != null;
  } catch (e) {
    debugPrint('AutoLogin notice: $e');
  }

  // Inizializza notifiche push Firebase e canali di sistema
  try {
    await PushNotificationService.instance.initialize();
    if (isLoggedIn) {
      unawaited(PushNotificationService.instance.syncCurrentDeviceToken());
    }
  } catch (e) {
    debugPrint('PushNotificationService initialize notice: $e');
  }

  runApp(FantaEventiApp(isLoggedIn: isLoggedIn));

  // Inizializza in background consenso GDPR/AdMob e ascoltatore abbonamento Store senza rallentare l'avvio della UI
  unawaited(AdMobService.instance.initializeAndGatherConsent());
  unawaited(SubscriptionService.instance.initialize());
}

class FantaEventiApp extends StatelessWidget {
  final bool isLoggedIn;
  const FantaEventiApp({super.key, required this.isLoggedIn});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: PushNotificationService.navigatorKey,
      title: 'FantaEventi',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AcidNightColors.background,
        primaryColor: AcidNightColors.lime,
        dividerColor: AcidNightColors.border,
        hintColor: AcidNightColors.muted,
        colorScheme: const ColorScheme.dark(
          primary: AcidNightColors.lime,
          secondary: AcidNightColors.purple,
          surface: AcidNightColors.surface,
          error: AcidNightColors.red,
          onPrimary: AcidNightColors.background,
          onSecondary: AcidNightColors.white,
          onSurface: AcidNightColors.textPrimary,
          onError: AcidNightColors.white,
        ),
        textTheme: GoogleFonts.interTextTheme(
          ThemeData.dark().textTheme,
        ).apply(
          bodyColor: AcidNightColors.textPrimary,
          displayColor: AcidNightColors.white,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: AcidNightColors.surface,
          elevation: 0,
          titleTextStyle: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AcidNightColors.white,
          ),
          iconTheme: const IconThemeData(color: AcidNightColors.white),
        ),
        cardTheme: CardThemeData(
          color: AcidNightColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: AcidNightColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: AcidNightColors.surface,
        ),
        useMaterial3: true,
      ),
      builder: (context, child) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child,
      ),
      home: isLoggedIn ? const HomeView() : const LoginView(),
    );
  }
}
