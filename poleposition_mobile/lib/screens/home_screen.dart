import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';


import '../services/api.dart';
import 'edit_profile_screen.dart';
import 'leaderboard_screen.dart';
import 'login_screen.dart';
import 'my_rides_screen.dart';
import 'notifications_screen.dart';
import 'recommendations_screen.dart';
import 'reservations_screen.dart';
import 'sessions_screen.dart';


class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});


  @override
  State<HomeScreen> createState() => _HomeScreenState();
}


class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;


  @override
  Widget build(BuildContext context) {
    final pages = [
      const SessionsScreen(),
      const ReservationsScreen(),
      const MyRidesScreen(),
      const LeaderboardScreen(),
      const RecommendationsScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: SafeArea(child: pages[_index]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.event), label: 'Termini'),
          NavigationDestination(icon: Icon(Icons.list_alt), label: 'Rezervacije'),
          NavigationDestination(icon: Icon(Icons.speed), label: 'Vožnje'),
          NavigationDestination(icon: Icon(Icons.emoji_events), label: 'Rang'),
          NavigationDestination(icon: Icon(Icons.recommend), label: 'Preporuke'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}


class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});


  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}


class _ProfileScreenState extends State<ProfileScreen> {
  String _name = '';
  String _email = '';


  @override
  void initState() {
    super.initState();
    _loadUser();
  }


  Future<void> _loadUser() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _name = p.getString('user_name') ?? '';
      _email = p.getString('user_email') ?? '';
    });
  }


  Future<void> _openEditProfile() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const EditProfileScreen()));
    await _loadUser();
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


  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(radius: 36, child: Icon(Icons.person, size: 40)),
          const SizedBox(height: 16),
          Text(_name, style: Theme.of(context).textTheme.titleLarge),
          Text(_email),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.edit),
            title: const Text('Uredi profil i lozinku'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _openEditProfile,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.notifications),
            title: const Text('Notifikacije'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationsScreen())),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Odjava'),
            ),
          ),
        ],
      ),
    );
  }
}