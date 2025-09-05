// lib/components/doctor_card.dart
import 'package:doctor_appointment_app/main.dart';
import 'package:doctor_appointment_app/screens/doctor_details.dart';
import 'package:doctor_appointment_app/utils/config.dart';
import 'package:flutter/material.dart';

/// Map doc_id -> local asset (update to match your assets)
const Map<int, String> _localDoctorImages = {
  1: 'assets/doc1.jpg',
  5: 'assets/doc2.jpg',
  7: 'assets/doc3.jpg',
};

const List<String> _categoriesPool = [
  'General',
  'Dental',
  'Cardiology',
  'Dermatology',
  'Gynecology',
  'Pediatrics',
];

class DoctorCard extends StatelessWidget {
  const DoctorCard({
    Key? key,
    required this.doctor,
    required this.isFav,
  }) : super(key: key);

  final Map<String, dynamic> doctor;
  final bool isFav;

  ImageProvider _imageProvider() {
    // Try local mapping first (doc_id)
    try {
      final rawId = doctor['doc_id'] ?? doctor['id'];
      final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      if (id != null && _localDoctorImages.containsKey(id)) {
        return AssetImage(_localDoctorImages[id]!);
      }
    } catch (_) {}

    // Try fields the backend might provide
    final raw = (doctor['image'] ??
            doctor['doctor_profile'] ??
            doctor['doctor_image'] ??
            doctor['profile'] ??
            '')
        .toString();

    if (raw.isEmpty) {
      final name = doctor['doctor_name'] ?? doctor['name'] ?? 'Doctor';
      return NetworkImage(
          'https://ui-avatars.com/api/?name=${Uri.encodeComponent(name)}');
    }

    if (raw.startsWith('http')) return NetworkImage(raw);
    if (raw.startsWith('assets/')) return AssetImage(raw);
    final cleaned = raw.replaceFirst(RegExp(r'^/+'), '');
    return NetworkImage('${Config.baseUrl}/storage/$cleaned');
  }

  String _categoryText() {
    final serverCat = doctor['category'];
    if (serverCat != null && serverCat.toString().trim().isNotEmpty) {
      return serverCat.toString();
    }
    // deterministic pick based on doc id
    try {
      final rawId = doctor['doc_id'] ?? doctor['id'];
      final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      if (id != null) return _categoriesPool[id.abs() % _categoriesPool.length];
    } catch (_) {}
    return _categoriesPool[0];
  }

  @override
  Widget build(BuildContext context) {
    Config().init(context);

    final name = "Dr ${doctor['doctor_name'] ?? doctor['name'] ?? ''}";
    final category = _categoryText();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      height: 150,
      child: GestureDetector(
        child: Card(
          elevation: 5,
          color: Colors.white,
          child: Row(
            children: [
              SizedBox(
                width: Config.widthSize! * 0.33,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image(
                    image: _imageProvider(),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, st) => Container(
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.person, size: 40),
                    ),
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return const Center(child: CircularProgressIndicator());
                    },
                  ),
                ),
              ),
              Flexible(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        category,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.normal,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: const <Widget>[
                          Icon(
                            Icons.star_border,
                            color: Colors.yellow,
                            size: 16,
                          ),
                          Spacer(flex: 1),
                          Text('4.5'),
                          Spacer(flex: 1),
                          Text('Reviews'),
                          Spacer(flex: 1),
                          Text('(20)'),
                          Spacer(flex: 7),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        onTap: () {
          MyApp.navigatorKey.currentState!.push(MaterialPageRoute(
            builder: (_) => DoctorDetails(
              doctor: doctor,
              isFav: isFav,
            ),
          ));
        },
      ),
    );
  }
}
