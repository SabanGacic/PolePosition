import 'package:flutter/material.dart';

import 'core/api_client.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiClient.instance.loadToken();
  runApp(const PolePositionApp());
}

class PolePositionApp extends StatelessWidget {
  const PolePositionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PolePosition',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.red, useMaterial3: true),
      home: ApiClient.instance.isLoggedIn ? const HomeScreen() : const LoginScreen(),
    );
  }
}