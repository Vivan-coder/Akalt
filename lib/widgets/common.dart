import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/video_model.dart';
import '../screens/explore/location_feed_screen.dart';
import '../theme/app_theme.dart';
import '../utils/formatting.dart';

/// A network image that shows [icon] while missing, loading or broken.
class NetworkPicture extends StatelessWidget {
  final String url;
  final IconData icon;
  final double? width;
  final double? height;
  final BoxFit fit;

  const NetworkPicture({
    super.key,
    required this.url,
    this.icon = Icons.restaurant,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: Colors.grey[850],
      alignment: Alignment.center,
      child: Icon(icon, color: Colors.white38),
    );
    if (url.isEmpty) return placeholder;
    return CachedNetworkImage(
      imageUrl: url,
      width: width,
      height: height,
      fit: fit,
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => placeholder,
    );
  }
}

/// Profile picture, falling back to the first letter of the name.
class Avatar extends StatelessWidget {
  final String? url;
  final String name;
  final double radius;

  const Avatar({super.key, this.url, required this.name, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final hasPhoto = url != null && url!.isNotEmpty;
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first;
    return CircleAvatar(
      radius: radius,
      backgroundColor: Colors.grey[800],
      foregroundImage: hasPhoto ? CachedNetworkImageProvider(url!) : null,
      onForegroundImageError: hasPhoto ? (_, _) {} : null,
      child: Text(
        initial.toUpperCase(),
        style: TextStyle(
          color: Colors.white,
          fontSize: radius * 0.8,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  const EmptyState.error({super.key, this.onAction})
    : icon = Icons.cloud_off,
      title = 'Could not load this',
      message = 'Check your connection and try again.',
      actionLabel = onAction == null ? null : 'Try again';

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Colors.white38),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 4),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60),
              ),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// One square in a grid of posts. Opens the posts as a full-screen feed.
class PostTile extends StatelessWidget {
  final List<VideoModel> videos;
  final int index;
  final String title;

  const PostTile({
    super.key,
    required this.videos,
    required this.index,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final video = videos[index];
    return Semantics(
      button: true,
      label: '${video.dishName}, ${video.restaurantName}',
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LocationFeedScreen(
              videos: videos,
              initialIndex: index,
              title: title,
            ),
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            NetworkPicture(
              url: video.coverUrl,
              icon: video.isPhoto
                  ? Icons.restaurant
                  : Icons.play_circle_outline,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black54],
                ),
              ),
            ),
            if (video.isPhoto && video.imageUrls.length > 1)
              const Positioned(
                top: 6,
                right: 6,
                child: Icon(Icons.collections, color: Colors.white, size: 16),
              ),
            if (video.hasActiveOffer())
              const Positioned(top: 6, left: 6, child: OfferBadge()),
            Positioned(
              left: 6,
              bottom: 6,
              child: Row(
                children: [
                  Icon(
                    video.isPhoto ? Icons.favorite : Icons.play_arrow,
                    color: Colors.white,
                    size: 14,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    formatCount(video.isPhoto ? video.likes : video.views),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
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

const postGridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 180,
  crossAxisSpacing: 2,
  mainAxisSpacing: 2,
  childAspectRatio: 0.7,
);

class OfferBadge extends StatelessWidget {
  const OfferBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.secondaryColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'OFFER',
        style: TextStyle(
          color: Colors.black,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// A button that shows a spinner and ignores taps while [isBusy].
class BusyButton extends StatelessWidget {
  final bool isBusy;
  final String label;
  final VoidCallback? onPressed;

  const BusyButton({
    super.key,
    required this.isBusy,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: isBusy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        child: isBusy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(label),
      ),
    );
  }
}
