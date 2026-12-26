import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/restaurant_model.dart';
import '../models/video_model.dart';
import '../providers/analytics_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/video_provider.dart';
import '../services/analytics_service.dart';
import '../theme/app_theme.dart';
import '../utils/order_links.dart';
import '../utils/session.dart';

/// Buttons that send the user to WhatsApp, Talabat and so on. Clicks are
/// counted for the restaurant, and for [video] when shown on a post.
class OrderButtons extends ConsumerWidget {
  final RestaurantModel restaurant;
  final VideoModel? video;

  const OrderButtons({super.key, required this.restaurant, this.video});

  static const _icons = {
    OrderChannel.direct: Icons.shopping_bag_outlined,
    OrderChannel.whatsapp: Icons.chat,
    OrderChannel.talabat: Icons.delivery_dining,
    OrderChannel.instagram: Icons.camera_alt_outlined,
    OrderChannel.website: Icons.language,
  };

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    OrderLink link,
  ) async {
    final videos = ref.read(videoServiceProvider);
    final analytics = ref.read(analyticsServiceProvider);
    final userId = ref.read(currentUserIdProvider);

    var opened = false;
    try {
      opened = await launchUrl(link.uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Handled below, together with a plain "false".
    }
    if (!opened) {
      if (context.mounted) showMessage(context, 'Could not open ${link.label}');
      return;
    }
    // Guests can't write statistics, and owners shouldn't inflate their own.
    if (userId == null || userId == restaurant.id) return;
    if (video != null) {
      await videos.recordOrderClick(video!);
    } else {
      await videos.recordRestaurantOrderClick(restaurant.id);
    }
    await analytics.record(restaurant.id, AnalyticsEvent.orderClick);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var links = orderLinksFor(restaurant, dishName: video?.dishName);
    // On a post there is only room for the ways to order.
    if (video != null) {
      links = links
          .where(
            (l) =>
                l.channel != OrderChannel.instagram &&
                l.channel != OrderChannel.website,
          )
          .toList();
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (index, link) in links.indexed)
          FilledButton.icon(
            onPressed: () => _open(context, ref, link),
            style: FilledButton.styleFrom(
              backgroundColor: index == 0
                  ? AppTheme.primaryColor
                  : Colors.white.withValues(alpha: 0.15),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: Icon(_icons[link.channel], size: 18),
            label: Text(link.label),
          ),
      ],
    );
  }
}
