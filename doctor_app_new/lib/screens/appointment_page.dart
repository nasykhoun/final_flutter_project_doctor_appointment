// lib/screens/appointment_page.dart
import 'package:doctor_appointment_app/providers/dio_provider.dart';
import 'package:doctor_appointment_app/utils/config.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:provider/provider.dart';
import '../models/auth_model.dart';

class AppointmentPage extends StatefulWidget {
  const AppointmentPage({Key? key}) : super(key: key);

  @override
  State<AppointmentPage> createState() => _AppointmentPageState();
}

enum FilterStatus { upcoming, complete, cancel }

class _AppointmentPageState extends State<AppointmentPage> {
  FilterStatus status = FilterStatus.upcoming;
  Alignment _alignment = Alignment.centerLeft;
  List<dynamic> schedules = [];

  Future<void> getAppointments() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    if (token.isEmpty) return;

    final appointment = await DioProvider().getAppointments(token);

    if (appointment == null) return;

    try {
      if (appointment is List) {
        if (mounted) {
          setState(() {
            schedules = List<dynamic>.from(appointment);
          });
        }
      } else if (appointment is String) {
        final decoded = json.decode(appointment);
        if (decoded is List) {
          if (mounted) {
            setState(() {
              schedules = List<dynamic>.from(decoded);
            });
          }
        }
      } else if (appointment is Map && appointment.containsKey('data')) {
        final payload = appointment['data'];
        if (payload is List) {
          if (mounted) {
            setState(() {
              schedules = List<dynamic>.from(payload);
            });
          }
        }
      } else {
        if (mounted) {
          setState(() {
            schedules = List<dynamic>.from([appointment]);
          });
        }
      }
    } catch (e) {
      debugPrint('getAppointments parse error: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    getAppointments();
  }

  ImageProvider _buildDoctorImageProvider(dynamic raw, String name) {
    String rawStr = '';
    if (raw is List && raw.isNotEmpty) {
      rawStr = raw.first.toString();
    } else if (raw != null) {
      rawStr = raw.toString();
    }

    if (rawStr.isEmpty) {
      return NetworkImage(
        'https://ui-avatars.com/api/?name=${Uri.encodeComponent(name)}',
      );
    }

    if (rawStr.startsWith('http')) {
      return NetworkImage(rawStr);
    }

    if (rawStr.startsWith('assets/')) {
      return AssetImage(rawStr);
    }

    final cleaned = rawStr.replaceFirst(RegExp(r'^/+'), '');
    return NetworkImage('${Config.baseUrl}/storage/$cleaned');
  }

  int? _extractAppointmentId(dynamic schedule) {
    if (schedule == null) return null;
    if (schedule is Map) {
      return schedule['id'] is int
          ? schedule['id']
          : (schedule['appointment_id'] is int
              ? schedule['appointment_id']
              : (schedule['appointments'] is Map
                  ? (schedule['appointments']['id'] is int
                      ? schedule['appointments']['id']
                      : int.tryParse(schedule['appointments']['id'].toString()))
                  : null));
    }
    return null;
  }

  Future<void> _cancelFromSchedule(dynamic schedule) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    if (token.isEmpty) return;

    final id = _extractAppointmentId(schedule);
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid appointment id')));
      return;
    }

    final provider = DioProvider();
    final ok = await provider.cancelAppointment(id, token);
    if (ok == true) {
      // refresh auth model and appointments list
      final auth = Provider.of<AuthModel>(context, listen: false);
      await auth.refreshUser(token);
      await auth.refreshAppointments(token);
      await getAppointments();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Appointment cancelled')));
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Failed to cancel')));
      }
    }
  }

  Future<void> _completeFromSchedule(dynamic schedule) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    if (token.isEmpty) return;

    final id = _extractAppointmentId(schedule);
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid appointment id')));
      return;
    }

    final provider = DioProvider();
    final ok = await provider.completeAppointment(id, token);
    if (ok) {
      final auth = Provider.of<AuthModel>(context, listen: false);
      await auth.refreshUser(token);
      await auth.refreshAppointments(token);
      await getAppointments();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Marked completed')));
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to mark completed')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    List<dynamic> filteredSchedules = schedules.where((schedule) {
      final statusStr = (schedule['status'] ?? '').toString().toLowerCase();
      FilterStatus fs = FilterStatus.upcoming;
      if (statusStr == 'complete' || statusStr == 'completed') {
        fs = FilterStatus.complete;
      } else if (statusStr == 'cancel' || statusStr == 'cancelled') {
        fs = FilterStatus.cancel;
      } else {
        fs = FilterStatus.upcoming;
      }
      return fs == status;
    }).toList();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 20, top: 20, right: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'Appointment Schedule',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Config.spaceSmall,
            Stack(
              children: [
                Container(
                  width: double.infinity,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (FilterStatus filterStatus in FilterStatus.values)
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                if (filterStatus == FilterStatus.upcoming) {
                                  status = FilterStatus.upcoming;
                                  _alignment = Alignment.centerLeft;
                                } else if (filterStatus ==
                                    FilterStatus.complete) {
                                  status = FilterStatus.complete;
                                  _alignment = Alignment.center;
                                } else if (filterStatus ==
                                    FilterStatus.cancel) {
                                  status = FilterStatus.cancel;
                                  _alignment = Alignment.centerRight;
                                }
                              });
                            },
                            child: Center(
                              child: Text(filterStatus.name),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                AnimatedAlign(
                  alignment: _alignment,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    width: 100,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Config.primaryColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Center(
                      child: Text(
                        status.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Config.spaceSmall,
            Expanded(
              child: ListView.builder(
                itemCount: filteredSchedules.length,
                itemBuilder: ((context, index) {
                  var schedule = filteredSchedules[index];
                  bool isLastElement = filteredSchedules.length + 1 == index;

                  final profile = schedule['doctor_profile'];
                  final name = schedule['doctor_name'] ?? 'Doctor';

                  // Determine schedule status for rendering buttons
                  final statusStr =
                      (schedule['status'] ?? '').toString().toLowerCase();
                  final isUpcoming = statusStr == 'upcoming' ||
                      statusStr == 'scheduled' ||
                      statusStr == '';
                  final isComplete =
                      statusStr == 'complete' || statusStr == 'completed';
                  final isCancel =
                      statusStr == 'cancel' || statusStr == 'cancelled';

                  return Card(
                    shape: RoundedRectangleBorder(
                      side: const BorderSide(
                        color: Colors.grey,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    margin: !isLastElement
                        ? const EdgeInsets.only(bottom: 20)
                        : EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundImage:
                                    _buildDoctorImageProvider(profile, name),
                                radius: 25,
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    schedule['category'] ?? '',
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 15),
                          ScheduleCard(
                            date: schedule['date'] ?? '',
                            day: schedule['day'] ?? '',
                            time: schedule['time'] ?? '',
                          ),
                          const SizedBox(height: 15),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (isUpcoming) ...[
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        _cancelFromSchedule(schedule),
                                    child: const Text(
                                      'Cancel',
                                      style:
                                          TextStyle(color: Config.primaryColor),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Config.primaryColor,
                                    ),
                                    onPressed: () =>
                                        _completeFromSchedule(schedule),
                                    child: const Text(
                                      'Complete',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ),
                                ),
                              ] else if (isComplete) ...[
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.grey.shade400,
                                    ),
                                    onPressed: null,
                                    child: const Text(
                                      'Completed',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ),
                                ),
                              ] else if (isCancel) ...[
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.grey.shade400,
                                    ),
                                    onPressed: null,
                                    child: const Text(
                                      'Cancelled',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ),
                                ),
                              ] else ...[
                                // fallback
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        _cancelFromSchedule(schedule),
                                    child: const Text(
                                      'Cancel',
                                      style:
                                          TextStyle(color: Config.primaryColor),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Config.primaryColor,
                                    ),
                                    onPressed: () =>
                                        _completeFromSchedule(schedule),
                                    child: const Text(
                                      'Complete',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ScheduleCard extends StatelessWidget {
  const ScheduleCard(
      {Key? key, required this.date, required this.day, required this.time})
      : super(key: key);
  final String date;
  final String day;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(10),
      ),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          const Icon(
            Icons.calendar_today,
            color: Config.primaryColor,
            size: 15,
          ),
          const SizedBox(width: 5),
          Text(
            '$day, $date',
            style: const TextStyle(
              color: Config.primaryColor,
            ),
          ),
          const SizedBox(width: 20),
          const Icon(
            Icons.access_alarm,
            color: Config.primaryColor,
            size: 17,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              time,
              style: const TextStyle(
                color: Config.primaryColor,
              ),
            ),
          )
        ],
      ),
    );
  }
}
