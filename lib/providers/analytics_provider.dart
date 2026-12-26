import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/analytics_model.dart';
import '../services/analytics_service.dart';

final analyticsServiceProvider = Provider<AnalyticsService>((ref) {
  return AnalyticsService();
});

/// Statistics for the last `days` days, today included.
final restaurantAnalyticsProvider = FutureProvider.autoDispose
    .family<RestaurantAnalytics, ({String restaurantId, int days})>((ref, key) {
      return ref
          .watch(analyticsServiceProvider)
          .fetch(key.restaurantId, key.days);
    });
