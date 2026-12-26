import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/restaurant_provider.dart';
import '../theme/app_theme.dart';
import '../utils/session.dart';
import '../widgets/common.dart';
import 'auth/verification_pending_screen.dart';
import 'business/restaurant_form_screen.dart';
import 'explore/explore_screen.dart';
import 'home/home_feed_screen.dart';
import 'profile/business_profile_screen.dart';
import 'profile/profile_screen.dart';
import 'search/search_screen.dart';
import 'upload/upload_screen.dart';

/// Height the floating navigation bar covers at the bottom of the screen.
const double navigationBarInset = 88;

class MainLayout extends ConsumerStatefulWidget {
  const MainLayout({super.key});

  @override
  ConsumerState<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends ConsumerState<MainLayout> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    ref.watch(notificationRegistrationProvider);

    return ref
        .watch(userDetailsProvider)
        .when(
          skipLoadingOnReload: true,
          data: (user) {
            if (user == null && ref.watch(currentUserIdProvider) != null) {
              return _buildMissingProfile();
            }
            return (user?.isBusiness ?? false)
                ? _buildForBusiness()
                : _buildTabs(user);
          },
          loading: _buildLoading,
          error: (_, _) => _buildError(userDetailsProvider),
        );
  }

  /// Restaurants set up a page and get verified before they can post.
  Widget _buildForBusiness() {
    return ref
        .watch(currentBusinessProvider)
        .when(
          skipLoadingOnReload: true,
          data: (restaurant) {
            if (restaurant == null) return const RestaurantFormScreen();
            if (!restaurant.isVerified) {
              return VerificationPendingScreen(restaurant: restaurant);
            }
            return _buildTabs(ref.watch(userDetailsProvider).value);
          },
          loading: _buildLoading,
          error: (_, _) => _buildError(currentBusinessProvider),
        );
  }

  /// Signed in, but the profile is gone or never got saved. Logging in again
  /// creates a new one.
  Widget _buildMissingProfile() => Scaffold(
    body: EmptyState(
      icon: Icons.person_off_outlined,
      title: 'We could not find your profile',
      message: 'Check your connection, or log in again to fix this.',
      actionLabel: 'Log in again',
      onAction: () => logOut(context, ref),
    ),
  );

  Widget _buildLoading() =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));

  Widget _buildError(StreamProvider<Object?> provider) => Scaffold(
    body: EmptyState.error(onAction: () => ref.invalidate(provider)),
  );

  void _createPost() {
    if (requireUser(context, ref, 'post') == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UploadScreen()),
    );
  }

  Widget _buildTabs(UserModel? user) {
    final screens = [
      const ExploreScreen(),
      const SearchScreen(),
      (user?.isBusiness ?? false)
          ? const BusinessProfileScreen()
          : const ProfileScreen(),
    ];

    Widget tab(int index, IconData icon, String label) => IconButton(
      tooltip: label,
      isSelected: _currentIndex == index,
      icon: Icon(icon),
      color: Colors.grey,
      selectedIcon: Icon(icon, color: AppTheme.primaryColor, size: 28),
      onPressed: () {
        HapticFeedback.lightImpact();
        setState(() => _currentIndex = index);
      },
    );

    return Scaffold(
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // The feed stays alive so you return to the same post. Turning its
          // tickers off pauses the video.
          TickerMode(
            enabled: _currentIndex == 0,
            child: Offstage(
              offstage: _currentIndex != 0,
              child: const HomeFeedScreen(),
            ),
          ),
          if (_currentIndex != 0) screens[_currentIndex - 1],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Center(
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            height: 64,
            margin: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceColor.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(32),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black54,
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                tab(0, Icons.home_rounded, 'Home'),
                tab(1, Icons.map_rounded, 'Explore'),
                IconButton.filled(
                  tooltip: 'New post',
                  onPressed: _createPost,
                  style: IconButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add),
                ),
                tab(2, Icons.search_rounded, 'Search'),
                tab(3, Icons.person_rounded, 'Profile'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
