// lib/screens/admin_dashboard.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/auth_model.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({Key? key}) : super(key: key);

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  bool loading = true;
  List<dynamic> doctors = [];

  @override
  void initState() {
    super.initState();
    _loadFromAuth();
  }

  void _loadFromAuth() {
    final auth = Provider.of<AuthModel>(context, listen: false);
    if (auth.user.containsKey('doctor') && auth.user['doctor'] is List) {
      doctors = List<dynamic>.from(auth.user['doctor']);
    } else {
      doctors = [];
    }
    setState(() {
      loading = false;
    });
  }

  Future<void> _switchToUserView() async {
    Navigator.of(context).pushReplacementNamed('main');
  }

  Future<void> _switchToDoctorView() async {
    Navigator.of(context).pushReplacementNamed('doctor_home');
  }

  /// Navigate back to the app login screen (clears nav stack).
  /// This does NOT automatically clear AuthModel state unless you also call logout.
  Future<void> _goToLoginScreen({bool clearAuth = false}) async {
    if (clearAuth) {
      await Provider.of<AuthModel>(context, listen: false).logout();
    }
    // Clear navigation stack and push login route
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  /// Logout and go to login
  Future<void> _logoutAndGoLogin() async {
    await Provider.of<AuthModel>(context, listen: false).logout();
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthModel>(context);
    final name = auth.user['name'] ?? 'Admin';

    return Scaffold(
      appBar: AppBar(
        title: Text('Admin Dashboard — $name'),
        backgroundColor: Colors.greenAccent,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              switch (value) {
                case 'switch_user':
                  await _switchToUserView();
                  break;
                case 'switch_doctor':
                  await _switchToDoctorView();
                  break;
                case 'go_login':
                  // go to login but keep auth (use clearAuth true if you want to remove auth)
                  await _goToLoginScreen(clearAuth: false);
                  break;
                case 'logout':
                  await _logoutAndGoLogin();
                  break;
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                  value: 'switch_user', child: Text('Switch to User View')),
              const PopupMenuItem(
                  value: 'switch_doctor', child: Text('Switch to Doctor View')),
              const PopupMenuDivider(),
              const PopupMenuItem(
                  value: 'go_login', child: Text('Go to Login Screen')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'logout', child: Text('Logout')),
            ],
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(children: [
                const SizedBox(height: 8),
                Expanded(
                  child: doctors.isEmpty
                      ? const Center(child: Text('No doctors yet'))
                      : ListView.builder(
                          itemCount: doctors.length,
                          itemBuilder: (context, index) {
                            final doc = doctors[index] as Map<String, dynamic>;
                            final displayName =
                                doc['doctor_name'] ?? doc['name'] ?? 'Doctor';
                            final subtitle =
                                doc['speciality'] ?? doc['status'] ?? '';

                            return Card(
                              margin: const EdgeInsets.symmetric(vertical: 8),
                              child: ListTile(
                                leading: doc['doctor_profile'] != null
                                    ? CircleAvatar(
                                        backgroundImage:
                                            NetworkImage(doc['doctor_profile']))
                                    : const CircleAvatar(
                                        child: Icon(Icons.person)),
                                title: Text(displayName),
                                subtitle: Text(subtitle),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () {
                                  Navigator.of(context).pushNamed(
                                    'doctor_detail',
                                    arguments: doc,
                                  );
                                },
                              ),
                            );
                          },
                        ),
                ),
              ]),
            ),
    );
  }
}
