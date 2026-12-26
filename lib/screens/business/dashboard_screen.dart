import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/analytics_model.dart';
import '../../models/restaurant_model.dart';
import '../../models/video_model.dart';
import '../../providers/analytics_provider.dart';
import '../../providers/video_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/common.dart';
import '../../widgets/video/post_menu.dart';
import '../upload/edit_post_screen.dart';

enum _Metric {
  views('Views', Icons.visibility),
  profileVisits('Page visits', Icons.storefront),
  orderClicks('Order clicks', Icons.shopping_bag),
  saves('Saves', Icons.bookmark);

  final String label;
  final IconData icon;
  const _Metric(this.label, this.icon);

  int of(DailyStats day) => switch (this) {
    views => day.views,
    profileVisits => day.profileVisits,
    orderClicks => day.orderClicks,
    saves => day.saves,
  };
}

class BusinessDashboardScreen extends ConsumerStatefulWidget {
  final RestaurantModel restaurant;

  const BusinessDashboardScreen({super.key, required this.restaurant});

  @override
  ConsumerState<BusinessDashboardScreen> createState() =>
      _BusinessDashboardScreenState();
}

class _BusinessDashboardScreenState
    extends ConsumerState<BusinessDashboardScreen> {
  int _days = 7;
  _Metric _metric = _Metric.views;

  @override
  Widget build(BuildContext context) {
    final key = (restaurantId: widget.restaurant.id, days: _days);

    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(restaurantAnalyticsProvider(key).future),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 7, label: Text('Last 7 days')),
                ButtonSegment(value: 30, label: Text('Last 30 days')),
              ],
              selected: {_days},
              onSelectionChanged: (days) => setState(() => _days = days.first),
            ),
            const SizedBox(height: 16),
            ref
                .watch(restaurantAnalyticsProvider(key))
                .when(
                  data: _buildAnalytics,
                  loading: () => const SizedBox(
                    height: 420,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => EmptyState.error(
                    onAction: () =>
                        ref.invalidate(restaurantAnalyticsProvider(key)),
                  ),
                ),
            const SizedBox(height: 24),
            const Text(
              'Posts by order clicks',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _PostList(restaurantId: widget.restaurant.id),
          ],
        ),
      ),
    );
  }

  Widget _buildAnalytics(RestaurantAnalytics analytics) {
    final peak = analytics.peakHour;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 600 ? 4 : 2;
            final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final metric in _Metric.values)
                  SizedBox(
                    width: width,
                    child: _MetricCard(
                      metric: metric,
                      value: analytics.days.fold(
                        0,
                        (total, day) => total + metric.of(day),
                      ),
                      isSelected: metric == _metric,
                      onTap: () => setState(() => _metric = metric),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Text(
          '${_metric.label} per day',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        _DailyChart(days: analytics.days, metric: _metric),
        const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(
              Icons.access_time_filled,
              color: AppTheme.primaryColor,
            ),
            title: Text(
              peak == null
                  ? 'Peak hours will show once people see your posts'
                  : 'Busiest from ${formatHour(peak)} to '
                        '${formatHour(peak + 2)}',
            ),
            subtitle: peak == null
                ? null
                : const Text('Posting just before this reaches more people.'),
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final _Metric metric;
  final int value;
  final bool isSelected;
  final VoidCallback onTap;

  const _MetricCard({
    required this.metric,
    required this.value,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isSelected,
      button: true,
      child: Material(
        color: AppTheme.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isSelected ? AppTheme.primaryColor : Colors.white12,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(metric.icon, color: Colors.white60, size: 20),
                const SizedBox(height: 12),
                Text(
                  formatCount(value),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  metric.label,
                  style: const TextStyle(color: Colors.white60),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DailyChart extends StatelessWidget {
  final List<DailyStats> days;
  final _Metric metric;

  const _DailyChart({required this.days, required this.metric});

  @override
  Widget build(BuildContext context) {
    final highest = days.map(metric.of).fold(0, max);
    if (highest == 0) {
      return SizedBox(
        height: 220,
        child: EmptyState(
          icon: Icons.insights,
          title: 'No ${metric.label.toLowerCase()} in this period',
        ),
      );
    }

    // Whole-number gridlines, about four of them.
    final interval = max(1, (highest / 4).ceil()).toDouble();
    final labelEvery = days.length > 7 ? 7 : 1;
    const axisStyle = TextStyle(color: Colors.white60, fontSize: 11);

    return SizedBox(
      height: 220,
      child: BarChart(
        BarChartData(
          maxY: interval * (highest / interval).ceil(),
          alignment: BarChartAlignment.spaceAround,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: interval,
            getDrawingHorizontalLine: (_) =>
                const FlLine(color: Colors.white10, strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: interval,
                getTitlesWidget: (value, _) =>
                    Text(formatCount(value.round()), style: axisStyle),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, _) {
                  final index = value.toInt();
                  // Count back from today so the latest day has a label.
                  if ((days.length - 1 - index) % labelEvery != 0) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(formatDay(days[index].date), style: axisStyle),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              tooltipBgColor: Colors.grey[800]!,
              getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                '${formatDay(days[group.x].date)}\n'
                '${rod.toY.round()} ${metric.label.toLowerCase()}',
                const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
          barGroups: [
            for (final (index, day) in days.indexed)
              BarChartGroupData(
                x: index,
                barRods: [
                  BarChartRodData(
                    toY: metric.of(day).toDouble(),
                    width: days.length > 7 ? 6 : 20,
                    color: AppTheme.primaryColor,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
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

class _PostList extends ConsumerWidget {
  final String restaurantId;

  const _PostList({required this.restaurantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(userVideosProvider(restaurantId))
        .when(
          data: (posts) {
            if (posts.isEmpty) {
              return const EmptyState(
                icon: Icons.videocam_outlined,
                title: 'No posts yet',
              );
            }
            final sorted = [...posts]
              ..sort((a, b) {
                final byOrders = b.orderClicks.compareTo(a.orderClicks);
                return byOrders != 0 ? byOrders : b.views.compareTo(a.views);
              });
            return Column(
              children: [
                for (final post in sorted) _buildPost(context, ref, post),
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => EmptyState.error(
            onAction: () => ref.invalidate(userVideosProvider(restaurantId)),
          ),
        );
  }

  Widget _buildPost(BuildContext context, WidgetRef ref, VideoModel post) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: NetworkPicture(url: post.coverUrl, width: 48, height: 56),
      ),
      title: Text(post.dishName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${formatCount(post.orderClicks)} order clicks • '
        '${formatCount(post.views)} views • '
        '${formatCount(post.likes)} likes',
      ),
      trailing: PopupMenuButton<String>(
        tooltip: 'Post options',
        onSelected: (action) {
          if (action == 'edit') {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => EditPostScreen(video: post)),
            );
          } else {
            deletePost(context, ref, post);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Edit')),
          PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
    );
  }
}
