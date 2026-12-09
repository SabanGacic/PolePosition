import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api.dart';
import 'login_screen.dart';
import 'reference_data_screen.dart';
import 'karts_maintenance_screen.dart';
import 'reservations_page.dart';
import 'calendar_page.dart';
import 'reports_page.dart';
import 'dashboard_page.dart';

class _Module {
  final IconData icon;
  final String label;
  const _Module(this.icon, this.label);
}

const _modules = [
  _Module(Icons.dashboard, 'Kontrolna tabla'),
  _Module(Icons.calendar_month, 'Kalendar'),
  _Module(Icons.book_online, 'Rezervacije'),
  _Module(Icons.sports_motorsports, 'Kartovi i održavanje'),
  _Module(Icons.picture_as_pdf, 'Izvještaji'),
  _Module(Icons.settings, 'Šifrarnici'),
];

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _index = 0;
  String _name = '';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() => _name = p.getString('user_name') ?? '');
    });
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Odjava'),
        content: const Text('Da li ste sigurni da se želite odjaviti?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Ne')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Da')),
        ],
      ),
    );
    if (ok != true) return;
    await Api.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

  Widget _page(int i) {
    switch (i) {
      case 0:
        return const DashboardPage();
      case 1:
        return const CalendarPage();
      case 2:
        return const ReservationsPage();
      case 3:
        return const KartsMaintenanceScreen();
      case 4:
        return const ReportsPage();
      case 5:
        return const ReferenceDataScreen();
      default:
        return Center(
          child: Text(_modules[i].label,
              style: Theme.of(context).textTheme.headlineMedium),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: true,
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  const Icon(Icons.speed, size: 40, color: Colors.red),
                  const SizedBox(height: 8),
                  Text(_name, style: Theme.of(context).textTheme.titleSmall),
                ],
              ),
            ),
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: OutlinedButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout),
                    label: const Text('Odjava'),
                  ),
                ),
              ),
            ),
            destinations: _modules
                .map((m) => NavigationRailDestination(
                    icon: Icon(m.icon), label: Text(m.label)))
                .toList(),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: _page(_index)),
        ],
      ),
    );
  }
}