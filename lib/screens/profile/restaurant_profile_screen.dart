import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../models/menu_item_model.dart';
import '../../models/restaurant_model.dart';
import '../../models/review_model.dart';
import '../../providers/analytics_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/video_provider.dart';
import '../../services/analytics_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/session.dart';
import '../../widgets/akalt_map.dart';
import '../../widgets/common.dart';
import '../../widgets/follow_button.dart';
import '../../widgets/order_buttons.dart';

/// A restaurant's public page: posts, menu and reviews.
class RestaurantProfileScreen extends ConsumerStatefulWidget {
  final String restaurantId;

  const RestaurantProfileScreen({super.key, required this.restaurantId});

  @override
  ConsumerState<RestaurantProfileScreen> createState() =>
      _RestaurantProfileScreenState();
}

class _RestaurantProfileScreenState
    extends ConsumerState<RestaurantProfileScreen> {
  @override
  void initState() {
    super.initState();
    final userId = ref.read(currentUserIdProvider);
    if (userId != null && userId != widget.restaurantId) {
      ref
          .read(analyticsServiceProvider)
          .record(widget.restaurantId, AnalyticsEvent.profileVisit);
    }
  }

  @override
  Widget build(BuildContext context) {
    final restaurantAsync = ref.watch(
      restaurantByIdProvider(widget.restaurantId),
    );
    return restaurantAsync.when(
      data: (restaurant) => restaurant == null
          ? Scaffold(
              appBar: AppBar(),
              body: const EmptyState(
                icon: Icons.storefront_outlined,
                title: 'This restaurant is no longer on Akalt',
              ),
            )
          : _buildPage(restaurant),
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(),
        body: EmptyState.error(
          onAction: () =>
              ref.invalidate(restaurantByIdProvider(widget.restaurantId)),
        ),
      ),
    );
  }

  Widget _buildPage(RestaurantModel restaurant) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (_, _) => [
            SliverAppBar(
              expandedHeight: 220,
              pinned: true,
              backgroundColor: AppTheme.backgroundColor,
              flexibleSpace: _Cover(restaurant: restaurant),
            ),
            SliverToBoxAdapter(child: _Header(restaurant: restaurant)),
            const PinnedHeaderSliver(
              child: ColoredBox(
                color: AppTheme.backgroundColor,
                child: TabBar(
                  indicatorColor: AppTheme.primaryColor,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white60,
                  tabs: [
                    Tab(text: 'Posts'),
                    Tab(text: 'Menu'),
                    Tab(text: 'Reviews'),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            children: [
              _PostsTab(restaurant: restaurant),
              _MenuTab(restaurantId: restaurant.id),
              _ReviewsTab(restaurant: restaurant),
            ],
          ),
        ),
      ),
    );
  }
}

/// The cover photo, which shrinks to the restaurant's name when scrolled.
class _Cover extends StatelessWidget {
  final RestaurantModel restaurant;

  const _Cover({required this.restaurant});

  @override
  Widget build(BuildContext context) {
    final collapsedHeight = kToolbarHeight + MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, constraints) => FlexibleSpaceBar(
        centerTitle: true,
        title: constraints.maxHeight < collapsedHeight + 20
            ? Text(restaurant.name)
            : null,
        background: Stack(
          fit: StackFit.expand,
          children: [
            NetworkPicture(url: restaurant.imageUrl),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black54, Colors.transparent],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  final RestaurantModel restaurant;

  const _Header({required this.restaurant});

  void _showMap(BuildContext context) {
    final point = LatLng(restaurant.latitude, restaurant.longitude);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(restaurant.name)),
          body: AkaltMap(
            center: point,
            zoom: 15,
            markers: [
              Marker(
                point: point,
                width: 48,
                height: 48,
                alignment: Alignment.topCenter,
                child: const Icon(
                  Icons.location_on,
                  color: AppTheme.primaryColor,
                  size: 48,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = ref.watch(currentUserIdProvider) == restaurant.id;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        restaurant.name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (restaurant.isVerified) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.verified,
                        color: AppTheme.primaryColor,
                        size: 18,
                      ),
                    ],
                  ],
                ),
              ),
              if (!isOwner)
                FollowButton(targetId: restaurant.id, isRestaurant: true),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${restaurant.cuisine} • ${restaurant.priceRange}',
            style: const TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.star, color: Colors.amber, size: 18),
              const SizedBox(width: 4),
              Text(
                restaurant.ratingCount == 0
                    ? 'No reviews yet'
                    : '${restaurant.ratingLabel} '
                          '(${formatCount(restaurant.ratingCount)})',
              ),
              const SizedBox(width: 16),
              Text(
                '${formatCount(restaurant.followersCount)} '
                '${restaurant.followersCount == 1 ? 'follower' : 'followers'}',
              ),
            ],
          ),
          if (restaurant.bio.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(restaurant.bio),
          ],
          if (restaurant.address.isNotEmpty)
            InkWell(
              onTap: restaurant.hasLocation ? () => _showMap(context) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.place_outlined, size: 18),
                    const SizedBox(width: 4),
                    Flexible(child: Text(restaurant.address)),
                    if (restaurant.hasLocation)
                      const Icon(Icons.chevron_right, size: 18),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 4),
          OrderButtons(restaurant: restaurant),
        ],
      ),
    );
  }
}

class _PostsTab extends ConsumerWidget {
  final RestaurantModel restaurant;

  const _PostsTab({required this.restaurant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(restaurantVideosProvider(restaurant.id))
        .when(
          data: (videos) => videos.isEmpty
              ? const EmptyState(
                  icon: Icons.videocam_outlined,
                  title: 'No posts yet',
                )
              : GridView.builder(
                  padding: EdgeInsets.zero,
                  gridDelegate: postGridDelegate,
                  itemCount: videos.length,
                  itemBuilder: (_, index) => PostTile(
                    videos: videos,
                    index: index,
                    title: restaurant.name,
                  ),
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => EmptyState.error(
            onAction: () =>
                ref.invalidate(restaurantVideosProvider(restaurant.id)),
          ),
        );
  }
}

class _MenuTab extends ConsumerWidget {
  final String restaurantId;

  const _MenuTab({required this.restaurantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(menuProvider(restaurantId))
        .when(
          data: (items) {
            if (items.isEmpty) {
              return const EmptyState(
                icon: Icons.menu_book_outlined,
                title: 'The menu has not been added yet',
              );
            }
            final byCategory = <String, List<MenuItemModel>>{};
            for (final item in items) {
              byCategory.putIfAbsent(item.category, () => []).add(item);
            }
            return ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                for (final MapEntry(key: category, value: items)
                    in byCategory.entries) ...[
                  if (category.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text(
                        category,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  for (final item in items) MenuItemTile(item: item),
                ],
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => EmptyState.error(
            onAction: () => ref.invalidate(menuProvider(restaurantId)),
          ),
        );
  }
}

class MenuItemTile extends StatelessWidget {
  final MenuItemModel item;
  final Widget? trailing;
  final VoidCallback? onTap;

  const MenuItemTile({
    super.key,
    required this.item,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: item.isAvailable ? 1 : 0.5,
      child: ListTile(
        onTap: onTap,
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: NetworkPicture(
            url: item.imageUrl,
            icon: Icons.fastfood,
            width: 56,
            height: 56,
          ),
        ),
        title: Text(item.name),
        subtitle: Text(
          [
            if (!item.isAvailable) 'Unavailable',
            if (item.description.isNotEmpty) item.description,
          ].join(' • '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing:
            trailing ??
            Text(
              formatPrice(item.price),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
      ),
    );
  }
}

class _ReviewsTab extends ConsumerWidget {
  final RestaurantModel restaurant;

  const _ReviewsTab({required this.restaurant});

  Future<void> _write(
    BuildContext context,
    WidgetRef ref,
    ReviewModel? existing,
  ) async {
    final user = requireUser(context, ref, 'write a review');
    if (user == null) return;
    final service = ref.read(restaurantServiceProvider);
    final result = await showDialog<({int rating, String text})>(
      context: context,
      builder: (_) => _ReviewDialog(existing: existing),
    );
    if (result == null) return;
    try {
      await service.saveReview(
        restaurant.id,
        ReviewModel(
          userId: user.uid,
          username: user.username,
          userPhotoUrl: user.photoUrl,
          rating: result.rating,
          text: result.text,
          createdAt: DateTime.now(),
        ),
      );
    } catch (_) {
      if (context.mounted) showMessage(context, 'Could not save your review');
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    ReviewModel review,
  ) async {
    final service = ref.read(restaurantServiceProvider);
    final isConfirmed = await confirm(
      context,
      title: 'Delete this review?',
      message: 'This can\'t be undone.',
      action: 'Delete',
    );
    if (!isConfirmed) return;
    try {
      await service.deleteReview(restaurant.id, review.userId);
    } catch (_) {
      if (context.mounted) showMessage(context, 'Could not delete the review');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userDetailsProvider).value;
    final isOwner = user?.uid == restaurant.id;
    return ref
        .watch(reviewsProvider(restaurant.id))
        .when(
          data: (reviews) {
            final mine = reviews
                .where((r) => r.userId == user?.uid)
                .firstOrNull;
            return ListView(
              padding: const EdgeInsets.all(8),
              children: [
                if (!isOwner)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: OutlinedButton.icon(
                      onPressed: () => _write(context, ref, mine),
                      icon: const Icon(Icons.rate_review_outlined),
                      label: Text(
                        mine == null ? 'Write a review' : 'Edit your review',
                      ),
                    ),
                  ),
                if (reviews.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'No reviews yet',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60),
                    ),
                  ),
                for (final review in reviews)
                  ListTile(
                    leading: Avatar(
                      url: review.userPhotoUrl,
                      name: review.username,
                    ),
                    title: Text(
                      '${review.username}  ${timeAgo(review.createdAt)}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Stars(rating: review.rating),
                        if (review.text.isNotEmpty) Text(review.text),
                      ],
                    ),
                    trailing:
                        review.userId == user?.uid || (user?.isAdmin ?? false)
                        ? IconButton(
                            tooltip: 'Delete review',
                            icon: const Icon(Icons.delete_outline, size: 20),
                            onPressed: () => _delete(context, ref, review),
                          )
                        : null,
                  ),
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => EmptyState.error(
            onAction: () => ref.invalidate(reviewsProvider(restaurant.id)),
          ),
        );
  }
}

class _Stars extends StatelessWidget {
  final int rating;
  final double size;
  final ValueChanged<int>? onChanged;

  const _Stars({required this.rating, this.size = 16, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$rating out of 5 stars',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var star = 1; star <= 5; star++)
            GestureDetector(
              onTap: onChanged == null ? null : () => onChanged!(star),
              child: Icon(
                star <= rating ? Icons.star : Icons.star_border,
                color: Colors.amber,
                size: size,
                semanticLabel: onChanged == null ? null : '$star stars',
              ),
            ),
        ],
      ),
    );
  }
}

class _ReviewDialog extends StatefulWidget {
  final ReviewModel? existing;

  const _ReviewDialog({this.existing});

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  late int _rating = widget.existing?.rating ?? 0;
  late final _controller = TextEditingController(text: widget.existing?.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('How was it?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Stars(
              rating: _rating,
              size: 40,
              onChanged: (rating) => setState(() => _rating = rating),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              maxLength: 500,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'What did you have? (optional)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _rating == 0
              ? null
              : () => Navigator.pop(context, (
                  rating: _rating,
                  text: _controller.text.trim(),
                )),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
