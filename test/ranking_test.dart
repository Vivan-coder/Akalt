import 'package:akalt/models/restaurant_model.dart';
import 'package:akalt/models/user_model.dart';
import 'package:akalt/models/video_model.dart';
import 'package:akalt/services/recommendation_service.dart';
import 'package:akalt/services/search_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

final _now = DateTime(2026, 6, 1, 12);

VideoModel _post(
  String id, {
  int hoursOld = 100,
  int likes = 0,
  int orderClicks = 0,
  List<String> tags = const [],
  String restaurantId = '',
  String offer = '',
  DateTime? offerEndsAt,
}) => VideoModel(
  id: id,
  restaurantId: restaurantId,
  restaurantName: 'Pearl Grill',
  dishName: 'Chicken machboos',
  userId: 'author',
  username: 'author',
  likes: likes,
  orderClicks: orderClicks,
  tags: tags,
  offerText: offer,
  offerEndsAt: offerEndsAt,
  createdAt: _now.subtract(Duration(hours: hoursOld)),
);

RestaurantModel _restaurant(String id, double latitude) => RestaurantModel(
  id: id,
  name: 'Pearl Grill',
  cuisine: 'Bahraini',
  address: 'Muharraq',
  latitude: latitude,
  longitude: 50.55,
  tags: const ['seafood'],
);

void main() {
  final service = RecommendationService();

  List<String> rank(
    List<VideoModel> videos, {
    UserModel? user,
    List<RestaurantModel> restaurants = const [],
    LatLng? location,
  }) => service
      .getRecommendedVideos(
        videos: videos,
        user: user,
        restaurants: restaurants,
        location: location,
        now: _now,
      )
      .map((v) => v.id)
      .toList();

  test('new posts get a boost that fades', () {
    expect(rank([_post('old'), _post('new', hoursOld: 1)]), ['new', 'old']);
    expect(rank([_post('new', hoursOld: 1), _post('hit', likes: 5000)]), [
      'hit',
      'new',
    ]);
  });

  test('order clicks count for more than likes', () {
    expect(
      rank([_post('liked', likes: 20), _post('ordered', orderClicks: 20)]),
      ['ordered', 'liked'],
    );
  });

  test('tastes and follows make the feed personal', () {
    const user = UserModel(
      uid: 'u',
      username: 'u',
      favoriteTags: ['spicy'],
      following: ['r1'],
    );
    expect(
      rank([
        _post('plain'),
        _post('tagged', tags: ['spicy']),
        _post('followed', restaurantId: 'r1'),
      ], user: user),
      ['followed', 'tagged', 'plain'],
    );
  });

  test('nearby restaurants rank higher when the location is known', () {
    expect(
      rank(
        [
          _post('far', restaurantId: 'far'),
          _post('near', restaurantId: 'near'),
        ],
        restaurants: [_restaurant('far', 25.9), _restaurant('near', 26.2)],
        location: const LatLng(26.2, 50.55),
      ),
      ['near', 'far'],
    );
  });

  test('the same place does not appear twice in a row', () {
    expect(
      rank([
        _post('a1', likes: 900, restaurantId: 'a'),
        _post('a2', likes: 800, restaurantId: 'a'),
        _post('a3', likes: 700, restaurantId: 'a'),
        _post('b1', likes: 10, restaurantId: 'b'),
      ]),
      ['a1', 'b1', 'a2', 'a3'],
    );
  });

  test('offers expire', () {
    final ended = _post(
      'a',
      offer: '2 for 1',
      offerEndsAt: _now.subtract(const Duration(days: 1)),
    );
    final running = _post(
      'b',
      offer: '2 for 1',
      offerEndsAt: _now.add(const Duration(days: 1)),
    );
    expect(ended.hasActiveOffer(_now), isFalse);
    expect(running.hasActiveOffer(_now), isTrue);
    expect(_post('c', offer: 'Always').hasActiveOffer(_now), isTrue);
    expect(_post('d').hasActiveOffer(_now), isFalse);
  });

  test('search matches every word across dish, place and tags', () {
    final search = SearchService();
    final posts = [
      _post('a', tags: ['rice']),
    ];
    expect(search.posts('MACHBOOS pearl', posts), hasLength(1));
    expect(search.posts('#rice', posts), hasLength(1));
    expect(search.posts('machboos sushi', posts), isEmpty);
    expect(
      search.restaurants('seafood muharraq', [_restaurant('r', 26)]),
      hasLength(1),
    );
  });
}
