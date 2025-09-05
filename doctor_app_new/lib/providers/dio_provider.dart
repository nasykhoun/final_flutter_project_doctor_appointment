// lib/providers/dio_provider.dart
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DioProvider {
  final Dio _dio = Dio(BaseOptions(baseUrl: "http://10.0.2.2:8000/api"));

  /// Attempt login; returns token string on success, null on failure.
  Future<String?> getToken(String email, String password) async {
    try {
      final response = await _dio.post(
        '/login',
        options: Options(
          headers: {"Accept": "application/json"},
          contentType: Headers.formUrlEncodedContentType,
        ),
        data: {
          'email': email,
          'password': password,
        },
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;

        print("Login response: $data"); // 👈 debug print

        String? token;

        if (data is Map<String, dynamic>) {
          token = data['token']?.toString();
        } else if (data is String) {
          try {
            final decoded = json.decode(data);
            if (decoded is Map<String, dynamic>) {
              token = decoded['token']?.toString();
            }
          } catch (_) {
            token = data; // raw token
          }
        }

        if (token != null && token.isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('token', token);
          return token;
        }
      }

      return null;
    } on DioError catch (e) {
      print('getToken DioError: ${e.message} ${e.response?.data}');
      return null;
    } catch (e) {
      print('getToken error: $e');
      return null;
    }
  }

  /// Get logged user as Map<String, dynamic>, or null on failure
  Future<Map<String, dynamic>?> getUser(String token) async {
    try {
      final resp = await _dio.get(
        '/user',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      if (resp.statusCode == 200 && resp.data != null) {
        final data = resp.data;
        if (data is Map<String, dynamic>) return data;
        if (data is String) {
          try {
            final decoded = json.decode(data);
            if (decoded is Map<String, dynamic>) return decoded;
          } catch (_) {}
        }
      }
    } on DioError catch (e) {
      print('getUser DioError: ${e.message} ${e.response?.data}');
    } catch (e) {
      print('getUser error: $e');
    }
    return null;
  }

  /// Register user, returns true on success
  Future<bool> registerUser(
      String username, String email, String password) async {
    try {
      final response = await _dio.post('/register', data: {
        'name': username,
        'email': email,
        'password': password,
      });

      return (response.statusCode == 201 || response.statusCode == 200) &&
          response.data != null;
    } on DioError catch (e) {
      print('registerUser DioError: ${e.message} ${e.response?.data}');
      return false;
    } catch (e) {
      print('registerUser error: $e');
      return false;
    }
  }

  /// Book an appointment, returns result map
  Future<Map<String, dynamic>> bookAppointment(
    String date,
    String day,
    String time,
    int doctor,
    String token,
  ) async {
    try {
      print(
          'bookAppointment -> date:$date day:$day time:$time doctor:$doctor token:${token?.substring(0, token.length > 20 ? 20 : token.length)}');

      final response = await _dio.post(
        '/book',
        data: {
          'date': date,
          'day': day,
          'time': time,
          'doctor_id': doctor,
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
          contentType: Headers.formUrlEncodedContentType,
        ),
      );

      print(
          'bookAppointment RESPONSE: status=${response.statusCode} data=${response.data}');

      return {
        'status': response.statusCode ?? 0,
        'data': response.data ?? '',
      };
    } on DioError catch (e) {
      final resp = e.response;
      print(
          'bookAppointment DioError: status=${resp?.statusCode} data=${resp?.data} message=${e.message}');
      return {
        'error': true,
        'status': resp?.statusCode,
        'data': resp?.data ?? e.message,
      };
    } catch (e) {
      print('bookAppointment unknown error: $e');
      return {'error': true, 'data': e.toString()};
    }
  }

  /// Get appointments
  Future<dynamic> getAppointments(String token) async {
    try {
      final response = await _dio.get(
        '/appointments',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      if (response.statusCode == 200 && response.data != null) {
        return response.data;
      }
    } on DioError catch (e) {
      print('getAppointments DioError: ${e.message} ${e.response?.data}');
    } catch (e) {
      print('getAppointments error: $e');
    }
    return null;
  }

  /// Attempt to cancel appointment. This tries several common routes and verbs.
  /// Returns true if any attempt returns 200/201/204.
  Future<bool> cancelAppointment(int appointmentId, String token) async {
    try {
      // 1) Try a simple POST /cancel with appointment_id
      try {
        final r = await _dio.post(
          '/cancel',
          data: {'appointment_id': appointmentId},
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (r.statusCode != null &&
            (r.statusCode! >= 200 && r.statusCode! < 300)) {
          print('cancelAppointment: succeeded via /cancel');
          return true;
        }
      } catch (e) {
        print('cancelAppointment: /cancel failed, trying other routes -> $e');
      }

      // 2) Try POST /appointments/cancel
      try {
        final r = await _dio.post(
          '/appointments/cancel',
          data: {'appointment_id': appointmentId},
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (r.statusCode != null &&
            (r.statusCode! >= 200 && r.statusCode! < 300)) {
          print('cancelAppointment: succeeded via /appointments/cancel');
          return true;
        }
      } catch (e) {
        print('cancelAppointment: /appointments/cancel failed -> $e');
      }

      // 3) Try POST /appointments/{id}/cancel
      try {
        final r = await _dio.post(
          '/appointments/$appointmentId/cancel',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (r.statusCode != null &&
            (r.statusCode! >= 200 && r.statusCode! < 300)) {
          print('cancelAppointment: succeeded via /appointments/{id}/cancel');
          return true;
        }
      } catch (e) {
        print('cancelAppointment: /appointments/{id}/cancel failed -> $e');
      }

      // 4) Try DELETE /appointments/{id}
      try {
        final r = await _dio.delete(
          '/appointments/$appointmentId',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (r.statusCode != null &&
            (r.statusCode! >= 200 && r.statusCode! < 300)) {
          print('cancelAppointment: succeeded via DELETE /appointments/{id}');
          return true;
        }
      } catch (e) {
        print('cancelAppointment: DELETE /appointments/{id} failed -> $e');
      }

      // 5) Try PATCH /appointments/{id} with status=cancel
      try {
        final r = await _dio.patch(
          '/appointments/$appointmentId',
          data: {'status': 'cancel'},
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (r.statusCode != null &&
            (r.statusCode! >= 200 && r.statusCode! < 300)) {
          print('cancelAppointment: succeeded via PATCH /appointments/{id}');
          return true;
        }
      } catch (e) {
        print('cancelAppointment: PATCH /appointments/{id} failed -> $e');
      }

      // Nothing worked
      return false;
    } on DioError catch (e) {
      print('cancelAppointment DioError: ${e.message} ${e.response?.data}');
      return false;
    } catch (e) {
      print('cancelAppointment error: $e');
      return false;
    }
  }

  /// Try to mark an appointment as completed. Tries a few common routes/verbs.
  Future<bool> markAppointmentCompleted(int appointmentId, String token) async {
    try {
      // 1) POST /appointments/{id}/complete
      try {
        final r = await _dio.post(
          '/appointments/$appointmentId/complete',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (r.statusCode != null &&
            (r.statusCode! >= 200 && r.statusCode! < 300)) {
          print(
              'markAppointmentCompleted: succeeded via /appointments/{id}/complete');
          return true;
        }
      } catch (e) {
        print(
            'markAppointmentCompleted: /appointments/{id}/complete failed -> $e');
      }

      // 2) POST /complete or /appointments/complete with appointment_id payload
      try {
        final r = await _dio.post(
          '/complete',
          data: {'appointment_id': appointmentId},
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (r.statusCode != null &&
            (r.statusCode! >= 200 && r.statusCode! < 300)) {
          print('markAppointmentCompleted: succeeded via /complete');
          return true;
        }
      } catch (e) {
        print('markAppointmentCompleted: /complete failed -> $e');
      }

      try {
        final r = await _dio.post(
          '/appointments/complete',
          data: {'appointment_id': appointmentId},
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (r.statusCode != null &&
            (r.statusCode! >= 200 && r.statusCode! < 300)) {
          print(
              'markAppointmentCompleted: succeeded via /appointments/complete');
          return true;
        }
      } catch (e) {
        print('markAppointmentCompleted: /appointments/complete failed -> $e');
      }

      // 3) PATCH /appointments/{id} set status=complete
      try {
        final r = await _dio.patch(
          '/appointments/$appointmentId',
          data: {'status': 'complete'},
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        if (r.statusCode != null &&
            (r.statusCode! >= 200 && r.statusCode! < 300)) {
          print(
              'markAppointmentCompleted: succeeded via PATCH /appointments/{id}');
          return true;
        }
      } catch (e) {
        print('markAppointmentCompleted: PATCH failed -> $e');
      }

      // Nothing succeeded
      return false;
    } on DioError catch (e) {
      print(
          'markAppointmentCompleted DioError: ${e.message} ${e.response?.data}');
      return false;
    } catch (e) {
      print('markAppointmentCompleted error: $e');
      return false;
    }
  }

  /// Alias used by other parts of the app: completeAppointment -> markAppointmentCompleted
  Future<bool> completeAppointment(int appointmentId, String token) async {
    return await markAppointmentCompleted(appointmentId, token);
  }

  /// Store review
  Future<bool> storeReviews(String reviews, double ratings, int? id,
      int? doctor, String token) async {
    try {
      final response = await _dio.post(
        '/reviews',
        data: {
          'ratings': ratings,
          'reviews': reviews,
          'appointment_id': id,
          'doctor_id': doctor
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      return response.statusCode == 200 && response.data != null;
    } on DioError catch (e) {
      print('storeReviews DioError: ${e.message} ${e.response?.data}');
      return false;
    } catch (e) {
      print('storeReviews error: $e');
      return false;
    }
  }

  /// Store favorite doctors
  Future<bool> storeFavDoc(String token, List<dynamic> favList) async {
    try {
      final response = await _dio.post(
        '/fav',
        data: {'favList': favList},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      return response.statusCode == 200 && response.data != null;
    } on DioError catch (e) {
      print('storeFavDoc DioError: ${e.message} ${e.response?.data}');
      return false;
    } catch (e) {
      print('storeFavDoc error: $e');
      return false;
    }
  }

  /// Logout
  Future<bool> logout(String token) async {
    try {
      final response = await _dio.post(
        '/logout',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      return response.statusCode == 200;
    } on DioError catch (e) {
      print('logout DioError: ${e.message} ${e.response?.data}');
      return false;
    } catch (e) {
      print('logout error: $e');
      return false;
    }
  }

  Future adminListDoctors(String token) async {}
}
