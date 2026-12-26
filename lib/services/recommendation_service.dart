import 'dart:math';
import 'package:latlong2/latlong.dart';
import '../models/restaurant_model.dart';
import '../models/user_model.dart';
import '../models/video_model.dart';
import 'location_service.dart';

/// Ranks the feed on the device. Scores are worked out when the feed is
/// shown, so old posts keep fading and nobody can write themselves a score.
class RecommendationService {
  double calculateFeedScore({
    required VideoModel video,
    UserModel? user,
    RestaurantModel? restaurant,
    LatLng? location,
    DateTime? now,
  }) {
    // Engagement, weighted by how much intent each action shows. The log
    // keeps one viral post from burying everything else.
    final engagement =
        video.likes * 2 +
        video.shares * 3 +
        video.comments * 4 +
        video.saves * 5 +
        video.orderClicks * 10;
    var score = 20 * log(1 + max(0, engagement)) / ln10;

    // Watch time: up to 15 points for holding attention for 30 seconds.
    score += min(video.averageWatchSeconds, 30) / 2;

    if (video.hasActiveOffer(now)) score += 5;
    if (restaurant != null && restaurant.isVerified && video.isOfficial) {
      score += 5;
    }

    if (user != null) {
      final matches = video.tags.where(user.favoriteTags.contains).length;
      score += min(matches, 3) * 8;
      if (user.following.contains(video.restaurantId) ||
          user.following.contains(video.userId)) {
        score += 20;
      }
    }

    if (location != null && restaurant != null && restaurant.hasLocation) {
      final km = distanceInKm(
        location,
        LatLng(restaurant.latitude, restaurant.longitude),
      );
      score += max(0, 15 - km);
    }

    // New posts start 40 points up and lose half of that every 24 hours.
    final hours = max(
      0,
      (now ?? DateTime.now()).difference(video.createdAt).inHours,
    );
    return score + 40 * pow(0.5, hours / 24);
  }

  List<VideoModel> getRecommendedVideos({
    required List<VideoModel> videos,
    UserModel? user,
    List<RestaurantModel> restaurants = const [],
    LatLng? location,
    DateTime? now,
  }) {
    final byId = {for (final r in restaurants) r.id: r};
    final scored = [
      for (final video in videos)
        (
          video,
          calculateFeedScore(
            video: video,
            user: user,
            restaurant: byId[video.restaurantId],
            location: location,
            now: now,
          ),
        ),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return _spreadOut([for (final (video, _) in scored) video]);
  }

  /// Avoids two posts in a row about the same place, moving the next best
  /// post up instead. Leaves the order alone when nothing else is left.
  List<VideoModel> _spreadOut(List<VideoModel> ranked) {
    String placeOf(VideoModel video) =>
        video.restaurantId.isEmpty ? video.restaurantName : video.restaurantId;
    final waiting = [...ranked];
    final result = <VideoModel>[];
    while (waiting.isNotEmpty) {
      final next = result.isEmpty
          ? 0
          : waiting.indexWhere((v) => placeOf(v) != placeOf(result.last));
      result.add(waiting.removeAt(max(0, next)));
    }
    return result;
  }
}
