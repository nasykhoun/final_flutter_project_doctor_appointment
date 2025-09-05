// lib/utils/image_helper.dart
import 'package:doctor_appointment_app/utils/config.dart';

/// Returns a safe, absolute image URL for a doctor-like object.
/// - If [raw] is null/empty -> returns a ui-avatar fallback URL
/// - If [raw] already starts with http(s) -> returns it unchanged
/// - Otherwise treats raw as a storage path and returns "<Config.baseUrl>/storage/<raw>"
String buildImageUrlFromRaw(dynamic raw, {String? fallbackName}) {
  final rawStr = raw?.toString() ?? '';

  if (rawStr.isEmpty) {
    final name = fallbackName ?? 'Doctor';
    return 'https://ui-avatars.com/api/?name=${Uri.encodeComponent(name)}';
  }

  // If already full URL, return as-is
  if (RegExp(r'^https?:\/\/', caseSensitive: false).hasMatch(rawStr)) {
    return rawStr;
  }

  // Otherwise clean and prepend storage URL
  final cleaned = rawStr.replaceFirst(RegExp(r'^/+'), '');
  return '${Config.baseUrl}/storage/$cleaned';
}

/// Convenience: accept a doctor Map and try common fields for image.
String buildDoctorImageUrl(Map<String, dynamic>? doctor) {
  if (doctor == null) {
    return buildImageUrlFromRaw(null);
  }

  // check common keys (adjust/extend if your backend uses different keys)
  final possible = [
    doctor['image'],
    doctor['doctor_profile'],
    doctor['doctor_image'],
    doctor['profile'],
    // sometimes API returns nested user.image
    doctor['user'] is Map ? (doctor['user'] as Map)['image'] : null,
  ];

  // pick first non-empty value
  for (final p in possible) {
    if (p != null && p.toString().trim().isNotEmpty) {
      return buildImageUrlFromRaw(p,
          fallbackName: doctor['doctor_name'] ?? doctor['name']);
    }
  }

  // fallback to ui-avatar with the doctor's name
  return buildImageUrlFromRaw(null,
      fallbackName: doctor['doctor_name'] ?? doctor['name']);
}
