// lib/models/auth_model.dart
import 'dart:convert';

import 'package:doctor_appointment_app/providers/dio_provider.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthModel extends ChangeNotifier {
  bool _isLogin = false;
  Map<String, dynamic> user = {};
  Map<String, dynamic> appointment = {};
  List<Map<String, dynamic>> favDoc = [];
  List<dynamic> _fav = [];
  String? token;

  bool get isLogin => _isLogin;
  List<dynamic> get getFav => _fav;
  Map<String, dynamic> get getUser => user;
  Map<String, dynamic> get getAppointment => appointment;

  List<Map<String, dynamic>> get getFavDoc {
    _buildFavDoc();
    return List<Map<String, dynamic>>.from(favDoc);
  }

  Future<void> setToken(String value) async {
    token = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', value);
    notifyListeners();
  }

  Future<void> _persistUserJson(Map<String, dynamic> userData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cached_user', json.encode(userData));
    } catch (e) {
      debugPrint('AuthModel: failed to persist user json: $e');
    }
  }

  /// Try to extract appointment from a user payload (robust).
  Map<String, dynamic> _extractAppointmentFromUser(Map<String, dynamic> u) {
    try {
      if (u.containsKey('doctor') && u['doctor'] is List) {
        final List doctors = u['doctor'];
        final now = DateTime.now();
        final todayStr = '${now.month}/${now.day}/${now.year}';

        for (var d in doctors) {
          if (d is! Map<String, dynamic>) continue;
          final appts = d['appointments'];
          if (appts == null) continue;

          if (appts is Map) {
            final copied = Map<String, dynamic>.from(d);
            copied['appointments'] = Map<String, dynamic>.from(appts);
            return copied;
          }

          if (appts is List && appts.isNotEmpty) {
            var found = appts.firstWhere(
              (a) =>
                  a != null &&
                  a is Map &&
                  (a['status']?.toString().toLowerCase() == 'upcoming' ||
                      a['status']?.toString().toLowerCase() == 'scheduled') &&
                  (a['date']?.toString() == todayStr),
              orElse: () => null,
            );

            if (found == null) {
              found = appts.firstWhere(
                (a) =>
                    a != null &&
                    a is Map &&
                    (a['status']?.toString().toLowerCase() == 'upcoming' ||
                        a['status']?.toString().toLowerCase() == 'scheduled'),
                orElse: () => null,
              );
            }

            found ??= appts.firstWhere((a) => a != null && a is Map,
                orElse: () => null);

            if (found != null && found is Map<String, dynamic>) {
              final copied = Map<String, dynamic>.from(d);
              copied['appointments'] = Map<String, dynamic>.from(found);
              return copied;
            }
          }
        }
      }

      if (u.containsKey('appointments')) {
        final ap = u['appointments'];
        if (ap is Map) {
          return {
            'doctor_name': u['name'] ?? 'Doctor',
            'appointments': Map<String, dynamic>.from(ap)
          };
        } else if (ap is List && ap.isNotEmpty) {
          final now = DateTime.now();
          final todayStr = '${now.month}/${now.day}/${now.year}';
          dynamic found;
          found = ap.firstWhere(
            (a) =>
                a != null &&
                a is Map &&
                (a['status']?.toString().toLowerCase() == 'upcoming' ||
                    a['status']?.toString().toLowerCase() == 'scheduled') &&
                (a['date']?.toString() == todayStr),
            orElse: () => null,
          );
          if (found == null) {
            found = ap.firstWhere(
              (a) =>
                  a != null &&
                  a is Map &&
                  (a['status']?.toString().toLowerCase() == 'upcoming' ||
                      a['status']?.toString().toLowerCase() == 'scheduled'),
              orElse: () => null,
            );
          }
          found ??=
              ap.firstWhere((a) => a != null && a is Map, orElse: () => null);
          if (found != null && found is Map<String, dynamic>) {
            return {
              'doctor_name': u['name'] ?? 'Doctor',
              'appointments': Map<String, dynamic>.from(found)
            };
          }
        }
      }
    } catch (e) {
      debugPrint('AuthModel: _extractAppointmentFromUser error: $e');
    }

    return {};
  }

  Map<String, dynamic> _pickFromAppointmentsList(dynamic appts) {
    try {
      if (appts == null) return {};
      if (appts is List && appts.isNotEmpty) {
        final now = DateTime.now();
        final todayStr = '${now.month}/${now.day}/${now.year}';
        dynamic found;

        found = appts.firstWhere(
          (a) =>
              a != null &&
              a is Map &&
              (a['status']?.toString().toLowerCase() == 'upcoming' ||
                  a['status']?.toString().toLowerCase() == 'scheduled') &&
              (a['date']?.toString() == todayStr),
          orElse: () => null,
        );

        if (found == null) {
          found = appts.firstWhere(
            (a) =>
                a != null &&
                a is Map &&
                (a['status']?.toString().toLowerCase() == 'upcoming' ||
                    a['status']?.toString().toLowerCase() == 'scheduled'),
            orElse: () => null,
          );
        }

        found ??=
            appts.firstWhere((a) => a != null && a is Map, orElse: () => null);

        if (found != null && found is Map<String, dynamic>) {
          final doctorName = found['doctor_name'] ??
              found['doctor']?['doctor_name'] ??
              found['user_name'] ??
              'Doctor';
          final doctorProfile = found['doctor_profile'] ??
              found['doctor']?['doctor_profile'] ??
              found['user_profile'] ??
              null;

          return {
            'doctor_name': doctorName,
            if (doctorProfile != null) 'doctor_profile': doctorProfile,
            'appointments': Map<String, dynamic>.from(found)
          };
        }
      } else if (appts is Map) {
        final doctorName = appts['doctor_name'] ??
            appts['doctor']?['doctor_name'] ??
            appts['user_name'] ??
            'Doctor';
        final doctorProfile = appts['doctor_profile'] ??
            appts['doctor']?['doctor_profile'] ??
            appts['user_profile'] ??
            null;

        return {
          'doctor_name': doctorName,
          if (doctorProfile != null) 'doctor_profile': doctorProfile,
          'appointments': Map<String, dynamic>.from(appts)
        };
      }
    } catch (e) {
      debugPrint('AuthModel: _pickFromAppointmentsList error: $e');
    }
    return {};
  }

  void loginSuccess(
    Map<String, dynamic> userData,
    Map<String, dynamic> appointmentInfo, [
    String? tokenValue,
  ]) {
    _isLogin = true;
    user = Map<String, dynamic>.from(userData);

    if (appointmentInfo.isNotEmpty) {
      appointment = Map<String, dynamic>.from(appointmentInfo);
    } else {
      appointment = _extractAppointmentFromUser(user);
    }

    if (tokenValue != null && tokenValue.isNotEmpty) {
      token = tokenValue;
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setString('token', tokenValue));
    }

    _persistUserJson(user);

    if (userData.containsKey('details') &&
        userData['details'] != null &&
        userData['details']['fav'] != null) {
      try {
        final decoded = json.decode(userData['details']['fav']);
        if (decoded is List) {
          _fav = List<dynamic>.from(decoded);
        } else {
          _fav = [];
        }
      } catch (e) {
        _fav = [];
      }
    } else {
      _fav = [];
    }

    _buildFavDoc();

    debugPrint(
        'AuthModel: loginSuccess set user name=${user['name']} appointmentExists=${appointment.isNotEmpty}');

    notifyListeners();
  }

  void setFavList(List<dynamic> list) {
    _fav = List<dynamic>.from(list);
    if (!user.containsKey('details') || user['details'] == null) {
      user['details'] = {'fav': json.encode(_fav)};
    } else {
      user['details']['fav'] = json.encode(_fav);
    }
    _buildFavDoc();
    _persistUserJson(user);
    notifyListeners();
  }

  void _buildFavDoc() {
    favDoc = [];
    if (_fav.isEmpty) return;
    if (user.containsKey('doctor') && user['doctor'] is List) {
      for (var doc in user['doctor']) {
        try {
          if (doc is Map<String, dynamic>) {
            final docId = doc['doc_id'];
            if (docId != null && _fav.contains(docId)) {
              favDoc.add(Map<String, dynamic>.from(doc));
            }
          }
        } catch (_) {}
      }
    }
  }

  Future<void> logout() async {
    _isLogin = false;
    user = {};
    appointment = {};
    favDoc = [];
    _fav = [];
    token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('cached_user');
    notifyListeners();
  }

  Future<void> refreshAppointments([String? explicitToken]) async {
    final prefs = await SharedPreferences.getInstance();
    final userToken = explicitToken ?? token ?? prefs.getString('token') ?? '';

    if (userToken.isEmpty) {
      debugPrint('AuthModel.refreshAppointments: no token');
      return;
    }

    try {
      final apptsRaw = await DioProvider().getAppointments(userToken);
      if (apptsRaw != null) {
        final picked = _pickFromAppointmentsList(apptsRaw);
        if (picked.isNotEmpty) {
          appointment = picked;
          _persistUserJson(user);
          notifyListeners();
          debugPrint(
              'AuthModel.refreshAppointments: updated appointment from /appointments');
          return;
        }
      }
    } catch (e) {
      debugPrint('AuthModel.refreshAppointments error: $e');
    }
  }

  Future<void> refreshUser([String? explicitToken]) async {
    final prefs = await SharedPreferences.getInstance();
    final userToken = explicitToken ?? token ?? prefs.getString('token') ?? '';

    debugPrint(
        'AuthModel.refreshUser: trying to use token present=${userToken.isNotEmpty}');

    if (userToken.isEmpty) {
      final cached = prefs.getString('cached_user');
      if (cached != null && cached.isNotEmpty) {
        try {
          final decoded = json.decode(cached);
          if (decoded is Map<String, dynamic>) {
            user = Map<String, dynamic>.from(decoded);
            appointment = _extractAppointmentFromUser(user);
            _isLogin = true;
            token = prefs.getString('token') ?? '';
            if (user.containsKey('details') &&
                user['details'] != null &&
                user['details']['fav'] != null) {
              try {
                final decodedFav = json.decode(user['details']['fav']);
                if (decodedFav is List) {
                  _fav = List<dynamic>.from(decodedFav);
                } else {
                  _fav = [];
                }
              } catch (_) {
                _fav = [];
              }
            } else {
              _fav = [];
            }
            _buildFavDoc();
            notifyListeners();
            debugPrint(
                'AuthModel.refreshUser: restored from cached_user -> name=${user['name']} appointmentExists=${appointment.isNotEmpty}');
            return;
          }
        } catch (e) {
          debugPrint('AuthModel.refreshUser: cached_user decode failed: $e');
        }
      }
      return;
    }

    try {
      final freshUser = await DioProvider().getUser(userToken);
      if (freshUser != null && freshUser is Map<String, dynamic>) {
        user = Map<String, dynamic>.from(freshUser);
        appointment = _extractAppointmentFromUser(user);
        token = userToken;

        _persistUserJson(user);

        if (user.containsKey('details') &&
            user['details'] != null &&
            user['details']['fav'] != null) {
          try {
            final decoded = json.decode(user['details']['fav']);
            if (decoded is List) {
              _fav = List<dynamic>.from(decoded);
            } else {
              _fav = [];
            }
          } catch (_) {
            _fav = [];
          }
        } else {
          _fav = [];
        }
        _buildFavDoc();
        _isLogin = true;
        notifyListeners();

        debugPrint(
            'AuthModel.refreshUser: loaded fresh user -> name=${user['name']} appointmentExists=${appointment.isNotEmpty}');

        if (appointment.isEmpty) {
          debugPrint(
              'AuthModel.refreshUser: appointment empty in freshUser -> trying /appointments fallback');
          await refreshAppointments(userToken);
        }

        return;
      }

      final cached = prefs.getString('cached_user');
      if (cached != null && cached.isNotEmpty) {
        try {
          final decoded = json.decode(cached);
          if (decoded is Map<String, dynamic>) {
            user = Map<String, dynamic>.from(decoded);
            appointment = _extractAppointmentFromUser(user);
            _isLogin = true;
            token = prefs.getString('token') ?? '';
            if (user.containsKey('details') &&
                user['details'] != null &&
                user['details']['fav'] != null) {
              try {
                final decodedFav = json.decode(user['details']['fav']);
                if (decodedFav is List) {
                  _fav = List<dynamic>.from(decodedFav);
                } else {
                  _fav = [];
                }
              } catch (_) {
                _fav = [];
              }
            } else {
              _fav = [];
            }
            _buildFavDoc();
            notifyListeners();
            debugPrint(
                'AuthModel.refreshUser: used cached_user fallback -> name=${user['name']} appointmentExists=${appointment.isNotEmpty}');
            return;
          }
        } catch (e) {
          debugPrint('AuthModel.refreshUser: cached_user decode failed: $e');
        }
      }

      debugPrint(
          'AuthModel.refreshUser: freshUser null or invalid and no cached fallback used');
    } catch (e) {
      debugPrint('AuthModel.refreshUser error: $e');
      final cached = prefs.getString('cached_user');
      if (cached != null && cached.isNotEmpty) {
        try {
          final decoded = json.decode(cached);
          if (decoded is Map<String, dynamic>) {
            user = Map<String, dynamic>.from(decoded);
            appointment = _extractAppointmentFromUser(user);
            _isLogin = true;
            token = prefs.getString('token') ?? '';
            if (user.containsKey('details') &&
                user['details'] != null &&
                user['details']['fav'] != null) {
              try {
                final decodedFav = json.decode(user['details']['fav']);
                if (decodedFav is List) {
                  _fav = List<dynamic>.from(decodedFav);
                } else {
                  _fav = [];
                }
              } catch (_) {
                _fav = [];
              }
            } else {
              _fav = [];
            }
            _buildFavDoc();
            notifyListeners();
            debugPrint(
                'AuthModel.refreshUser: used cached_user fallback after exception -> name=${user['name']} appointmentExists=${appointment.isNotEmpty}');
            return;
          }
        } catch (e2) {
          debugPrint(
              'AuthModel.refreshUser: cached fallback decode failed after exception: $e2');
        }
      }
    }
  }

  Future<void> fetchAppointments() async {
    await refreshUser();
  }

  /// Local-only increment of a doctor's patient count to reflect completed appointment.
  /// Ensures the "patients" key exists and always increments.
  void incrementDoctorPatientCount(int docId) {
    if (user.isEmpty) return;
    if (!user.containsKey('doctor') || user['doctor'] == null) return;
    try {
      final List current = List.from(user['doctor']);
      bool updated = false;
      for (var i = 0; i < current.length; i++) {
        final doc = Map<String, dynamic>.from(current[i]);
        final id = doc['doc_id'];
        if (id != null && id == docId) {
          int curPatients = 0;
          if (doc.containsKey('patients')) {
            final cur = doc['patients'];
            curPatients =
                (cur is int) ? cur : (int.tryParse(cur?.toString() ?? '') ?? 0);
          }
          doc['patients'] = curPatients + 1;
          current[i] = doc;
          updated = true;
          break;
        }
      }
      if (updated) {
        user['doctor'] = current;
        _buildFavDoc();
        _persistUserJson(user);
        notifyListeners();
        debugPrint(
            "incrementDoctorPatientCount: updated patients for doctor $docId");
      }
    } catch (e) {
      debugPrint('incrementDoctorPatientCount error: $e');
    }
  }
}
