// lib/screens/doctor_details.dart
import 'package:doctor_appointment_app/components/button.dart';
import 'package:doctor_appointment_app/models/auth_model.dart';
import 'package:doctor_appointment_app/providers/dio_provider.dart';
import 'package:doctor_appointment_app/utils/config.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../components/custom_appbar.dart';

/// Local image mapping for details (update to your assets)
const Map<int, String> _localDoctorImages = {
  1: 'assets/doc1.jpg',
  5: 'assets/doc2.jpg',
  7: 'assets/doc3.jpg',
};

class DoctorDetails extends StatefulWidget {
  const DoctorDetails({Key? key, this.doctor, this.isFav = false})
      : super(key: key);

  final Map<String, dynamic>? doctor;
  final bool isFav;

  @override
  State<DoctorDetails> createState() => _DoctorDetailsState();
}

class _DoctorDetailsState extends State<DoctorDetails> {
  /// local copy of doctor passed via constructor (may be empty if route used)
  Map<String, dynamic> _ctorDoctor = {};
  bool isFav = false;

  @override
  void initState() {
    super.initState();
    _ctorDoctor = Map<String, dynamic>.from(widget.doctor ?? {});
    isFav = widget.isFav;
  }

  /// Build an ImageProvider that prefers local assets for the three mapped doctors,
  /// otherwise uses the provided url/profile or a ui-avatar fallback.
  ImageProvider _buildDoctorImageProvider(Map<String, dynamic> doc) {
    try {
      final rawId = doc['doc_id'] ?? doc['id'];
      final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      if (id != null && _localDoctorImages.containsKey(id)) {
        return AssetImage(_localDoctorImages[id]!);
      }
    } catch (_) {}

    final raw = doc['doctor_profile'] ??
        doc['image'] ??
        doc['doctor_image'] ??
        doc['profile'] ??
        '';

    String rawStr = '';
    if (raw is List && raw.isNotEmpty) {
      rawStr = raw.first.toString();
    } else if (raw != null) {
      rawStr = raw.toString();
    }

    if (rawStr.isEmpty) {
      final name = doc['doctor_name'] ??
          (doc['user'] != null ? doc['user']['name'] : 'Doctor');
      return NetworkImage(
          'https://ui-avatars.com/api/?name=${Uri.encodeComponent(name)}');
    }

    if (rawStr.startsWith('http')) return NetworkImage(rawStr);
    if (rawStr.startsWith('assets/')) return AssetImage(rawStr);
    final cleaned = rawStr.replaceFirst(RegExp(r'^/+'), '');
    return NetworkImage('${Config.baseUrl}/storage/$cleaned');
  }

  /// If doctor map does not contain 'experience', derive a deterministic small integer
  /// based on doc_id so the three mapped doctors get stable experiences.
  int _computeExperience(Map<String, dynamic> doc) {
    final exp = doc['experience'];
    if (exp is int && exp > 0) return exp;
    if (exp is String) {
      final p = int.tryParse(exp);
      if (p != null) return p;
    }
    try {
      final rawId = doc['doc_id'] ?? doc['id'];
      final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      if (id != null) {
        // simple deterministic mapping -> results between 1..8
        return (id % 8) + 1;
      }
    } catch (_) {}
    return 3;
  }

  /// Get category text or pick one from pool deterministically
  String _categoryText(Map<String, dynamic> doc) {
    final serverCat = doc['category'];
    if (serverCat != null && serverCat.toString().trim().isNotEmpty) {
      return serverCat.toString();
    }
    const List<String> pool = [
      'General',
      'Dental',
      'Cardiology',
      'Dermatology',
      'Gynecology',
      'Pediatrics'
    ];
    try {
      final rawId = doc['doc_id'] ?? doc['id'];
      final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      if (id != null) return pool[id.abs() % pool.length];
    } catch (_) {}
    return 'General';
  }

  /// Find doctor inside AuthModel cached user by doc_id (safe).
  Map<String, dynamic>? _findDoctorInAuth(
      AuthModel auth, Map<String, dynamic> maybeDoc) {
    try {
      final rawId = maybeDoc['doc_id'] ?? maybeDoc['id'];
      final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      if (id == null) return null;

      if (auth.getUser.containsKey('doctor') &&
          auth.getUser['doctor'] is List) {
        for (var d in auth.getUser['doctor']) {
          if (d is Map<String, dynamic>) {
            final docId = d['doc_id'] ?? d['id'];
            final did =
                docId is int ? docId : int.tryParse(docId?.toString() ?? '');
            if (did == id) return Map<String, dynamic>.from(d);
          }
        }
      }
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    Config().init(context);

    // determine the "active" doctor to show:
    // priority: constructor doctor -> route args -> lookup in AuthModel cached user -> empty
    final args = ModalRoute.of(context)?.settings.arguments;
    final Map<String, dynamic>? docFromArgs =
        args is Map<String, dynamic> ? args.cast<String, dynamic>() : null;

    final auth = Provider.of<AuthModel>(context);

    // base doctor candidate (constructor has priority)
    Map<String, dynamic> candidate = {};
    if (_ctorDoctor.isNotEmpty) {
      candidate = Map<String, dynamic>.from(_ctorDoctor);
    } else if (docFromArgs != null && docFromArgs.isNotEmpty) {
      candidate = Map<String, dynamic>.from(docFromArgs);
    }

    // try to find latest doctor info from AuthModel cached user (keeps patients updated)
    Map<String, dynamic>? foundFromAuth;
    if (candidate.isNotEmpty) {
      foundFromAuth = _findDoctorInAuth(auth, candidate);
    } else if (docFromArgs != null && docFromArgs.isNotEmpty) {
      foundFromAuth = _findDoctorInAuth(auth, docFromArgs);
    }

    // final displayed doctor: prefer foundFromAuth (most up-to-date), else candidate,
    // else attempt to use a first doctor from auth.getUser if available (fallback).
    Map<String, dynamic> displayed;
    if (foundFromAuth != null && foundFromAuth.isNotEmpty) {
      displayed = foundFromAuth;
    } else if (candidate.isNotEmpty) {
      displayed = candidate;
    } else {
      // fallback: if auth has doctors, show first one
      final u = auth.getUser;
      if (u.containsKey('doctor') &&
          u['doctor'] is List &&
          u['doctor'].isNotEmpty) {
        displayed = Map<String, dynamic>.from(u['doctor'][0]);
      } else {
        displayed = {};
      }
    }

    final name = displayed['doctor_name'] ??
        displayed['name'] ??
        displayed['user']?['name'] ??
        '';

    // patients & experience computed with safe fallbacks
    final patients = (displayed['patients'] is int)
        ? displayed['patients']
        : int.tryParse(displayed['patients']?.toString() ?? '') ?? 0;
    final exp = _computeExperience(displayed);
    final category = _categoryText(displayed);

    return Scaffold(
      appBar: CustomAppBar(
        appTitle: 'Doctor Details',
        icon: const FaIcon(Icons.arrow_back_ios),
        actions: [
          IconButton(
            onPressed: () async {
              final list =
                  Provider.of<AuthModel>(context, listen: false).getFav;

              if (list.contains(displayed['doc_id'])) {
                list.removeWhere((id) => id == displayed['doc_id']);
              } else {
                list.add(displayed['doc_id']);
              }

              Provider.of<AuthModel>(context, listen: false).setFavList(list);

              final SharedPreferences prefs =
                  await SharedPreferences.getInstance();
              final token = prefs.getString('token') ?? '';

              if (token.isNotEmpty) {
                final response = await DioProvider().storeFavDoc(token, list);
                if (response == 200) {
                  setState(() {
                    isFav = !isFav;
                  });
                }
              }
            },
            icon: FaIcon(
              isFav ? Icons.favorite_rounded : Icons.favorite_outline,
              color: Colors.red,
            ),
          )
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // top area (picture + name + static details)
            Container(
              width: double.infinity,
              child: Column(
                children: <Widget>[
                  CircleAvatar(
                    radius: 65.0,
                    backgroundImage: _buildDoctorImageProvider(displayed),
                    backgroundColor: Colors.white,
                  ),
                  Config.spaceMedium,
                  Text(
                    "Dr ${name}",
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 24.0,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Config.spaceSmall,
                  SizedBox(
                    width: Config.widthSize! * 0.75,
                    child: Text(
                      // small summary including category
                      'Specialist: $category. MBBS, MRCP (where applicable).',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 15,
                      ),
                      softWrap: true,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Config.spaceSmall,
                  SizedBox(
                    width: Config.widthSize! * 0.75,
                    child: Text(
                      'Sarawak General Hospital',
                      style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      softWrap: true,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),

            // body info
            Container(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Config.spaceSmall,
                  // Info row
                  Row(
                    children: <Widget>[
                      _InfoCard(label: 'Patients', value: '$patients'),
                      const SizedBox(width: 15),
                      _InfoCard(label: 'Experiences', value: '$exp years'),
                      const SizedBox(width: 15),
                      const _InfoCard(label: 'Rating', value: '4.6'),
                    ],
                  ),
                  Config.spaceMedium,
                  const Text(
                    'About Doctor',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
                  ),
                  Config.spaceSmall,
                  Text(
                    'Dr. $name is an experienced $category specialist at Sarawak, graduated since 2008 and completed training at Sungai Buloh General Hospital.',
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                    softWrap: true,
                    textAlign: TextAlign.justify,
                  ),
                ],
              ),
            ),

            const Spacer(),

            Padding(
              padding: const EdgeInsets.all(20),
              child: Button(
                width: double.infinity,
                title: 'Book Appointment',
                onPressed: () {
                  Navigator.of(context).pushNamed(
                    'booking_page',
                    arguments: {"doctor_id": displayed['doc_id']},
                  );
                },
                disable: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// small internal info card used above
class _InfoCard extends StatelessWidget {
  const _InfoCard({Key? key, required this.label, required this.value})
      : super(key: key);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          color: Config.primaryColor,
        ),
        padding: const EdgeInsets.symmetric(
          vertical: 15,
          horizontal: 15,
        ),
        child: Column(
          children: <Widget>[
            Text(
              label,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
