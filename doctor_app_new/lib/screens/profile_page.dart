// lib/screens/profile_page.dart
import "dart:math";

import "package:doctor_appointment_app/main.dart";
import "package:doctor_appointment_app/utils/config.dart";
import "package:flutter/material.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:provider/provider.dart";

import "../providers/dio_provider.dart";
import "../models/auth_model.dart";
import "appointment_page.dart"; // appointment schedule screen

class ProfilePage extends StatefulWidget {
  ProfilePage({Key? key}) : super(key: key);

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _displayName = '';
  int _age = 0;
  String _sex = '';
  bool _loading = true;

  final _rand = Random();

  @override
  void initState() {
    super.initState();
    _initProfile();
  }

  Future<void> _initProfile() async {
    final prefs = await SharedPreferences.getInstance();

    // load persisted age/sex (or generate once and persist)
    final storedAge = prefs.getInt('profile_age');
    final storedSex = prefs.getString('profile_sex');

    if (storedAge != null && storedSex != null) {
      _age = storedAge;
      _sex = storedSex;
    } else {
      _age = 18 + _rand.nextInt(48); // 18..65
      _sex = (_rand.nextBool()) ? 'Male' : 'Female';
      await prefs.setInt('profile_age', _age);
      await prefs.setString('profile_sex', _sex);
    }

    // get current user name from AuthModel if available
    final auth = Provider.of<AuthModel>(context, listen: false);
    final user = auth.getUser;
    setState(() {
      _displayName = (user['name'] ?? '').toString();
      _loading = false;
    });
  }

  Future<void> _handleLogout() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';

    if (token.isNotEmpty) {
      // attempt server logout (best-effort)
      try {
        await DioProvider().logout(token);
      } catch (_) {
        // ignore - we'll clear local state anyway
      }
    }

    // clear local session token
    await prefs.remove('token');

    // clear provider state
    final auth = Provider.of<AuthModel>(context, listen: false);
    await auth.logout();

    // Navigate to login (replace stack). This relies on your MaterialApp having
    // the login route as '/' (same pattern used elsewhere in your app).
    if (MyApp.navigatorKey.currentState != null) {
      MyApp.navigatorKey.currentState!.pushReplacementNamed('/');
    } else {
      // fallback: use context navigator
      Navigator.of(context).pushReplacementNamed('/');
    }
  }

  void _openHistory() {
    // AppointmentPage does not include a Scaffold, so wrap it to ensure a Material
    // ancestor is present. This prevents the "No Material widget found" error.
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: const Text('Appointment Schedule'),
            backgroundColor: Config.primaryColor,
          ),
          body: const AppointmentPage(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Config().init(context);

    // reactive name: listen to AuthModel changes so name updates on login/register
    final auth = Provider.of<AuthModel>(context);
    final user = auth.getUser;
    final displayName =
        (user['name'] != null && user['name'].toString().isNotEmpty)
            ? user['name'].toString()
            : (_displayName.isNotEmpty ? _displayName : 'Guest');

    final ageDisplay = _age == 0 ? '' : '$_age Years Old';
    final sexDisplay = _sex.isEmpty ? '' : _sex;

    return Column(
      children: [
        Expanded(
          flex: 4,
          child: Container(
            width: double.infinity,
            color: Config.primaryColor,
            child: Column(
              children: <Widget>[
                const SizedBox(height: 110),
                const CircleAvatar(
                  radius: 65.0,
                  backgroundImage: AssetImage('assets/profile1.jpg'),
                  backgroundColor: Colors.white,
                ),
                const SizedBox(height: 10),
                Text(
                  displayName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '$ageDisplay ${ageDisplay.isNotEmpty && sexDisplay.isNotEmpty ? '|' : ''} $sexDisplay'
                      .trim(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 5,
          child: Container(
            color: Colors.grey[200],
            child: Center(
              child: Card(
                margin: const EdgeInsets.fromLTRB(0, 45, 0, 0),
                child: Container(
                  width: 300,
                  height: 260,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        const Text(
                          'Profile',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Divider(
                          color: Colors.grey[300],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.person,
                              color: Colors.blueAccent[400],
                              size: 35,
                            ),
                            const SizedBox(width: 20),
                            TextButton(
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (c) => AlertDialog(
                                    title: const Text('Profile'),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('Name: $displayName'),
                                        const SizedBox(height: 6),
                                        Text('Age: ${_age == 0 ? '-' : _age}'),
                                        const SizedBox(height: 6),
                                        Text(
                                            'Sex: ${_sex.isEmpty ? '-' : _sex}'),
                                      ],
                                    ),
                                    actions: [
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.of(c).pop(),
                                          child: const Text('Close'))
                                    ],
                                  ),
                                );
                              },
                              child: Text(
                                "Profile",
                                style: TextStyle(
                                  color: Config.primaryColor,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Config.spaceSmall,
                        Row(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.history,
                              color: Colors.yellowAccent[400],
                              size: 35,
                            ),
                            const SizedBox(width: 20),
                            TextButton(
                              onPressed: _openHistory,
                              child: Text(
                                "History",
                                style: TextStyle(
                                  color: Config.primaryColor,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Config.spaceSmall,
                        Row(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.logout_outlined,
                              color: Colors.lightGreen[400],
                              size: 35,
                            ),
                            const SizedBox(width: 20),
                            TextButton(
                              onPressed: _handleLogout,
                              child: Text(
                                "Logout",
                                style: TextStyle(
                                  color: Config.primaryColor,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
