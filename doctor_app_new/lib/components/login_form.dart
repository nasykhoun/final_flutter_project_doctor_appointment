// lib/components/login_form.dart
import 'package:doctor_appointment_app/components/button.dart';
import 'package:doctor_appointment_app/main.dart';
import 'package:doctor_appointment_app/models/auth_model.dart';
import 'package:doctor_appointment_app/providers/dio_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/config.dart';

class LoginForm extends StatefulWidget {
  const LoginForm({Key? key}) : super(key: key);

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passController = TextEditingController();
  bool obsecurePass = true;
  bool _loading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin(AuthModel auth) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final String? token = await DioProvider()
          .getToken(_emailController.text.trim(), _passController.text);

      if (token == null || token.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Invalid email or password'),
              backgroundColor: Colors.red),
        );
        return;
      }

      final user = await DioProvider().getUser(token);

      if (user == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Failed to retrieve user data'),
              backgroundColor: Colors.red),
        );
        return;
      }

      // find appointment if any
      Map<String, dynamic> appointment = {};
      if (user.containsKey('doctor') && user['doctor'] is List) {
        for (var doctorData in user['doctor']) {
          if (doctorData is Map && doctorData['appointments'] != null) {
            appointment = Map<String, dynamic>.from(doctorData);
            break;
          }
        }
      }

      // update provider with token
      auth.loginSuccess(user, appointment, token);

      if (!mounted) return;

      final role = user['type']?.toString() ?? 'user';

      if (role == 'admin') {
        MyApp.navigatorKey.currentState!.pushReplacementNamed('admin');
      } else if (role == 'doctor') {
        MyApp.navigatorKey.currentState!.pushReplacementNamed('doctor_home');
      } else {
        MyApp.navigatorKey.currentState!.pushReplacementNamed('main');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('An error occurred: ${e.toString()}'),
            backgroundColor: Colors.red),
      );
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child:
          Column(mainAxisAlignment: MainAxisAlignment.start, children: <Widget>[
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          cursorColor: Config.primaryColor,
          decoration: const InputDecoration(
            hintText: 'Email Address',
            labelText: 'Email',
            alignLabelWithHint: true,
            prefixIcon: Icon(Icons.email_outlined),
            prefixIconColor: Config.primaryColor,
          ),
          validator: (value) => value == null || value.trim().isEmpty
              ? 'Please enter your email'
              : null,
        ),
        Config.spaceSmall,
        TextFormField(
          controller: _passController,
          keyboardType: TextInputType.visiblePassword,
          cursorColor: Config.primaryColor,
          obscureText: obsecurePass,
          decoration: InputDecoration(
            hintText: 'Password',
            labelText: 'Password',
            alignLabelWithHint: true,
            prefixIcon: const Icon(Icons.lock_outline),
            prefixIconColor: Config.primaryColor,
            suffixIcon: IconButton(
              onPressed: () => setState(() => obsecurePass = !obsecurePass),
              icon: obsecurePass
                  ? const Icon(Icons.visibility_off_outlined,
                      color: Colors.black38)
                  : const Icon(Icons.visibility_outlined,
                      color: Config.primaryColor),
            ),
          ),
          validator: (value) => value == null || value.isEmpty
              ? 'Please enter your password'
              : null,
        ),
        Config.spaceSmall,
        Consumer<AuthModel>(builder: (context, auth, child) {
          // Always pass a non-null VoidCallback. The button widget won't crash
          // and the callback itself will check _loading to prevent duplicate calls.
          return Button(
            width: double.infinity,
            title: _loading ? 'Signing in...' : 'Sign In',
            onPressed: () {
              if (!_loading) _handleLogin(auth);
            },
            disable: _loading,
          );
        })
      ]),
    );
  }
}
