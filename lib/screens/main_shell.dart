import 'package:lifemaxxing/screens/plan_screen.dart';
import 'package:flutter/material.dart';
import 'package:lifemaxxing/screens/home_screen.dart';
import 'package:lifemaxxing/services/auth_service.dart';
import 'package:lifemaxxing/screens/wellness_screen.dart';
import 'package:lifemaxxing/screens/finance_screen.dart';
import 'package:lifemaxxing/screens/insights_screen.dart';
import 'package:lifemaxxing/screens/magic_sheet.dart';
import 'package:lifemaxxing/screens/health_widgets.dart';
import 'package:lifemaxxing/screens/profile_screen.dart';
import 'package:lifemaxxing/services/notification_service.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static const _titles = ['Dashboard', 'Plan', 'Wellness', 'Finance', 'Insights'];

  final _notifications = NotificationService.instance;

  @override
  void initState() {
    super.initState();
    _notifications.openDashboard.addListener(_goToDashboard);
    // Ask for POST_NOTIFICATIONS (Android 13+) once the app is on screen.
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => _notifications.requestPermission());
  }

  @override
  void dispose() {
    _notifications.openDashboard.removeListener(_goToDashboard);
    super.dispose();
  }

  /// A reminder was tapped: close any open page or sheet, show the Dashboard.
  void _goToDashboard() {
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() => _index = 0);
  }

    List<Widget> get _pages => [
        HomeScreen(onNavigate: (i) => setState(() => _index = i)),
        const PlanScreen(),
        const WellnessScreen(),
        const FinanceScreen(),
        const InsightsScreen(),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profile',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Log out',
            onPressed: () => AuthService().signOut(),
          ),
        ],
      ),
      body: IndexedStack(index: _index, children: _pages),
      // Centered so it never covers the per-screen + buttons (bottom right).
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _index == 4
          ? null
          : FloatingActionButton(
              heroTag: 'magicBox',
              tooltip: 'Magic box',
              backgroundColor: hInk,
              foregroundColor: Colors.white,
              onPressed: () => showMagicBox(context),
              child: const Icon(Icons.auto_awesome),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.checklist), label: 'Plan'),
          NavigationDestination(
              icon: Icon(Icons.favorite_outline), label: 'Wellness'),
          NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              label: 'Finance'),
          NavigationDestination(
              icon: Icon(Icons.auto_awesome), label: 'Insights'),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  final String label;
  const _Placeholder(this.label);

  @override
  Widget build(BuildContext context) =>
      Center(child: Text('$label (coming soon)'));
}