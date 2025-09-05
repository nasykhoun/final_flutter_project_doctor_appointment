// lib/screens/splash_screen.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

import '../models/auth_model.dart';
import '../providers/dio_provider.dart';
import '../utils/config.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String _message = 'Checking session...';

  @override
  void initState() {
    super.initState();
    _checkSavedSession();
  }

  Future<void> _checkSavedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      debugPrint(
          'Splash: token read -> ${token.isNotEmpty ? "(present)" : "(empty)"}');

      if (token.isNotEmpty) {
        setState(() => _message = 'Restoring your session...');
        final auth = Provider.of<AuthModel>(context, listen: false);

        // Attempt network refresh; this method will also fall back to cached user if network fails.
        await auth.refreshUser(token);

        // If refreshUser filled the user, go to main app
        if (auth.getUser.isNotEmpty) {
          debugPrint(
              'Splash: restored user from network/cached -> ${auth.getUser['name'] ?? '(no name)'}');
          if (!mounted) return;
          Navigator.of(context).pushReplacementNamed('main');
          return;
        } else {
          debugPrint(
              'Splash: token present but refreshUser did not populate user');
        }
      } else {
        debugPrint('Splash: no token found');
      }
    } catch (e, st) {
      debugPrint('Splash: error while checking session: $e\n$st');
    }

    // No valid token / restore failed -> go to login route (assumes your login route is '/')
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/');
  }

  @override
  Widget build(BuildContext context) {
    Config().init(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(_message),
          ],
        ),
      ),
    );
  }
}
