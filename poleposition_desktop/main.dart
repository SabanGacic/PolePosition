import 'package:flutter/material.dart';

import 'core/api_client.dart';
import 'screens/login_screen.dart';
import 'screens/shell_screen.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final client = ApiClient.instance;
  await client.loadToken();
  client.onUnauthorized = () async {
    await client.setToken(null);
    navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  };
  runApp(PolePositionAdminApp(loggedIn: client.isLoggedIn));
}

class PolePositionAdminApp extends StatelessWidget {
  final bool loggedIn;
  const PolePositionAdminApp({super.key, required this.loggedIn});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PolePosition Admin',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.red),
        useMaterial3: true,
      ),
      home: loggedIn ? const ShellScreen() : const LoginScreen(),
    );
  }
}