import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/restaurant_model.dart';
import '../../providers/analytics_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/video_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/common.dart';
import '../business/dashboard_screen.dart';
import '../business/menu_manager_screen.dart';
import '../business/restaurant_form_screen.dart';
import '../main_layout.dart';
import 'restaurant_profile_screen.dart';
import 'settings_screen.dart';

/// Home base for a verified restaurant account.
class BusinessProfileScreen extends ConsumerWidget {
  const BusinessProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final restaurant = ref.watch(currentBusinessProvider).value;
    void open(Widget screen) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(
        title: Text(restaurant?.name ?? 'My restaurant'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: () => open(const SettingsScreen()),
          ),
        ],
      ),
      body: restaurant == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                16,
                8,
                16,
                navigationBarInset + 16,
              ),
              children: [
                Row(
                  children: [
                    Avatar(
                      url: restaurant.imageUrl,
                      name: restaurant.name,
                      radius: 36,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${restaurant.cuisine} • ${restaurant.address}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                            ),
                            onPressed: () => open(
                              RestaurantProfileScreen(
                                restaurantId: restaurant.id,
                              ),
                            ),
                            child: const Text('View public page'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _WeekSummary(restaurant: restaurant),
                const SizedBox(height: 16),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final (icon, label, screen) in [
                        (
                          Icons.insights,
                          'Dashboard',
                          BusinessDashboardScreen(restaurant: restaurant),
                        ),
                        (
                          Icons.restaurant_menu,
                          'Menu',
                          MenuManagerScreen(restaurantId: restaurant.id),
                        ),
                        (
                          Icons.storefront,
                          'Edit restaurant page',
                          RestaurantFormScreen(restaurant: restaurant),
                        ),
                      ])
                        ListTile(
                          leading: Icon(icon),
                          title: Text(label),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => open(screen),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'My posts',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                _Posts(restaurant: restaurant),
              ],
            ),
    );
  }
}

class _WeekSummary extends ConsumerWidget {
  final RestaurantModel restaurant;

  const _WeekSummary({required this.restaurant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref
        .watch(
          restaurantAnalyticsProvider((restaurantId: restaurant.id, days: 7)),
        )
        .value;
    String count(int? value) => value == null ? '–' : formatCount(value);

    return Row(
      children: [
        for (final (index, (label, value)) in [
          ('Views\nthis week', count(week?.views)),
          ('Order clicks\nthis week', count(week?.orderClicks)),
          ('Followers\n', formatCount(restaurant.followersCount)),
          ('Rating\n', restaurant.ratingLabel),
        ].indexed) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Posts extends ConsumerWidget {
  final RestaurantModel restaurant;

  const _Posts({required this.restaurant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(userVideosProvider(restaurant.id))
        .when(
          data: (posts) => posts.isEmpty
              ? const EmptyState(
                  icon: Icons.videocam_outlined,
                  title: 'No posts yet',
                  message: 'Tap + to show off your first dish.',
                )
              : GridView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: postGridDelegate,
                  itemCount: posts.length,
                  itemBuilder: (_, index) => PostTile(
                    videos: posts,
                    index: index,
                    title: restaurant.name,
                  ),
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => EmptyState.error(
            onAction: () => ref.invalidate(userVideosProvider(restaurant.id)),
          ),
        );
  }
}
