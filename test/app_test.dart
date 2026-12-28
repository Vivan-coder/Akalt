import 'package:akalt/models/restaurant_model.dart';
import 'package:akalt/models/user_model.dart';
import 'package:akalt/models/video_model.dart';
import 'package:akalt/providers/analytics_provider.dart';
import 'package:akalt/providers/auth_provider.dart';
import 'package:akalt/providers/notification_provider.dart';
import 'package:akalt/providers/restaurant_provider.dart';
import 'package:akalt/providers/video_provider.dart';
import 'package:akalt/screens/auth/login_screen.dart';
import 'package:akalt/screens/auth/verification_pending_screen.dart';
import 'package:akalt/screens/business/restaurant_form_screen.dart';
import 'package:akalt/screens/explore/explore_screen.dart';
import 'package:akalt/screens/home/home_feed_screen.dart';
import 'package:akalt/screens/main_layout.dart';
import 'package:akalt/screens/profile/profile_screen.dart';
import 'package:akalt/screens/search/search_screen.dart';
import 'package:akalt/services/analytics_service.dart';
import 'package:akalt/services/video_service.dart';
import 'package:akalt/theme/app_theme.dart';
import 'package:akalt/widgets/video/video_player_widget.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FixedFeed extends HomeFeedNotifier {
  final List<VideoModel> videos;
  _FixedFeed(this.videos);

  @override
  Future<FeedState> build() async => FeedState(videos);
}

final _post = VideoModel(
  id: 'p1',
  mediaType: 'photo',
  restaurantId: 'cafe',
  restaurantName: 'Karak Corner',
  dishName: 'Karak and chapati',
  userId: 'cafe',
  username: 'Karak Corner',
  likes: 1500,
  price: 0.7,
  offerText: 'Free refill',
  createdAt: DateTime(2026),
);

const _restaurant = RestaurantModel(
  id: 'cafe',
  name: 'Karak Corner',
  cuisine: 'Cafe',
  address: 'Adliya',
  isVerified: true,
  referralLinks: {'whatsapp': '33000000'},
);

Future<FakeFirebaseFirestore> _pumpApp(
  WidgetTester tester, {
  UserModel? user,
  RestaurantModel? business,
  List<VideoModel> videos = const [],
  bool isDeleted = false,
}) async {
  tester.view.physicalSize = const Size(1080, 2280);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  final db = FakeFirebaseFirestore();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        userDetailsProvider.overrideWith((ref) => Stream.value(user)),
        currentBusinessProvider.overrideWith((ref) => Stream.value(business)),
        notificationRegistrationProvider.overrideWithValue(null),
        homeFeedProvider.overrideWith(() => _FixedFeed(videos)),
        restaurantsProvider.overrideWith((ref) => Stream.value([_restaurant])),
        restaurantByIdProvider.overrideWith(
          (ref, id) => Stream.value(_restaurant),
        ),
        videoByIdProvider.overrideWith(
          (ref, id) => Stream.value(isDeleted ? null : _post),
        ),
        recentVideosProvider.overrideWith((ref) async => videos),
        videoServiceProvider.overrideWithValue(VideoService(firestore: db)),
        analyticsServiceProvider.overrideWithValue(
          AnalyticsService(firestore: db),
        ),
      ],
      child: MaterialApp(theme: AppTheme.darkTheme, home: const MainLayout()),
    ),
  );
  // Each layer of providers starts listening a frame after the one above it.
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  return db;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('guests can move between all tabs', (tester) async {
    await _pumpApp(tester);
    expect(find.byType(HomeFeedScreen), findsOneWidget);
    expect(find.text('Nothing here yet'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.map_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(ExploreScreen), findsOneWidget);
    expect(find.text('Karak Corner'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(SearchScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('You are browsing as a guest'), findsOneWidget);
  });

  testWidgets('a post shows what someone needs to order', (tester) async {
    await _pumpApp(tester, videos: [_post]);
    expect(find.text('Karak Corner'), findsOneWidget);
    expect(find.text('Karak and chapati'), findsOneWidget);
    expect(find.text('0.700 BHD'), findsOneWidget);
    expect(find.text('Free refill'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('1.5K'), findsOneWidget);
  });

  testWidgets('a slow, short drag is enough to reach the next post', (
    tester,
  ) async {
    final second = VideoModel.fromMap({..._post.toMap(), 'id': 'p2'});
    await _pumpApp(tester, videos: [_post, second]);
    bool isActive(String id) =>
        tester.widget<VideoPlayerWidget>(find.byKey(ValueKey(id))).isActive;
    Future<void> drag(double dy) async {
      final feed = tester.getCenter(find.byType(PageView).first);
      await tester.timedDragFrom(
        feed,
        Offset(0, dy),
        const Duration(seconds: 6),
      );
      await tester.pumpAndSettle();
    }

    await drag(-60);
    expect(isActive('p1'), isTrue);
    await drag(-220);
    expect(isActive('p2'), isTrue);
    await drag(220);
    expect(isActive('p1'), isTrue);
  });

  testWidgets('a double tap likes the post', (tester) async {
    const user = UserModel(uid: 'ali', username: 'ali');
    final db = await _pumpApp(tester, user: user, videos: [_post]);
    await db.doc('users/ali').set(user.toMap());
    await db.doc('videos/p1').set(_post.toMap());

    final post = tester.getCenter(find.byType(VideoPlayerWidget));
    await tester.tapAt(post);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(post);
    await tester.pumpAndSettle();

    final saved = await db.doc('videos/p1').get();
    expect(saved.data()!['likes'], _post.likes + 1);
  });

  testWidgets('a deleted post disappears from an open feed', (tester) async {
    await _pumpApp(tester, videos: [_post], isDeleted: true);
    expect(find.text('This post is no longer available'), findsOneWidget);
    expect(find.text('Karak and chapati'), findsNothing);
  });

  testWidgets('guests are asked to log in before liking or posting', (
    tester,
  ) async {
    await _pumpApp(tester, videos: [_post]);
    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pump();
    expect(find.text('Log in to like posts'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Log in to post'), findsOneWidget);
  });

  testWidgets('the feed keeps its place but pauses behind other tabs', (
    tester,
  ) async {
    final second = VideoModel.fromMap({..._post.toMap(), 'id': 'p2'});
    await _pumpApp(tester, videos: [_post, second]);
    await tester.fling(
      find.byType(PageView).first,
      const Offset(0, -500),
      2000,
    );
    await tester.pumpAndSettle();
    bool isPlaying(String id) {
      final finder = find.byKey(ValueKey(id), skipOffstage: false);
      return tester.widget<VideoPlayerWidget>(finder).isActive &&
          TickerMode.of(tester.element(finder));
    }

    expect(isPlaying('p2'), isTrue);
    await tester.tap(find.byIcon(Icons.map_rounded));
    await tester.pumpAndSettle();
    expect(isPlaying('p2'), isFalse);
    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pumpAndSettle();
    expect(isPlaying('p2'), isTrue);
  });

  testWidgets('searching finds dishes and restaurants', (tester) async {
    await _pumpApp(tester, videos: [_post]);
    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'chapati');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Posts'), findsOneWidget);
    expect(find.text('Karak Corner'), findsNothing);

    await tester.enterText(find.byType(TextField), 'adliya');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Karak Corner'), findsOneWidget);
  });

  group('restaurant accounts', () {
    const owner = UserModel(uid: 'cafe', username: 'Cafe', role: 'business');

    testWidgets('first set up a page', (tester) async {
      await _pumpApp(tester, user: owner);
      expect(find.byType(RestaurantFormScreen), findsOneWidget);
    });

    testWidgets('then wait for approval, and see what to fix', (tester) async {
      await _pumpApp(
        tester,
        user: owner,
        business: const RestaurantModel(
          id: 'cafe',
          name: 'Cafe',
          cuisine: 'Cafe',
          address: 'Adliya',
          reviewNote: 'Add a phone number',
        ),
      );
      expect(find.byType(VerificationPendingScreen), findsOneWidget);
      expect(find.text('Add a phone number'), findsOneWidget);
    });

    testWidgets('then get the full app', (tester) async {
      await _pumpApp(tester, user: owner, business: _restaurant);
      expect(find.byType(HomeFeedScreen), findsOneWidget);
    });
  });

  testWidgets('login checks the form before calling Firebase', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginScreen())),
    );
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
  });
}
