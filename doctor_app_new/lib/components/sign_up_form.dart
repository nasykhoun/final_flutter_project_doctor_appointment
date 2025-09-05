import 'package:doctor_appointment_app/components/button.dart';
import 'package:doctor_appointment_app/main.dart';
import 'package:doctor_appointment_app/models/auth_model.dart';
import 'package:doctor_appointment_app/providers/dio_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/config.dart';

class SignUpForm extends StatefulWidget {
  const SignUpForm({Key? key}) : super(key: key);

  @override
  State<SignUpForm> createState() => _SignUpFormState();
}

class _SignUpFormState extends State<SignUpForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passController = TextEditingController();

  bool obsecurePass = true;
  bool _loading = false;

  Future<void> _handleSignUp(AuthModel auth) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      final userRegistration = await DioProvider().registerUser(
        _nameController.text,
        _emailController.text,
        _passController.text,
      );

      if (userRegistration) {
        // auto-login after successful signup
        final token = await DioProvider().getToken(
          _emailController.text,
          _passController.text,
        );

        if (token != null) {
          final SharedPreferences prefs = await SharedPreferences.getInstance();
          final tokenValue = prefs.getString('token') ?? '';

          if (tokenValue.isNotEmpty) {
            final user = await DioProvider().getUser(tokenValue);

            if (user != null) {
              auth.loginSuccess(user, {});
              MyApp.navigatorKey.currentState!.pushReplacementNamed('main');
              return;
            }
          }
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Login failed after registration'),
            backgroundColor: Colors.red,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Registration failed'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: <Widget>[
          TextFormField(
            controller: _nameController,
            keyboardType: TextInputType.text,
            cursorColor: Config.primaryColor,
            decoration: const InputDecoration(
              hintText: 'Username',
              labelText: 'Username',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.person_outlined),
              prefixIconColor: Config.primaryColor,
            ),
            validator: (value) =>
                value!.isEmpty ? 'Please enter a username' : null,
          ),
          Config.spaceSmall,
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
            validator: (value) =>
                value!.isEmpty ? 'Please enter your email' : null,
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
                onPressed: () {
                  setState(() {
                    obsecurePass = !obsecurePass;
                  });
                },
                icon: obsecurePass
                    ? const Icon(Icons.visibility_off_outlined,
                        color: Colors.black38)
                    : const Icon(Icons.visibility_outlined,
                        color: Config.primaryColor),
              ),
            ),
            validator: (value) =>
                value!.isEmpty ? 'Please enter your password' : null,
          ),
          Config.spaceSmall,
          Consumer<AuthModel>(
            builder: (context, auth, child) {
              return Button(
                width: double.infinity,
                title: _loading ? 'Signing up...' : 'Sign Up',
                onPressed: () => _handleSignUp(auth),
                disable: _loading,
              );
            },
          ),
        ],
      ),
    );
  }
}
