import 'date_parsing.dart';

/// A post in the feed: one video, or a set of photos. Stored in the `videos`
/// collection (posts were video-only at first, hence the name).
class VideoModel {
  final String id;
  final String mediaType; // 'video' or 'photo'
  final String videoUrl;
  final List<String> imageUrls;
  final String thumbnailUrl;

  /// Empty when a user tagged a place that has no Akalt page yet.
  final String restaurantId;
  final String restaurantName;
  final String dishName;
  final String userId;
  final String username;
  final int likes;
  final int comments;
  final int shares;
  final int saves;
  final int orderClicks;
  final int views;
  final int watchSeconds;
  final List<String> tags;
  final DateTime createdAt;
  final double price;

  /// Promotion text such as "2 for 1 until Friday". Restaurants only.
  final String offerText;
  final DateTime? offerEndsAt;

  const VideoModel({
    required this.id,
    this.mediaType = 'video',
    this.videoUrl = '',
    this.imageUrls = const [],
    this.thumbnailUrl = '',
    required this.restaurantId,
    required this.restaurantName,
    required this.dishName,
    required this.userId,
    required this.username,
    this.likes = 0,
    this.comments = 0,
    this.shares = 0,
    this.saves = 0,
    this.orderClicks = 0,
    this.views = 0,
    this.watchSeconds = 0,
    this.tags = const [],
    required this.createdAt,
    this.price = 0,
    this.offerText = '',
    this.offerEndsAt,
  });

  bool get isPhoto => mediaType == 'photo';

  /// Posted by the restaurant itself rather than by a customer.
  bool get isOfficial => restaurantId.isNotEmpty && restaurantId == userId;

  String get coverUrl => thumbnailUrl.isNotEmpty
      ? thumbnailUrl
      : (imageUrls.isNotEmpty ? imageUrls.first : '');

  double get averageWatchSeconds => views > 0 ? watchSeconds / views : 0;

  bool hasActiveOffer([DateTime? now]) {
    if (offerText.isEmpty) return false;
    final endsAt = offerEndsAt;
    return endsAt == null || endsAt.isAfter(now ?? DateTime.now());
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'mediaType': mediaType,
      'videoUrl': videoUrl,
      'imageUrls': imageUrls,
      'thumbnailUrl': thumbnailUrl,
      'restaurantId': restaurantId,
      'restaurantName': restaurantName,
      'dishName': dishName,
      'userId': userId,
      'username': username,
      'likes': likes,
      'comments': comments,
      'shares': shares,
      'saves': saves,
      'orderClicks': orderClicks,
      'views': views,
      'watchSeconds': watchSeconds,
      'tags': tags,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'price': price,
      'offerText': offerText,
      'offerEndsAt': offerEndsAt?.toUtc().toIso8601String(),
    };
  }

  factory VideoModel.fromMap(Map<String, dynamic> map) {
    return VideoModel(
      id: map['id'] ?? '',
      mediaType: map['mediaType'] ?? 'video',
      videoUrl: map['videoUrl'] ?? '',
      imageUrls: List<String>.from(map['imageUrls'] ?? []),
      thumbnailUrl: map['thumbnailUrl'] ?? '',
      restaurantId: map['restaurantId'] ?? '',
      restaurantName: map['restaurantName'] ?? '',
      dishName: map['dishName'] ?? '',
      userId: map['userId'] ?? '',
      username: map['username'] ?? '',
      likes: map['likes'] ?? 0,
      comments: map['comments'] ?? 0,
      shares: map['shares'] ?? 0,
      saves: map['saves'] ?? 0,
      orderClicks: map['orderClicks'] ?? 0,
      views: map['views'] ?? 0,
      watchSeconds: map['watchSeconds'] ?? 0,
      tags: List<String>.from(map['tags'] ?? []),
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
      price: (map['price'] ?? 0).toDouble(),
      offerText: map['offerText'] ?? '',
      offerEndsAt: parseDate(map['offerEndsAt']),
    );
  }
}
