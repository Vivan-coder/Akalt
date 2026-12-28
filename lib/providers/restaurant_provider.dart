import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../models/menu_item_model.dart';
import '../models/restaurant_model.dart';
import '../models/review_model.dart';
import '../services/location_service.dart';
import '../services/restaurant_service.dart';
import 'auth_provider.dart';

final restaurantServiceProvider = Provider<RestaurantService>((ref) {
  return RestaurantService();
});

/// Verified restaurants, live.
final restaurantsProvider = StreamProvider<List<RestaurantModel>>((ref) {
  return ref.watch(restaurantServiceProvider).streamVerified();
});

/// Restaurants waiting for approval. Admins only.
final pendingRestaurantsProvider =
    StreamProvider.autoDispose<List<RestaurantModel>>((ref) {
      return ref.watch(restaurantServiceProvider).streamPending();
    });

final restaurantByIdProvider = StreamProvider.autoDispose
    .family<RestaurantModel?, String>((ref, id) {
      if (id.isEmpty) return Stream.value(null);
      return ref.watch(restaurantServiceProvider).streamById(id);
    });

/// The page owned by the signed-in business account.
final currentBusinessProvider = StreamProvider<RestaurantModel?>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return Stream.value(null);
  return ref.watch(restaurantServiceProvider).streamById(userId);
});

final menuProvider = StreamProvider.autoDispose
    .family<List<MenuItemModel>, String>((ref, restaurantId) {
      return ref.watch(restaurantServiceProvider).streamMenu(restaurantId);
    });

final reviewsProvider = StreamProvider.autoDispose
    .family<List<ReviewModel>, String>((ref, restaurantId) {
      return ref.watch(restaurantServiceProvider).streamReviews(restaurantId);
    });

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

/// Asks for permission the first time something needs it.
final userLocationProvider = FutureProvider<LatLng?>((ref) {
  return ref.watch(locationServiceProvider).currentLocation();
});
