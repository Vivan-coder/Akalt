import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/video_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/video_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/video/video_feed.dart';
import '../main_layout.dart';

class HomeFeedScreen extends ConsumerStatefulWidget {
  const HomeFeedScreen({super.key});

  @override
  ConsumerState<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends ConsumerState<HomeFeedScreen> {
  bool _isFollowing = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _isFollowing ? _buildFollowing() : _buildForYou(),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _FeedTab(
                      label: 'Following',
                      isSelected: _isFollowing,
                      onTap: () => setState(() => _isFollowing = true),
                    ),
                    _FeedTab(
                      label: 'For You',
                      isSelected: !_isFollowing,
                      onTap: () => setState(() => _isFollowing = false),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForYou() {
    return ref
        .watch(homeFeedProvider)
        .when(
          data: (feed) => _buildFeed(
            key: 'for-you',
            videos: feed.videos,
            empty: const EmptyState(
              icon: Icons.restaurant_menu,
              title: 'Nothing here yet',
              message: 'Be the first to share a dish.',
            ),
            onNearEnd: () => ref.read(homeFeedProvider.notifier).loadMore(),
            onRefresh: () => ref.refresh(homeFeedProvider.future),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => EmptyState.error(
            onAction: () => ref.invalidate(homeFeedProvider),
          ),
        );
  }

  Widget _buildFollowing() {
    return ref
        .watch(followingFeedProvider)
        .when(
          skipLoadingOnReload: true,
          data: (videos) => _buildFeed(
            key: 'following',
            videos: videos,
            empty: const EmptyState(
              icon: Icons.people_outline,
              title: 'No posts from accounts you follow',
              message: 'Follow restaurants and people to see them here.',
            ),
            onRefresh: () => ref.refresh(followingFeedProvider.future),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => EmptyState.error(
            onAction: () => ref.invalidate(followingFeedProvider),
          ),
        );
  }

  Widget _buildFeed({
    required String key,
    required List<VideoModel> videos,
    required Widget empty,
    required Future<void> Function() onRefresh,
    VoidCallback? onNearEnd,
  }) {
    final blocked = ref.watch(
      userDetailsProvider.select((u) => u.value?.blockedUsers.join(',') ?? ''),
    );
    final blockedIds = blocked.split(',').toSet();
    final visible = [
      for (final video in videos)
        if (!blockedIds.contains(video.userId)) video,
    ];
    if (visible.isEmpty) return empty;
    return VideoFeed(
      key: PageStorageKey(key),
      videos: visible,
      bottomInset: navigationBarInset,
      onNearEnd: onNearEnd,
      onRefresh: onRefresh,
    );
  }
}

class _FeedTab extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FeedTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isSelected,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: isSelected ? Colors.white : Colors.white60,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 16,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            shadows: const [Shadow(blurRadius: 6, color: Colors.black54)],
          ),
        ),
      ),
    );
  }
}
