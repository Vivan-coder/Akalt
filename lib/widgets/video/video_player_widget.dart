import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/restaurant_model.dart';
import '../../models/user_model.dart';
import '../../models/video_model.dart';
import '../../providers/analytics_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/video_provider.dart';
import '../../screens/profile/profile_screen.dart';
import '../../screens/profile/restaurant_profile_screen.dart';
import '../../services/analytics_service.dart';
import '../../services/video_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/order_links.dart';
import '../../utils/session.dart';
import '../common.dart';
import '../order_buttons.dart';
import 'comments_sheet.dart';
import 'post_media.dart';
import 'post_menu.dart';

/// Keeps white text and icons readable over bright food.
const _shadows = [Shadow(color: Colors.black87, blurRadius: 6)];

/// A full-screen post: media, caption, order buttons and engagement actions.
class VideoPlayerWidget extends ConsumerStatefulWidget {
  final VideoModel video;

  /// True for the page on screen; its neighbours are loaded but silent.
  final bool isActive;
  final double bottomInset;

  const VideoPlayerWidget({
    super.key,
    required this.video,
    this.isActive = true,
    this.bottomInset = 0,
  });

  @override
  ConsumerState<VideoPlayerWidget> createState() => _VideoPlayerWidgetState();
}

class _VideoPlayerWidgetState extends ConsumerState<VideoPlayerWidget>
    with WidgetsBindingObserver {
  // Kept because `ref` can't be used in dispose().
  late final VideoService _videos;
  late final AnalyticsService _analytics;

  final _watchTime = Stopwatch();
  Timer? _viewTimer;
  bool _viewRecorded = false;

  bool _isPausedByUser = false;
  bool _isCovered = false;
  bool _isAppVisible = true;
  bool _showHeart = false;

  // Shown until the server confirms, so taps feel instant.
  bool? _pendingLike;
  bool? _pendingSave;

  bool get _isWatching => widget.isActive && !_isCovered && _isAppVisible;
  bool get _isPlaying => _isWatching && !_isPausedByUser;

  @override
  void initState() {
    super.initState();
    _videos = ref.read(videoServiceProvider);
    _analytics = ref.read(analyticsServiceProvider);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Flutter turns tickers off for screens hidden behind another one.
    _isCovered = !TickerMode.of(context);
    _syncWatching();
  }

  @override
  void didUpdateWidget(VideoPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) {
      _isPausedByUser = false;
      _flushWatchTime();
    }
    _syncWatching();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() => _isAppVisible = state == AppLifecycleState.resumed);
    _syncWatching();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _viewTimer?.cancel();
    _flushWatchTime();
    super.dispose();
  }

  /// Guests can't write statistics, and people don't count on their own posts.
  bool get _shouldCount {
    final userId = ref.read(currentUserIdProvider);
    return userId != null && userId != widget.video.userId;
  }

  void _syncWatching() {
    _isPlaying ? _watchTime.start() : _watchTime.stop();

    // A view counts after two seconds on screen.
    if (!_isWatching) {
      _viewTimer?.cancel();
      _viewTimer = null;
    } else if (!_viewRecorded && _viewTimer == null) {
      _viewTimer = Timer(const Duration(seconds: 2), () {
        if (!mounted || !_shouldCount) return;
        _viewRecorded = true;
        _videos.recordView(widget.video.id);
        _analytics.record(widget.video.restaurantId, AnalyticsEvent.view);
      });
    }
  }

  void _flushWatchTime() {
    final seconds = _watchTime.elapsed.inSeconds;
    _watchTime
      ..stop()
      ..reset();
    if (_viewRecorded && seconds > 0 && !widget.video.isPhoto) {
      _videos.recordWatchTime(widget.video.id, seconds);
    }
  }

  void _togglePause() {
    setState(() => _isPausedByUser = !_isPausedByUser);
    _syncWatching();
  }

  Future<void> _toggleLike(bool isLiked) async {
    if (_pendingLike != null) return;
    final user = requireUser(context, ref, 'like posts');
    if (user == null) return;
    setState(() => _pendingLike = !isLiked);
    try {
      final liked = await _videos.toggleLike(widget.video, user.uid);
      if (liked) {
        _analytics.record(widget.video.restaurantId, AnalyticsEvent.like);
      }
    } catch (_) {
      if (mounted) showMessage(context, 'Could not like this post');
    } finally {
      if (mounted) setState(() => _pendingLike = null);
    }
  }

  void _doubleTapLike(bool isLiked) {
    if (ref.read(currentUserIdProvider) != null) {
      setState(() => _showHeart = true);
      Timer(const Duration(milliseconds: 700), () {
        if (mounted) setState(() => _showHeart = false);
      });
    }
    if (!isLiked) _toggleLike(isLiked);
  }

  Future<void> _toggleSave(bool isSaved) async {
    if (_pendingSave != null) return;
    final user = requireUser(context, ref, 'save posts');
    if (user == null) return;
    setState(() => _pendingSave = !isSaved);
    try {
      final saved = await _videos.toggleSave(widget.video, user.uid);
      if (saved) {
        _analytics.record(widget.video.restaurantId, AnalyticsEvent.save);
      }
    } catch (_) {
      if (mounted) showMessage(context, 'Could not save this post');
    } finally {
      if (mounted) setState(() => _pendingSave = null);
    }
  }

  void _openComments() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommentsSheet(video: widget.video),
    );
  }

  Future<void> _share(RestaurantModel? restaurant) async {
    final video = widget.video;
    final price = video.price > 0 ? ' (${formatPrice(video.price)})' : '';
    final links = restaurant == null
        ? const <OrderLink>[]
        : orderLinksFor(restaurant);
    final result = await Share.share(
      '${video.dishName}$price at ${video.restaurantName}. Found on Akalt.'
      '${links.isEmpty ? '' : '\n${links.first.uri}'}',
    );
    if (result.status == ShareResultStatus.dismissed) return;
    if (ref.read(currentUserIdProvider) == null) return;
    await _videos.recordShare(video.id);
    await _analytics.record(video.restaurantId, AnalyticsEvent.share);
  }

  void _openRestaurant() {
    if (widget.video.restaurantId.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RestaurantProfileScreen(restaurantId: widget.video.restaurantId),
      ),
    );
  }

  void _openAuthor() {
    if (widget.video.isOfficial) return _openRestaurant();
    if (requireUser(context, ref, 'view profiles') == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileScreen(userId: widget.video.userId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Live counts; falls back to the copy the feed was loaded with.
    final liveVideo = ref.watch(videoByIdProvider(widget.video.id));
    if (liveVideo.hasValue && liveVideo.value == null) {
      return const ColoredBox(
        color: Colors.black,
        child: EmptyState(
          icon: Icons.no_food_outlined,
          title: 'This post is no longer available',
        ),
      );
    }
    final video = liveVideo.value ?? widget.video;
    final restaurant = ref
        .watch(restaurantByIdProvider(video.restaurantId))
        .value;
    final user = ref.watch(userDetailsProvider).value;

    final serverLiked = user?.likedVideos.contains(video.id) ?? false;
    final serverSaved = user?.savedVideos.contains(video.id) ?? false;
    final isLiked = _pendingLike ?? serverLiked;
    final isSaved = _pendingSave ?? serverSaved;

    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: video.isPhoto ? null : _togglePause,
            onDoubleTap: () => _doubleTapLike(isLiked),
            child: video.isPhoto
                ? PostPhotos(urls: video.imageUrls)
                : PostVideo(video: widget.video, isPlaying: _isPlaying),
          ),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black45,
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black87,
                  ],
                  stops: [0, 0.15, 0.45, 1],
                ),
              ),
            ),
          ),
          if (_isPausedByUser)
            const IgnorePointer(
              child: Center(
                child: Icon(Icons.play_arrow, size: 88, color: Colors.white70),
              ),
            ),
          IgnorePointer(
            child: Center(
              child: AnimatedScale(
                scale: _showHeart ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                child: const Icon(
                  Icons.favorite,
                  size: 110,
                  color: AppTheme.primaryColor,
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 12,
            bottom: 16,
            child: SafeArea(
              top: false,
              minimum: EdgeInsets.only(bottom: widget.bottomInset),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(shadows: _shadows),
                      child: _buildInfo(context, video, restaurant),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _buildActions(video, restaurant, user, isLiked, isSaved),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfo(
    BuildContext context,
    VideoModel video,
    RestaurantModel? restaurant,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: _openRestaurant,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  video.restaurantName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (restaurant?.isVerified ?? false) ...[
                const SizedBox(width: 6),
                const Icon(
                  Icons.verified,
                  color: AppTheme.primaryColor,
                  size: 16,
                ),
              ],
            ],
          ),
        ),
        if (!video.isOfficial)
          GestureDetector(
            onTap: _openAuthor,
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Posted by @${video.username}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Text(
          video.dishName,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 15),
        ),
        if (video.tags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              video.tags.map((tag) => '#$tag').join(' '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
        if (video.hasActiveOffer())
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const OfferBadge(),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    video.offerEndsAt == null
                        ? video.offerText
                        : '${video.offerText} '
                              '(until ${formatDay(video.offerEndsAt!.toLocal())})',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.secondaryColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (video.price > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              formatPrice(video.price),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        if (restaurant != null) ...[
          const SizedBox(height: 10),
          OrderButtons(restaurant: restaurant, video: video),
        ],
      ],
    );
  }

  Widget _buildActions(
    VideoModel video,
    RestaurantModel? restaurant,
    UserModel? user,
    bool isLiked,
    bool isSaved,
  ) {
    final isMuted = ref.watch(isMutedProvider);
    final author = video.isOfficial || user == null
        ? null
        : ref.watch(userByIdProvider(video.userId)).value;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: 'Open profile',
          child: GestureDetector(
            onTap: _openAuthor,
            child: Avatar(
              url: video.isOfficial ? restaurant?.imageUrl : author?.photoUrl,
              name: video.isOfficial ? video.restaurantName : video.username,
              radius: 22,
            ),
          ),
        ),
        const SizedBox(height: 12),
        _ActionButton(
          icon: isLiked ? Icons.favorite : Icons.favorite_border,
          color: isLiked ? AppTheme.primaryColor : Colors.white,
          label: formatCount(video.likes),
          tooltip: isLiked ? 'Unlike' : 'Like',
          onTap: () => _toggleLike(isLiked),
        ),
        _ActionButton(
          icon: Icons.comment_rounded,
          label: formatCount(video.comments),
          tooltip: 'Comments',
          onTap: _openComments,
        ),
        _ActionButton(
          icon: isSaved ? Icons.bookmark : Icons.bookmark_border,
          color: isSaved ? AppTheme.secondaryColor : Colors.white,
          label: formatCount(video.saves),
          tooltip: isSaved ? 'Remove from saved' : 'Save',
          onTap: () => _toggleSave(isSaved),
        ),
        _ActionButton(
          icon: Icons.share_rounded,
          label: formatCount(video.shares),
          tooltip: 'Share',
          onTap: () => _share(restaurant),
        ),
        if (!video.isPhoto)
          _ActionButton(
            icon: isMuted ? Icons.volume_off : Icons.volume_up,
            tooltip: isMuted ? 'Turn sound on' : 'Turn sound off',
            onTap: () => ref.read(isMutedProvider.notifier).toggle(),
          ),
        _ActionButton(
          icon: Icons.more_horiz,
          tooltip: 'More',
          onTap: () => showPostMenu(context, ref, video),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String? label;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    this.label,
    required this.tooltip,
    this.color = Colors.white,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IconButton(
          onPressed: onTap,
          tooltip: tooltip,
          icon: Icon(icon, color: color, size: 28, shadows: _shadows),
        ),
        if (label != null)
          Transform.translate(
            offset: const Offset(0, -6),
            child: Text(
              label!,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                shadows: _shadows,
              ),
            ),
          ),
      ],
    );
  }
}
