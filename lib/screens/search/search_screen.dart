import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/video_provider.dart';
import '../../services/search_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/bahrain.dart';
import '../../widgets/common.dart';
import '../main_layout.dart';
import '../profile/restaurant_profile_screen.dart';

const _recentSearchesKey = 'recent_searches';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  final _search = SearchService();
  Timer? _debounce;
  String _query = '';
  List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => _recent = preferences.getStringList(_recentSearchesKey) ?? [],
    );
  }

  Future<void> _saveRecent(List<String> searches) async {
    setState(() => _recent = searches);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_recentSearchesKey, searches);
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _query = text.trim());
    });
  }

  void _submit(String text) {
    _debounce?.cancel();
    final query = text.trim();
    setState(() => _query = query);
    if (query.isEmpty) return;
    _saveRecent([query, ..._recent.where((r) => r != query)].take(8).toList());
  }

  void _searchFor(String text) {
    _controller.text = text;
    _submit(text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Discover'), centerTitle: false),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _controller,
              onChanged: _onChanged,
              onSubmitted: _submit,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Dishes, restaurants, areas or #tags',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          _submit('');
                        },
                      ),
              ),
            ),
          ),
          Expanded(child: _query.isEmpty ? _buildIdeas() : _buildResults()),
        ],
      ),
    );
  }

  Widget _buildIdeas() {
    const heading = TextStyle(fontSize: 18, fontWeight: FontWeight.bold);
    Widget chips(List<String> labels) => Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final label in labels)
          ActionChip(
            label: Text(label),
            backgroundColor: AppTheme.surfaceColor,
            labelStyle: const TextStyle(color: Colors.white),
            onPressed: () => _searchFor(label),
          ),
      ],
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, navigationBarInset + 16),
      children: [
        if (_recent.isNotEmpty) ...[
          Row(
            children: [
              const Expanded(child: Text('Recent searches', style: heading)),
              TextButton(
                onPressed: () => _saveRecent([]),
                child: const Text('Clear'),
              ),
            ],
          ),
          chips(_recent),
          const SizedBox(height: 24),
        ],
        const Text('Cuisines', style: heading),
        const SizedBox(height: 8),
        chips(cuisines.where((c) => c != 'Other').toList()),
        const SizedBox(height: 24),
        const Text('Areas', style: heading),
        const SizedBox(height: 8),
        chips(bahrainAreas),
      ],
    );
  }

  Widget _buildResults() {
    final restaurantsAsync = ref.watch(restaurantsProvider);
    final postsAsync = ref.watch(recentVideosProvider);
    if (restaurantsAsync.isLoading || postsAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (restaurantsAsync.hasError || postsAsync.hasError) {
      return EmptyState.error(
        onAction: () {
          ref
            ..invalidate(restaurantsProvider)
            ..invalidate(recentVideosProvider);
        },
      );
    }

    final blocked =
        ref.watch(userDetailsProvider).value?.blockedUsers ?? const [];
    final restaurants = _search.restaurants(_query, restaurantsAsync.value!);
    final posts = _search
        .posts(_query, postsAsync.value!)
        .where((post) => !blocked.contains(post.userId))
        .toList();
    if (restaurants.isEmpty && posts.isEmpty) {
      return EmptyState(
        icon: Icons.search_off,
        title: 'Nothing found for "$_query"',
        message: 'Try a dish, a cuisine or an area.',
      );
    }

    return CustomScrollView(
      slivers: [
        SliverList.builder(
          itemCount: restaurants.length,
          itemBuilder: (_, index) {
            final restaurant = restaurants[index];
            return ListTile(
              leading: Avatar(url: restaurant.imageUrl, name: restaurant.name),
              title: Text(restaurant.name),
              subtitle: Text('${restaurant.cuisine} • ${restaurant.address}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      RestaurantProfileScreen(restaurantId: restaurant.id),
                ),
              ),
            );
          },
        ),
        if (posts.isNotEmpty)
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Posts',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        SliverGrid.builder(
          gridDelegate: postGridDelegate,
          itemCount: posts.length,
          itemBuilder: (_, index) =>
              PostTile(videos: posts, index: index, title: _query),
        ),
        const SliverPadding(
          padding: EdgeInsets.only(bottom: navigationBarInset + 16),
        ),
      ],
    );
  }
}
