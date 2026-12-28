import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/user_model.dart';
import '../../models/video_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/video_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/session.dart';
import '../../widgets/common.dart';
import '../../widgets/follow_button.dart';
import '../main_layout.dart';
import 'edit_profile_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends ConsumerWidget {
  /// Whose profile to show; the signed-in user's own when null.
  final String? userId;

  const ProfileScreen({super.key, this.userId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUserId = ref.watch(currentUserIdProvider);
    final targetId = userId ?? currentUserId;

    if (targetId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: EmptyState(
          icon: Icons.person_outline,
          title: 'You are browsing as a guest',
          message: 'Log in to like, save and post, and to follow restaurants.',
          actionLabel: 'Log in or sign up',
          onAction: () => goToLogin(context),
        ),
      );
    }

    final isSelf = targetId == currentUserId;
    final userAsync = isSelf
        ? ref.watch(userDetailsProvider)
        : ref.watch(userByIdProvider(targetId));

    return Scaffold(
      appBar: AppBar(
        title: Text(userAsync.value?.username ?? 'Profile'),
        actions: [
          if (isSelf)
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ),
        ],
      ),
      body: userAsync.when(
        data: (user) => user == null
            ? const EmptyState(
                icon: Icons.person_off_outlined,
                title: 'This account no longer exists',
              )
            : _ProfileBody(user: user, isSelf: isSelf),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => EmptyState.error(
          onAction: () => isSelf
              ? ref.invalidate(userDetailsProvider)
              : ref.invalidate(userByIdProvider(targetId)),
        ),
      ),
    );
  }
}

class _ProfileBody extends ConsumerWidget {
  final UserModel user;
  final bool isSelf;

  const _ProfileBody({required this.user, required this.isSelf});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(userVideosProvider(user.uid));
    final likes = (postsAsync.value ?? []).fold<int>(
      0,
      (total, post) => total + post.likes,
    );

    // Liked and saved posts are private to their owner.
    return DefaultTabController(
      length: isSelf ? 3 : 1,
      child: NestedScrollView(
        headerSliverBuilder: (_, _) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Avatar(url: user.photoUrl, name: user.username, radius: 48),
                  const SizedBox(height: 12),
                  Text(
                    '@${user.username}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (user.bio.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(user.bio, textAlign: TextAlign.center),
                    ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _Stat('Following', user.following.length),
                      _Stat('Followers', user.followers.length),
                      _Stat('Likes', likes),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (isSelf)
                    OutlinedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EditProfileScreen(user: user),
                        ),
                      ),
                      child: const Text('Edit profile'),
                    )
                  else
                    FollowButton(targetId: user.uid, isRestaurant: false),
                ],
              ),
            ),
          ),
          if (isSelf)
            const SliverToBoxAdapter(
              child: TabBar(
                indicatorColor: AppTheme.primaryColor,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white60,
                tabs: [
                  Tab(text: 'Posts'),
                  Tab(text: 'Liked'),
                  Tab(text: 'Saved'),
                ],
              ),
            ),
        ],
        body: TabBarView(
          children: [
            _PostGrid(
              postsAsync,
              title: '@${user.username}',
              empty: 'No posts yet',
              onRetry: () => ref.invalidate(userVideosProvider(user.uid)),
            ),
            if (isSelf) ...[
              _PostGrid(
                ref.watch(likedVideosProvider),
                title: 'Liked',
                empty: 'Posts you like appear here',
                onRetry: () => ref.invalidate(likedVideosProvider),
              ),
              _PostGrid(
                ref.watch(savedVideosProvider),
                title: 'Saved',
                empty: 'Save dishes you want to try',
                onRetry: () => ref.invalidate(savedVideosProvider),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final int value;

  const _Stat(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          formatCount(value),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(label, style: const TextStyle(color: Colors.white60)),
      ],
    );
  }
}

class _PostGrid extends StatelessWidget {
  final AsyncValue<List<VideoModel>> postsAsync;
  final String title;
  final String empty;
  final VoidCallback onRetry;

  const _PostGrid(
    this.postsAsync, {
    required this.title,
    required this.empty,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return postsAsync.when(
      skipLoadingOnReload: true,
      data: (posts) => posts.isEmpty
          ? EmptyState(icon: Icons.grid_on, title: empty)
          : GridView.builder(
              padding: const EdgeInsets.only(bottom: navigationBarInset),
              gridDelegate: postGridDelegate,
              itemCount: posts.length,
              itemBuilder: (_, index) =>
                  PostTile(videos: posts, index: index, title: title),
            ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => EmptyState.error(onAction: onRetry),
    );
  }
}
