import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/analytics_model.dart';

enum AnalyticsEvent {
  view('views'),
  like('likes'),
  save('saves'),
  share('shares'),
  orderClick('orderClicks'),
  profileVisit('profileVisits');

  final String field;
  const AnalyticsEvent(this.field);
}

/// Keeps one small counter document per restaurant per day, so a dashboard
/// costs 7 or 30 reads however busy the restaurant is.
class AnalyticsService {
  final FirebaseFirestore _firestore;
  final DateTime Function() _clock;

  AnalyticsService({FirebaseFirestore? firestore, DateTime Function()? clock})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _clock = clock ?? DateTime.now;

  /// Bahrain is UTC+3 all year.
  DateTime _bahrainNow() => _clock().toUtc().add(const Duration(hours: 3));

  static String dayId(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  CollectionReference<Map<String, dynamic>> _stats(String restaurantId) =>
      _firestore
          .collection('restaurants')
          .doc(restaurantId)
          .collection('stats');

  /// Never throws: a missed statistic must not interrupt the user.
  Future<void> record(String restaurantId, AnalyticsEvent event) async {
    if (restaurantId.isEmpty) return;
    final now = _bahrainNow();
    try {
      await _stats(restaurantId).doc(dayId(now)).set({
        event.field: FieldValue.increment(1),
        'hours': {'${now.hour}': FieldValue.increment(1)},
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Could not record ${event.name}: $e');
    }
  }

  Future<RestaurantAnalytics> fetch(String restaurantId, int dayCount) async {
    final now = _bahrainNow();
    final today = DateTime.utc(now.year, now.month, now.day);
    final dates = [
      for (var i = dayCount - 1; i >= 0; i--) today.subtract(Duration(days: i)),
    ];
    final snapshot = await _stats(restaurantId)
        .where(FieldPath.documentId, isGreaterThanOrEqualTo: dayId(dates.first))
        .get();
    final byId = {for (final doc in snapshot.docs) doc.id: doc.data()};
    return RestaurantAnalytics([
      for (final date in dates)
        DailyStats.fromMap(date, byId[dayId(date)] ?? const {}),
    ]);
  }
}
