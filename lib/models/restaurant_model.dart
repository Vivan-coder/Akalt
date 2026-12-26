/// A restaurant page. The document id is the owner's user id.
class RestaurantModel {
  final String id;
  final String name;
  final String cuisine;
  final String bio;
  final String imageUrl;
  final String address;
  final double latitude;
  final double longitude;
  final String priceRange; // "$", "$$" or "$$$"
  final List<String> tags;
  final int followersCount;
  final int totalOrderClicks;
  final int ratingSum;
  final int ratingCount;

  /// Direct ordering page, if the restaurant has its own.
  final String? orderLink;

  /// Keys: 'whatsapp', 'talabat', 'instagram', 'website'.
  final Map<String, String> referralLinks;
  final bool isVerified;

  /// Set by an admin when a page is sent back for changes.
  final String reviewNote;

  const RestaurantModel({
    required this.id,
    required this.name,
    required this.cuisine,
    this.bio = '',
    this.imageUrl = '',
    required this.address,
    this.latitude = 0,
    this.longitude = 0,
    this.priceRange = '\$\$',
    this.tags = const [],
    this.followersCount = 0,
    this.totalOrderClicks = 0,
    this.ratingSum = 0,
    this.ratingCount = 0,
    this.orderLink,
    this.referralLinks = const {},
    this.isVerified = false,
    this.reviewNote = '',
  });

  bool get hasLocation => latitude != 0 || longitude != 0;

  /// Average of real reviews, or null when nobody has reviewed yet.
  double? get rating => ratingCount > 0 ? ratingSum / ratingCount : null;

  String get ratingLabel => rating?.toStringAsFixed(1) ?? 'New';

  /// Everything the owner may edit. Verification, follower, rating and order
  /// counters are managed elsewhere and must not be overwritten by an edit.
  Map<String, dynamic> toEditableMap() {
    return {
      'id': id,
      'name': name,
      'cuisine': cuisine,
      'bio': bio,
      'imageUrl': imageUrl,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'priceRange': priceRange,
      'tags': tags,
      'orderLink': orderLink,
      'referralLinks': referralLinks,
    };
  }

  Map<String, dynamic> toMap() {
    return {
      ...toEditableMap(),
      'followersCount': followersCount,
      'totalOrderClicks': totalOrderClicks,
      'ratingSum': ratingSum,
      'ratingCount': ratingCount,
      'isVerified': isVerified,
      'reviewNote': reviewNote,
    };
  }

  factory RestaurantModel.fromMap(Map<String, dynamic> map) {
    return RestaurantModel(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      cuisine: map['cuisine'] ?? '',
      bio: map['bio'] ?? '',
      imageUrl: map['imageUrl'] ?? '',
      address: map['address'] ?? '',
      latitude: (map['latitude'] ?? 0).toDouble(),
      longitude: (map['longitude'] ?? 0).toDouble(),
      priceRange: map['priceRange'] ?? '\$\$',
      tags: List<String>.from(map['tags'] ?? []),
      followersCount: map['followersCount'] ?? 0,
      totalOrderClicks: map['totalOrderClicks'] ?? 0,
      ratingSum: map['ratingSum'] ?? 0,
      ratingCount: map['ratingCount'] ?? 0,
      orderLink: map['orderLink'],
      referralLinks: Map<String, String>.from(map['referralLinks'] ?? {}),
      isVerified: map['isVerified'] ?? false,
      reviewNote: map['reviewNote'] ?? '',
    );
  }
}
