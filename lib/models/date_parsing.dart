import 'package:cloud_firestore/cloud_firestore.dart';

/// Reads a date stored either as an ISO string or a Firestore timestamp.
DateTime? parseDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is String) return DateTime.tryParse(value);
  return null;
}
