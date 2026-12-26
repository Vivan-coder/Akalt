import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../models/restaurant_model.dart';
import '../../providers/restaurant_provider.dart';
import '../../services/location_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/bahrain.dart';
import '../../widgets/common.dart';
import '../main_layout.dart';
import '../profile/restaurant_profile_screen.dart';
import 'explore_map_screen.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  String? _area;
  String? _cuisine;
  bool _nearestFirst = false;

  List<RestaurantModel> _filter(
    List<RestaurantModel> restaurants,
    LatLng? location,
  ) {
    final results = [
      for (final restaurant in restaurants)
        if (_area == null ||
            restaurant.address.toLowerCase().contains(_area!.toLowerCase()))
          if (_cuisine == null || restaurant.cuisine == _cuisine) restaurant,
    ];
    if (_nearestFirst && location != null) {
      results.sort(
        (a, b) => _distance(a, location).compareTo(_distance(b, location)),
      );
    } else {
      results.sort((a, b) => b.followersCount.compareTo(a.followersCount));
    }
    return results;
  }

  double _distance(RestaurantModel restaurant, LatLng location) =>
      restaurant.hasLocation
      ? distanceInKm(
          location,
          LatLng(restaurant.latitude, restaurant.longitude),
        )
      : double.infinity;

  @override
  Widget build(BuildContext context) {
    // Only ask for the location once the user wants to sort by it.
    final locationAsync = _nearestFirst
        ? ref.watch(userLocationProvider)
        : const AsyncData<LatLng?>(null);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Explore'),
        actions: [
          IconButton(
            tooltip: 'Open map',
            icon: const Icon(Icons.map_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ExploreMapScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _ChipRow(
            children: [
              _chip(
                'Nearest',
                _nearestFirst,
                () => setState(() => _nearestFirst = !_nearestFirst),
                icon: Icons.near_me,
              ),
              for (final area in bahrainAreas)
                _chip(
                  area,
                  _area == area,
                  () => setState(() => _area = _area == area ? null : area),
                ),
            ],
          ),
          _ChipRow(
            children: [
              for (final cuisine in cuisines)
                _chip(
                  cuisine,
                  _cuisine == cuisine,
                  () => setState(
                    () => _cuisine = _cuisine == cuisine ? null : cuisine,
                  ),
                ),
            ],
          ),
          if (_nearestFirst &&
              locationAsync.hasValue &&
              locationAsync.value == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'We can\'t find you. Check that location is on.',
                      style: TextStyle(color: Colors.white60),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(userLocationProvider),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ref
                .watch(restaurantsProvider)
                .when(
                  data: (restaurants) {
                    final results = _filter(restaurants, locationAsync.value);
                    if (results.isEmpty) {
                      return EmptyState(
                        icon: Icons.storefront_outlined,
                        title: restaurants.isEmpty
                            ? 'No restaurants yet'
                            : 'No restaurants match',
                        message: restaurants.isEmpty
                            ? 'Restaurants appear here once they are verified.'
                            : 'Try removing a filter.',
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        navigationBarInset + 16,
                      ),
                      itemCount: results.length,
                      itemBuilder: (_, index) => _RestaurantCard(
                        restaurant: results[index],
                        location: locationAsync.value,
                      ),
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => EmptyState.error(
                    onAction: () => ref.invalidate(restaurantsProvider),
                  ),
                ),
          ),
        ],
      ),
    );
  }

  Widget _chip(
    String label,
    bool isSelected,
    VoidCallback onTap, {
    IconData? icon,
  }) {
    return FilterChip(
      label: Text(label),
      avatar: icon == null ? null : Icon(icon, size: 16),
      selected: isSelected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      backgroundColor: AppTheme.surfaceColor,
      selectedColor: AppTheme.primaryColor.withValues(alpha: 0.35),
      labelStyle: const TextStyle(color: Colors.white),
    );
  }
}

class _ChipRow extends StatelessWidget {
  final List<Widget> children;

  const _ChipRow({required this.children});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, index) => Center(child: children[index]),
      ),
    );
  }
}

class _RestaurantCard extends StatelessWidget {
  final RestaurantModel restaurant;
  final LatLng? location;

  const _RestaurantCard({required this.restaurant, this.location});

  @override
  Widget build(BuildContext context) {
    final details = [
      restaurant.cuisine,
      restaurant.priceRange,
      restaurant.address,
      if (location != null && restaurant.hasLocation)
        formatDistance(
          distanceInKm(
            location!,
            LatLng(restaurant.latitude, restaurant.longitude),
          ),
        ),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                RestaurantProfileScreen(restaurantId: restaurant.id),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NetworkPicture(
              url: restaurant.imageUrl,
              height: 150,
              width: double.infinity,
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          restaurant.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Icon(Icons.star, color: Colors.amber, size: 18),
                      const SizedBox(width: 4),
                      Text(restaurant.ratingLabel),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    details.where((d) => d.isNotEmpty).join(' • '),
                    style: const TextStyle(color: Colors.white60),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
