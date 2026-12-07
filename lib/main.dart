import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:lifemaxxing/firebase_options.dart';
import 'package:lifemaxxing/screens/auth_screen.dart';
import 'package:lifemaxxing/screens/main_shell.dart';
import 'package:lifemaxxing/screens/welcome_screen.dart';
import 'package:lifemaxxing/services/deadline_reminders.dart';
import 'package:lifemaxxing/services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Local reminders (FR11). A failure here must never stop the app opening.
  var fromNotification = false;
  try {
    fromNotification = await NotificationService.instance.init();
    DeadlineReminders.instance.start();
  } catch (e) {
    debugPrint('Notifications unavailable: $e');
  }
  runApp(LifeMaxxingApp(fromNotification: fromNotification));
}

class LifeMaxxingApp extends StatelessWidget {
  /// True when the app was opened by tapping a reminder: skip the welcome
  /// screen and go straight to the Dashboard.
  final bool fromNotification;
  const LifeMaxxingApp({super.key, this.fromNotification = false});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LifeMaxxing',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF14213D),
        ).copyWith(
          primary: const Color(0xFF14213D),
          onPrimary: Colors.white,
          error: const Color(0xFFB5453A),
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F5F7),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF4F5F7),
          foregroundColor: Color(0xFF111418),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          indicatorColor: Color(0xFFD9DEE8),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF111418),
          foregroundColor: Colors.white,
        ),
      ),
      home: WelcomeGate(skip: fromNotification, next: const AuthGate()),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        return snapshot.hasData ? const MainShell() : const AuthScreen();
      },
    );
  }
}