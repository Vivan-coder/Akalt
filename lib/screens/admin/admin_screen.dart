import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/report_model.dart';
import '../../models/restaurant_model.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/video_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/order_links.dart';
import '../../utils/session.dart';
import '../../widgets/common.dart';
import '../../widgets/video/post_menu.dart';
import '../post_screen.dart';

/// Restaurant approvals and reported posts. The security rules, not this
/// screen, are what keep other accounts out.
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Moderation'),
          bottom: const TabBar(
            indicatorColor: AppTheme.primaryColor,
            labelColor: Colors.white,
            tabs: [
              Tab(text: 'Restaurants'),
              Tab(text: 'Reports'),
            ],
          ),
        ),
        body: const TabBarView(children: [_PendingTab(), _ReportsTab()]),
      ),
    );
  }
}

class _PendingTab extends ConsumerWidget {
  const _PendingTab();

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
    String done,
  ) async {
    try {
      await action();
      if (context.mounted) showMessage(context, done);
    } catch (_) {
      if (context.mounted) showMessage(context, 'Could not save. Try again.');
    }
  }

  Future<void> _sendBack(
    BuildContext context,
    WidgetRef ref,
    RestaurantModel restaurant,
  ) async {
    final service = ref.read(restaurantServiceProvider);
    var text = '';
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('What needs to change?'),
        content: TextField(
          autofocus: true,
          maxLength: 300,
          maxLines: 3,
          onChanged: (value) => text = value.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, text),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (note == null || note.isEmpty || !context.mounted) return;
    await _run(
      context,
      () => service.sendBack(restaurant.id, note),
      'Sent back to ${restaurant.name}',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(pendingRestaurantsProvider)
        .when(
          data: (restaurants) => restaurants.isEmpty
              ? const EmptyState(
                  icon: Icons.verified_outlined,
                  title: 'No restaurants waiting',
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: restaurants.length,
                  itemBuilder: (context, index) =>
                      _buildCard(context, ref, restaurants[index]),
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => EmptyState.error(
            onAction: () => ref.invalidate(pendingRestaurantsProvider),
          ),
        );
  }

  Widget _buildCard(
    BuildContext context,
    WidgetRef ref,
    RestaurantModel restaurant,
  ) {
    final links = orderLinksFor(restaurant);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Avatar(url: restaurant.imageUrl, name: restaurant.name),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        restaurant.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${restaurant.cuisine} • ${restaurant.address}',
                        style: const TextStyle(color: Colors.white60),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (restaurant.bio.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(restaurant.bio),
              ),
            for (final link in links)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: SelectableText(
                  '${link.label}: ${link.uri.host}${link.uri.path}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
            if (restaurant.reviewNote.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Waiting for changes: ${restaurant.reviewNote}',
                  style: const TextStyle(color: AppTheme.secondaryColor),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _sendBack(context, ref, restaurant),
                    child: const Text('Send back'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _run(
                      context,
                      () => ref
                          .read(restaurantServiceProvider)
                          .verify(restaurant.id),
                      '${restaurant.name} is now verified',
                    ),
                    child: const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportsTab extends ConsumerWidget {
  const _ReportsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(reportsProvider)
        .when(
          data: (reports) => reports.isEmpty
              ? const EmptyState(
                  icon: Icons.flag_outlined,
                  title: 'No reported posts',
                )
              : ListView.builder(
                  itemCount: reports.length,
                  itemBuilder: (_, index) =>
                      _ReportTile(report: reports[index]),
                ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              EmptyState.error(onAction: () => ref.invalidate(reportsProvider)),
        );
  }
}

class _ReportTile extends ConsumerWidget {
  final ReportModel report;

  const _ReportTile({required this.report});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final video = ref.watch(videoByIdProvider(report.videoId)).value;
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: NetworkPicture(
          url: video?.coverUrl ?? '',
          width: 48,
          height: 56,
        ),
      ),
      title: Text(report.reason),
      subtitle: Text(
        '${video == null ? 'Post removed' : '${video.dishName} by '
                  '@${video.username}'} • ${timeAgo(report.createdAt)}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: video == null
          ? null
          : () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PostScreen(videoId: report.videoId),
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (video != null)
            IconButton(
              tooltip: 'Delete post',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final service = ref.read(videoServiceProvider);
                if (await deletePost(context, ref, video)) {
                  await service.dismissReport(report.id);
                }
              },
            ),
          IconButton(
            tooltip: 'Dismiss report',
            icon: const Icon(Icons.check),
            onPressed: () =>
                ref.read(videoServiceProvider).dismissReport(report.id),
          ),
        ],
      ),
    );
  }
}
