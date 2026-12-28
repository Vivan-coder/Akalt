import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../models/restaurant_model.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/video_provider.dart';
import '../../services/location_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/session.dart';
import '../../widgets/akalt_map.dart';
import '../../widgets/common.dart';
import '../profile/restaurant_profile_screen.dart';

const _nearbyRadiusKm = 2.0;

class ExploreMapScreen extends ConsumerStatefulWidget {
  const ExploreMapScreen({super.key});

  @override
  ConsumerState<ExploreMapScreen> createState() => _ExploreMapScreenState();
}

class _ExploreMapScreenState extends ConsumerState<ExploreMapScreen> {
  bool _isSearching = false;

  Future<void> _showNearby(
    LatLng point,
    List<RestaurantModel> restaurants,
  ) async {
    final ids = [
      for (final r in restaurants)
        if (distanceInKm(point, LatLng(r.latitude, r.longitude)) <=
            _nearbyRadiusKm)
          r.id,
    ];
    if (ids.isEmpty) {
      showMessage(context, 'No restaurants within 2 km of here');
      return;
    }

    setState(() => _isSearching = true);
    try {
      final videos = await ref.read(videoServiceProvider).fetchByAccounts(ids);
      if (!mounted) return;
      if (videos.isEmpty) {
        showMessage(context, 'No posts within 2 km of here yet');
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => SizedBox(
          height: 320,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Nearby eats (${videos.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(16),
                  itemCount: videos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, index) => ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 150,
                      child: PostTile(
                        videos: videos,
                        index: index,
                        title: 'Nearby eats',
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } catch (_) {
      if (mounted) showMessage(context, 'Could not load nearby posts');
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  void _showRestaurant(RestaurantModel restaurant) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Avatar(
                  url: restaurant.imageUrl,
                  name: restaurant.name,
                  radius: 28,
                ),
                title: Text(restaurant.name),
                subtitle: Text('${restaurant.cuisine} • ${restaurant.address}'),
              ),
              const SizedBox(height: 8),
              BusyButton(
                isBusy: false,
                label: 'View restaurant',
                onPressed: () {
                  Navigator.pop(sheetContext);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          RestaurantProfileScreen(restaurantId: restaurant.id),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(userLocationProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Map')),
      body: ref
          .watch(restaurantsProvider)
          .when(
            data: (all) {
              final restaurants = all.where((r) => r.hasLocation).toList();
              return Stack(
                children: [
                  AkaltMap(
                    onLongPress: (point) => _showNearby(point, restaurants),
                    markers: [
                      if (location != null)
                        Marker(
                          point: location,
                          width: 20,
                          height: 20,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.blue,
                              shape: BoxShape.circle,
                              border: Border.fromBorderSide(
                                BorderSide(color: Colors.white, width: 3),
                              ),
                            ),
                          ),
                        ),
                      for (final restaurant in restaurants)
                        Marker(
                          point: LatLng(
                            restaurant.latitude,
                            restaurant.longitude,
                          ),
                          width: 44,
                          height: 44,
                          // The tip of the pin marks the spot.
                          alignment: Alignment.topCenter,
                          child: Tooltip(
                            message: restaurant.name,
                            child: GestureDetector(
                              onTap: () => _showRestaurant(restaurant),
                              child: const Icon(
                                Icons.location_on,
                                color: AppTheme.primaryColor,
                                size: 44,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 12,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceColor,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text('Hold anywhere to see posts nearby'),
                      ),
                    ),
                  ),
                  if (_isSearching)
                    const Center(child: CircularProgressIndicator()),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => EmptyState.error(
              onAction: () => ref.invalidate(restaurantsProvider),
            ),
          ),
      floatingActionButton: location == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showNearby(
                location,
                (ref.read(restaurantsProvider).value ?? [])
                    .where((r) => r.hasLocation)
                    .toList(),
              ),
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.near_me),
              label: const Text('Near me'),
            ),
    );
  }
}
