// lib/screens/booking_page.dart
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

import '../providers/dio_provider.dart';
import '../utils/config.dart';
import '../models/auth_model.dart';
import 'success_booked.dart'; // <<-- new import for the success page

/// Helper to parse "M/d/yyyy" (e.g. "9/1/2025") into a DateTime.
/// If string is not that format, returns DateTime.now().
DateTime parseMdy(String s) {
  try {
    final parts = s.split('/');
    if (parts.length >= 3) {
      final m = int.parse(parts[0]);
      final d = int.parse(parts[1]);
      final y = int.parse(parts[2]);
      return DateTime(y, m, d);
    }
  } catch (_) {}
  return DateTime.now();
}

/// Clamp a date to [start,end].
DateTime clampDate(DateTime d, DateTime start, DateTime end) {
  if (d.isBefore(start)) return start;
  if (d.isAfter(end)) return end;
  return d;
}

class BookingPage extends StatefulWidget {
  BookingPage({Key? key, this.arguments}) : super(key: key);

  // expects arguments: {"doctor_id": int, "initial_date": "9/1/2025"} (initial_date optional)
  final Map<String, dynamic>? arguments;

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  late DateTime _firstDay;
  late DateTime _lastDay;

  final List<String> _timeSlots = [
    '09:00',
    '10:00',
    '11:00',
    '13:00',
    '14:00',
    '15:00'
  ];
  String? _selectedTime;
  bool _loading = false;

  int _doctorId = 0;

  bool _didInitDependencies = false;

  @override
  void initState() {
    super.initState();
    // Default range: today .. one year ahead
    final now = DateTime.now();
    _firstDay = DateTime(now.year, now.month, now.day);
    _lastDay = DateTime(now.year + 1, now.month, now.day);
    // don't access ModalRoute.of(context) or Provider.of(context) here
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInitDependencies) return; // run once

    // Read args either from widget.arguments (preferred) or ModalRoute fallback
    final args = widget.arguments ??
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;

    final now = DateTime.now();
    if (args != null) {
      if (args.containsKey('doctor_id')) {
        _doctorId = (args['doctor_id'] is int)
            ? args['doctor_id']
            : int.tryParse(args['doctor_id'].toString()) ?? 0;
      }

      // optional initial_date (string like "9/1/2025")
      if (args.containsKey('initial_date') && args['initial_date'] != null) {
        final initial = parseMdy(args['initial_date'].toString());
        // ensure focusedDay is within allowed range
        _focusedDay = clampDate(initial, _firstDay, _lastDay);
        _selectedDay = _focusedDay;
      } else {
        _focusedDay = now;
        _selectedDay = null;
      }
    } else {
      _focusedDay = now;
      _selectedDay = null;
    }

    // final safety clamp
    _focusedDay = clampDate(_focusedDay, _firstDay, _lastDay);

    _didInitDependencies = true;
  }

  /// Main booking function:
  /// - calls DioProvider.bookAppointment
  /// - on success: refreshes AuthModel so homepage refreshes, then navigates to success page
  Future<void> _book() async {
    if (_selectedDay == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Please select a date')));
      return;
    }
    if (_selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a time slot')));
      return;
    }
    if (!mounted) return;
    setState(() {
      _loading = true;
    });

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    debugPrint(
        'BOOKING DEBUG: token=${token.isNotEmpty ? token.substring(0, token.length > 20 ? 20 : token.length) + "..." : "(empty)"}');

    try {
      // format date as "M/d/yyyy" matching backend
      final dateStr =
          '${_selectedDay!.month}/${_selectedDay!.day}/${_selectedDay!.year}';
      final dayName = _weekdayToName(_selectedDay!);

      debugPrint(
          'BOOKING DEBUG: request -> date:$dateStr day:$dayName time:$_selectedTime doctor:$_doctorId');

      final res = await DioProvider()
          .bookAppointment(dateStr, dayName, _selectedTime!, _doctorId, token);

      debugPrint('BOOKING DEBUG: raw response -> ${res.runtimeType} : $res');

      bool bookingSuccess = false;

      // detect success across possible shapes returned by provider
      if (res == null) {
        bookingSuccess = false;
      } else if (res is int) {
        bookingSuccess = (res == 200 || res == 201);
      } else if (res is String) {
        bookingSuccess = false;
      } else if (res is Map<String, dynamic>) {
        final hasError = res['error'] == true;
        final status = res['status'] ?? res['statusCode'] ?? null;
        if (!hasError && (status == 200 || status == 201)) {
          bookingSuccess = true;
        } else {
          bookingSuccess = false;
        }
      }

      if (!bookingSuccess) {
        // show debugging data
        String text;
        if (res is Map && (res['data'] != null || res['status'] != null)) {
          text = 'Booking failed: status:${res['status']} data:${res['data']}';
        } else {
          text = 'Booking failed: ${res.toString()}';
        }
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(text)));
        }
      } else {
        // Booking succeeded — refresh AuthModel then navigate to success page
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Appointment booked — refreshing data...')));
        }

        if (token.isNotEmpty) {
          final auth = Provider.of<AuthModel>(context, listen: false);

          // refreshUser (will also attempt /appointments fallback)
          await auth.refreshUser(token);

          // additional direct refresh of /appointments (extra safety)
          await auth.refreshAppointments(token);
        }

        // navigate to success screen so user sees confirmation animation
        if (mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AppointmentBooked()),
          );
        }
      }
    } catch (e, st) {
      debugPrint('BOOKING DEBUG: exception $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error booking: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  String _weekdayToName(DateTime d) {
    switch (d.weekday) {
      case DateTime.monday:
        return 'Monday';
      case DateTime.tuesday:
        return 'Tuesday';
      case DateTime.wednesday:
        return 'Wednesday';
      case DateTime.thursday:
        return 'Thursday';
      case DateTime.friday:
        return 'Friday';
      case DateTime.saturday:
        return 'Saturday';
      case DateTime.sunday:
        return 'Sunday';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    Config().init(context);
    return Scaffold(
      appBar: AppBar(
          title: const Text('Book Appointment'),
          backgroundColor: Config.primaryColor),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            children: [
              TableCalendar(
                firstDay: _firstDay,
                lastDay: _lastDay,
                focusedDay: _focusedDay,
                selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                onDaySelected: (selectedDay, focusedDay) {
                  final fd = clampDate(focusedDay, _firstDay, _lastDay);
                  if (!mounted) return;
                  setState(() {
                    _selectedDay = selectedDay;
                    _focusedDay = fd;
                  });
                },
                calendarFormat: CalendarFormat.month,
                startingDayOfWeek: StartingDayOfWeek.monday,
                availableGestures: AvailableGestures.all,
              ),
              const SizedBox(height: 12),
              Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Available times',
                      style: TextStyle(fontWeight: FontWeight.bold))),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _timeSlots.map((t) {
                  final selected = t == _selectedTime;
                  return ChoiceChip(
                    label: Text(t),
                    selected: selected,
                    onSelected: (_) {
                      if (!mounted) return;
                      setState(() {
                        _selectedTime = t;
                      });
                    },
                  );
                }).toList(),
              ),
              const Spacer(),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8.0, vertical: 12.0),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Config.primaryColor),
                    onPressed: _loading ? null : _book,
                    child: _loading
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation(Colors.white)))
                        : const Text('Book Appointment'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
