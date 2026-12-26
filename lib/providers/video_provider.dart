import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/comment_model.dart';
import '../models/report_model.dart';
import '../models/user_model.dart';
import '../models/video_model.dart';
import '../services/recommendation_service.dart';
import '../services/video_service.dart';
import 'auth_provider.dart';
import 'restaurant_provider.dart';

final videoServiceProvider = Provider<VideoService>((ref) => VideoService());

final recommendationServiceProvider = Provider<RecommendationService>((ref) {
  return RecommendationService();
});

class FeedState {
  final List<VideoModel> videos;
  final bool hasMore;

  const FeedState(this.videos, {this.hasMore = false});
}

/// The "For You" feed. The order is fixed once a page has loaded, so posts
/// don't jump around while someone is watching; live counts come from
/// [videoByIdProvider] instead.
class HomeFeedNotifier extends AsyncNotifier<FeedState> {
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _isLoadingMore = false;

  @override
  Future<FeedState> build() async {
    ref.watch(currentUserIdProvider);
    // Keeps these alive without rebuilding the feed whenever they change.
    ref.listen(userDetailsProvider, (_, _) {});
    ref.listen(restaurantsProvider, (_, _) {});
    _cursor = null;
    _isLoadingMore = false;

    final page = await ref.watch(videoServiceProvider).fetchPage();
    _cursor = page.cursor;
    return FeedState(await _rank(page.videos), hasMore: page.hasMore);
  }

  Future<List<VideoModel>> _rank(List<VideoModel> videos) async {
    // Personal signals improve the order, but the feed works without them.
    Future<T?> optional<T>(Future<T> future) async {
      try {
        return await future.timeout(const Duration(seconds: 4));
      } catch (e) {
        debugPrint('Ranking without a signal: $e');
        return null;
      }
    }

    final user = await optional(ref.read(userDetailsProvider.future));
    final restaurants = await optional(ref.read(restaurantsProvider.future));
    return ref
        .read(recommendationServiceProvider)
        .getRecommendedVideos(
          videos: videos,
          user: user,
          restaurants: restaurants ?? const [],
          // Only if the user already shared it, e.g. on the Explore tab.
          location: ref.exists(userLocationProvider)
              ? ref.read(userLocationProvider).value
              : null,
        );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (_isLoadingMore || current == null || !current.hasMore) return;
    _isLoadingMore = true;
    try {
      final page = await ref.read(videoServiceProvider).fetchPage(_cursor);
      final ranked = await _rank(page.videos);
      if (!ref.mounted) return;
      _cursor = page.cursor;
      state = AsyncData(
        FeedState([...current.videos, ...ranked], hasMore: page.hasMore),
      );
    } catch (e) {
      debugPrint('Could not load more posts: $e');
    } finally {
      _isLoadingMore = false;
    }
  }
}

final homeFeedProvider = AsyncNotifierProvider<HomeFeedNotifier, FeedState>(
  HomeFeedNotifier.new,
);

final followingFeedProvider = FutureProvider.autoDispose<List<VideoModel>>((
  ref,
) async {
  // Reload when an account is followed or unfollowed, not on every like.
  final followingKey = ref.watch(
    userDetailsProvider.select((u) => u.value?.following.join(',') ?? ''),
  );
  if (followingKey.isEmpty) return const [];
  return ref
      .watch(videoServiceProvider)
      .fetchByAccounts(followingKey.split(','));
});

/// Recent posts, used by search.
final recentVideosProvider = FutureProvider.autoDispose<List<VideoModel>>((
  ref,
) async {
  return (await ref.watch(videoServiceProvider).fetchPage()).videos;
});

final videoByIdProvider = StreamProvider.autoDispose
    .family<VideoModel?, String>((ref, id) {
      return ref.watch(videoServiceProvider).streamById(id);
    });

final userVideosProvider = StreamProvider.autoDispose
    .family<List<VideoModel>, String>((ref, userId) {
      return ref.watch(videoServiceProvider).streamByUser(userId);
    });

final restaurantVideosProvider = StreamProvider.autoDispose
    .family<List<VideoModel>, String>((ref, restaurantId) {
      return ref.watch(videoServiceProvider).streamByRestaurant(restaurantId);
    });

/// Posts from one of the id lists on the user's profile: newest first, up to
/// 60.
FutureProvider<List<VideoModel>> _postsFromProfile(
  List<String> Function(UserModel user) pick,
) {
  return FutureProvider.autoDispose<List<VideoModel>>((ref) async {
    final ids = ref.watch(
      userDetailsProvider.select((details) {
        final user = details.value;
        return user == null ? '' : pick(user).reversed.take(60).join(',');
      }),
    );
    if (ids.isEmpty) return const [];
    return ref.watch(videoServiceProvider).fetchByIds(ids.split(','));
  });
}

final likedVideosProvider = _postsFromProfile((user) => user.likedVideos);
final savedVideosProvider = _postsFromProfile((user) => user.savedVideos);

final commentsProvider = StreamProvider.autoDispose
    .family<List<CommentModel>, String>((ref, videoId) {
      return ref.watch(videoServiceProvider).getComments(videoId);
    });

final reportsProvider = StreamProvider.autoDispose<List<ReportModel>>((ref) {
  return ref.watch(videoServiceProvider).streamReports();
});

/// Sound is shared by every post, like in other video apps. Browsers refuse
/// to autoplay with sound, so the web starts muted.
class MuteNotifier extends Notifier<bool> {
  @override
  bool build() => kIsWeb;

  void toggle() => state = !state;
}

final isMutedProvider = NotifierProvider<MuteNotifier, bool>(MuteNotifier.new);
