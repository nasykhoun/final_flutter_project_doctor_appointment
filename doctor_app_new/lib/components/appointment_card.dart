// lib/components/appointment_card.dart
import 'package:doctor_appointment_app/main.dart';
import 'package:doctor_appointment_app/providers/dio_provider.dart';
import 'package:doctor_appointment_app/models/auth_model.dart';
import 'package:doctor_appointment_app/utils/config.dart';
import 'package:flutter/material.dart';
import 'package:rating_dialog/rating_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

/// Local mapping - DO NOT create a new file; keep this small map here.
/// Match doc_ids to your asset filenames.
const Map<int, String> _localDoctorImages = {
  1: 'assets/doc1.jpg',
  5: 'assets/doc2.jpg',
  7: 'assets/doc3.jpg',
};

class AppointmentCard extends StatefulWidget {
  AppointmentCard({Key? key, required this.doctor, required this.color})
      : super(key: key);

  final Map<String, dynamic> doctor;
  final Color color;

  @override
  State<AppointmentCard> createState() => _AppointmentCardState();
}

class _AppointmentCardState extends State<AppointmentCard> {
  ImageProvider _imageProviderFromRaw(dynamic raw) {
    try {
      final doc = widget.doctor;
      final rawId = doc['doc_id'] ?? doc['id'];
      final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      if (id != null && _localDoctorImages.containsKey(id)) {
        return AssetImage(_localDoctorImages[id]!);
      }
    } catch (_) {}

    final rawStr = raw?.toString() ?? '';
    if (rawStr.isEmpty) {
      final name = widget.doctor['doctor_name'] ?? 'Doctor';
      return NetworkImage(
          'https://ui-avatars.com/api/?name=${Uri.encodeComponent(name)}');
    }

    if (RegExp(r'^https?:\/\/').hasMatch(rawStr)) {
      return NetworkImage(rawStr);
    }

    if (rawStr.startsWith('assets/')) {
      return AssetImage(rawStr);
    }

    final cleaned = rawStr.replaceFirst(RegExp(r'^/+'), '');
    return NetworkImage('${Config.baseUrl}/storage/$cleaned');
  }

  Future<void> _markCompleteAndRate(double rating, String comment) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';

    if (token.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No token found')));
      return;
    }

    final appointment = widget.doctor['appointments'];
    final appointmentId = appointment != null
        ? (appointment['id'] ?? appointment['appointment_id'])
        : null;
    final doctorId = widget.doctor['doc_id'] ?? widget.doctor['id'];

    if (appointmentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid appointment id')));
      return;
    }

    final provider = DioProvider();

    // 1) mark complete (calls backend)
    final id = (appointmentId is int)
        ? appointmentId
        : int.tryParse(appointmentId.toString()) ?? 0;

    bool completed = false;
    try {
      // Try to call completeAppointment if exists in your DioProvider.
      completed = await provider.completeAppointment(id, token);
    } catch (e) {
      completed = false;
    }

    if (!completed) {
      // fallback: try markAppointmentCompleted if your provider defines it
      try {
        completed = await provider.markAppointmentCompleted(id, token);
      } catch (_) {}
    }

    if (!completed) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Failed to mark appointment completed')));
      return;
    }

    // 2) post review (if any)
    bool reviewOk = true;
    try {
      reviewOk = await provider.storeReviews(
        comment,
        rating,
        (appointment['id'] is int)
            ? appointment['id']
            : int.tryParse(appointment['id'].toString()) ?? 0,
        (doctorId is int) ? doctorId : int.tryParse(doctorId.toString()) ?? 0,
        token,
      );
    } catch (_) {
      reviewOk = false;
    }

    // 3) refresh AuthModel & appointments; and increment local patient count
    final auth = Provider.of<AuthModel>(context, listen: false);
    await auth.refreshUser(token);
    await auth.refreshAppointments(token);

    try {
      final did =
          (doctorId is int) ? doctorId : int.tryParse(doctorId.toString()) ?? 0;
      auth.incrementDoctorPatientCount(did);
    } catch (_) {}

    if (reviewOk) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Marked complete and review submitted')));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Marked complete (review failed)')));
    }

    // Navigate back to main (replace)
    MyApp.navigatorKey.currentState?.pushReplacementNamed('main');
  }

  void _onCompletedPressed() {
    showDialog(
      context: context,
      builder: (context) {
        return RatingDialog(
          initialRating: 1.0,
          title: const Text(
            'Rate the Doctor',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
          ),
          message: const Text(
            'Please help us to rate our Doctor',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15),
          ),
          image: const FlutterLogo(size: 100),
          submitButtonText: 'Submit',
          commentHint: 'Your Reviews',
          onSubmitted: (response) async {
            await _markCompleteAndRate(response.rating, response.comment ?? '');
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final imageProvider =
        _imageProviderFromRaw(widget.doctor['doctor_profile']);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: <Widget>[
              Row(
                children: [
                  CircleAvatar(
                    backgroundImage: imageProvider,
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Dr ${widget.doctor['doctor_name']}',
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.doctor['category'] ?? '',
                        style: const TextStyle(color: Colors.black),
                      )
                    ],
                  ),
                ],
              ),
              Config.spaceSmall,
              ScheduleCard(appointment: widget.doctor['appointments']),
              Config.spaceSmall,
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Colors.white),
                      ),
                      onPressed: () async {
                        final prefs = await SharedPreferences.getInstance();
                        final token = prefs.getString('token') ?? '';
                        final appt = widget.doctor['appointments'];
                        final apptId = appt != null
                            ? (appt['id'] ?? appt['appointment_id'])
                            : null;
                        if (token.isEmpty || apptId == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Cannot cancel')));
                          return;
                        }
                        final provider = DioProvider();
                        final id = (apptId is int)
                            ? apptId
                            : int.tryParse(apptId.toString()) ?? 0;
                        final ok = await provider.cancelAppointment(id, token);
                        if (ok == true) {
                          final auth =
                              Provider.of<AuthModel>(context, listen: false);
                          await auth.refreshUser(token);
                          await auth.refreshAppointments(token);
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Cancelled')));
                          MyApp.navigatorKey.currentState
                              ?.pushReplacementNamed('main');
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Failed to cancel')));
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                      ),
                      onPressed: _onCompletedPressed,
                      child: const Text(
                        'Completed',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }
}

class ScheduleCard extends StatelessWidget {
  const ScheduleCard({Key? key, required this.appointment}) : super(key: key);
  final Map<String, dynamic>? appointment;

  @override
  Widget build(BuildContext context) {
    final appt = appointment ?? {};
    final day = appt['day'] ?? '';
    final date = appt['date'] ?? '';
    final time = appt['time'] ?? '';
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey,
        borderRadius: BorderRadius.circular(10),
      ),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: <Widget>[
          const Icon(Icons.calendar_today, color: Colors.white, size: 15),
          const SizedBox(width: 5),
          Text(
            '$day, $date',
            style: const TextStyle(color: Colors.white),
          ),
          const SizedBox(width: 20),
          const Icon(Icons.access_alarm, color: Colors.white, size: 17),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              time,
              style: const TextStyle(color: Colors.white),
            ),
          )
        ],
      ),
    );
  }
}
