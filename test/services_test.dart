import 'package:akalt/models/restaurant_model.dart';
import 'package:akalt/models/review_model.dart';
import 'package:akalt/models/user_model.dart';
import 'package:akalt/models/video_model.dart';
import 'package:akalt/services/analytics_service.dart';
import 'package:akalt/services/restaurant_service.dart';
import 'package:akalt/services/user_service.dart';
import 'package:akalt/services/video_service.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late VideoModel post;

  Future<Map<String, dynamic>> read(String path) async =>
      (await db.doc(path).get()).data()!;

  setUp(() async {
    db = FakeFirebaseFirestore();
    post = VideoModel(
      id: 'p1',
      restaurantId: 'cafe',
      restaurantName: 'Cafe',
      dishName: 'Karak',
      userId: 'cafe',
      username: 'Cafe',
      tags: const ['karak'],
      createdAt: DateTime.utc(2026),
    );
    await db.doc('videos/p1').set(post.toMap());
    await db
        .doc('users/ali')
        .set(const UserModel(uid: 'ali', username: 'ali').toMap());
    await db
        .doc('users/sara')
        .set(const UserModel(uid: 'sara', username: 'sara').toMap());
    await db
        .doc('restaurants/cafe')
        .set(
          const RestaurantModel(
            id: 'cafe',
            name: 'Cafe',
            cuisine: 'Cafe',
            address: 'Adliya',
            isVerified: true,
          ).toMap(),
        );
  });

  test('models survive a round trip', () {
    final copy = VideoModel.fromMap(post.toMap());
    expect(copy.toMap(), post.toMap());
    expect(copy.isOfficial, isTrue);
    // Posts written by the first version of the app.
    final legacy = VideoModel.fromMap({
      'id': 'old',
      'createdAt': '2025-11-05T10:00:00.000',
      'videoUrl': 'https://example.com/a.mp4',
    });
    expect(legacy.isPhoto, isFalse);
    expect(legacy.createdAt.year, 2025);
  });

  test('liking twice returns to where it started', () async {
    final videos = VideoService(firestore: db);
    expect(await videos.toggleLike(post, 'ali'), isTrue);
    expect((await read('videos/p1'))['likes'], 1);
    expect((await read('users/ali'))['likedVideos'], ['p1']);
    expect((await read('users/ali'))['favoriteTags'], ['karak']);

    expect(await videos.toggleLike(post, 'ali'), isFalse);
    expect((await read('videos/p1'))['likes'], 0);
    expect((await read('users/ali'))['likedVideos'], isEmpty);
  });

  test('saving twice returns to where it started', () async {
    final videos = VideoService(firestore: db);
    expect(await videos.toggleSave(post, 'ali'), isTrue);
    expect((await read('videos/p1'))['saves'], 1);
    expect(await videos.toggleSave(post, 'ali'), isFalse);
    expect((await read('videos/p1'))['saves'], 0);
    expect((await read('users/ali'))['savedVideos'], isEmpty);
  });

  test('comments keep the count in step', () async {
    final videos = VideoService(firestore: db);
    await videos.addComment(
      videoId: 'p1',
      text: 'Nice',
      userId: 'ali',
      username: 'ali',
    );
    final comments = await videos.getComments('p1').first;
    expect(comments.single.text, 'Nice');
    expect((await read('videos/p1'))['comments'], 1);
    await videos.deleteComment('p1', comments.single.id);
    expect((await read('videos/p1'))['comments'], 0);
  });

  test('an order click counts for the post and the restaurant', () async {
    await VideoService(firestore: db).recordOrderClick(post);
    expect((await read('videos/p1'))['orderClicks'], 1);
    expect((await read('restaurants/cafe'))['totalOrderClicks'], 1);
  });

  test('following a restaurant without a profile still works', () async {
    // The first version wrote to users/{restaurantId}, which may not exist.
    final users = UserService(firestore: db);
    await users.toggleFollow('ali', 'cafe', isRestaurant: true);
    expect((await read('users/ali'))['following'], ['cafe']);
    expect((await read('restaurants/cafe'))['followersCount'], 1);
    await users.toggleFollow('ali', 'cafe', isRestaurant: true);
    expect((await read('restaurants/cafe'))['followersCount'], 0);
  });

  test('following a person updates both profiles, never yourself', () async {
    final users = UserService(firestore: db);
    await users.toggleFollow('ali', 'sara', isRestaurant: false);
    expect((await read('users/sara'))['followers'], ['ali']);
    await users.toggleFollow('ali', 'ali', isRestaurant: false);
    expect((await read('users/ali'))['following'], ['sara']);
  });

  test('the following feed has no duplicates, newest first', () async {
    await db.doc('videos/p2').set({
      ...post.toMap(),
      'id': 'p2',
      'userId': 'sara',
      'createdAt': DateTime.utc(2026, 2).toIso8601String(),
    });
    final feed = await VideoService(
      firestore: db,
    ).fetchByAccounts(['cafe', 'sara']);
    expect(feed.map((v) => v.id), ['p2', 'p1']);
  });

  test('editing a review replaces the old rating', () async {
    final restaurants = RestaurantService(firestore: db);
    ReviewModel review(int rating) => ReviewModel(
      userId: 'ali',
      username: 'ali',
      rating: rating,
      createdAt: DateTime.utc(2026),
    );
    Future<RestaurantModel> page() async =>
        RestaurantModel.fromMap(await read('restaurants/cafe'));

    expect((await page()).rating, isNull);
    await restaurants.saveReview('cafe', review(5));
    await restaurants.saveReview('cafe', review(2));
    expect((await page()).rating, 2);
    expect((await page()).ratingCount, 1);
    await restaurants.deleteReview('cafe', 'ali');
    expect((await page()).rating, isNull);
  });

  test('editing a page keeps its counters and verification', () async {
    await db.doc('restaurants/cafe').update({'followersCount': 12});
    await RestaurantService(firestore: db).save(
      const RestaurantModel(
        id: 'cafe',
        name: 'Cafe Two',
        cuisine: 'Cafe',
        address: 'Seef',
      ),
      isNew: false,
    );
    final page = await read('restaurants/cafe');
    expect(page['name'], 'Cafe Two');
    expect(page['followersCount'], 12);
    expect(page['isVerified'], isTrue);
  });

  test('statistics are grouped by Bahrain day and hour', () async {
    // 22:30 UTC is already 01:30 the next day in Bahrain.
    final analytics = AnalyticsService(
      firestore: db,
      clock: () => DateTime.utc(2026, 3, 1, 22, 30),
    );
    await analytics.record('cafe', AnalyticsEvent.view);
    await analytics.record('cafe', AnalyticsEvent.view);
    await analytics.record('cafe', AnalyticsEvent.orderClick);
    await analytics.record('', AnalyticsEvent.view); // Place not on Akalt.

    final week = await analytics.fetch('cafe', 7);
    expect(week.days, hasLength(7));
    expect(week.days.last.date, DateTime.utc(2026, 3, 2));
    expect(week.days.last.views, 2);
    expect(week.views, 2);
    expect(week.orderClicks, 1);
    expect(week.days.last.hours, {1: 3});
    expect(week.peakHour, anyOf(0, 1));
  });
}
