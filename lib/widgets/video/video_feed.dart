import 'package:flutter/material.dart';
import '../../models/video_model.dart';
import 'video_player_widget.dart';

/// Full-screen posts, one per page, swiped vertically.
class VideoFeed extends StatefulWidget {
  final List<VideoModel> videos;
  final int initialIndex;

  /// Space to keep clear at the bottom, e.g. for the navigation bar.
  final double bottomInset;
  final VoidCallback? onNearEnd;
  final Future<void> Function()? onRefresh;

  const VideoFeed({
    super.key,
    required this.videos,
    this.initialIndex = 0,
    this.bottomInset = 0,
    this.onNearEnd,
    this.onRefresh,
  });

  @override
  State<VideoFeed> createState() => _VideoFeedState();
}

class _VideoFeedState extends State<VideoFeed> {
  late int _currentIndex = widget.initialIndex;
  late final _pageController = PageController(
    initialPage: widget.initialIndex,
    keepPage: false,
  );

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// The page the finger started on; by mid-drag the current one has changed.
  int _dragStartPage = 0;

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth == 0 &&
        notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _dragStartPage = _currentIndex;
    }
    return false;
  }

  void _onPageChanged(int index) {
    setState(() => _currentIndex = index);
    if (index >= widget.videos.length - 5) widget.onNearEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final pages = NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: PageView.builder(
        controller: _pageController,
        scrollDirection: Axis.vertical,
        pageSnapping: false, // _FeedPhysics does the snapping.
        physics: _FeedPhysics(startPage: () => _dragStartPage),
        // Builds the next page early so its video is ready to play.
        allowImplicitScrolling: true,
        onPageChanged: _onPageChanged,
        itemCount: widget.videos.length,
        itemBuilder: (context, index) => VideoPlayerWidget(
          key: ValueKey(widget.videos[index].id),
          video: widget.videos[index],
          isActive: index == _currentIndex,
          bottomInset: widget.bottomInset,
        ),
      ),
    );
    final onRefresh = widget.onRefresh;
    if (onRefresh == null) return pages;
    return RefreshIndicator(onRefresh: onRefresh, edgeOffset: 80, child: pages);
  }
}

/// Moves on after a short drag, even a slow one. The standard physics need a
/// fast flick or half a screen, which feels stuck on phones that drop frames.
class _FeedPhysics extends PageScrollPhysics {
  static const _threshold = 0.15;

  final int Function() startPage;

  const _FeedPhysics({required this.startPage, super.parent});

  @override
  _FeedPhysics applyTo(ScrollPhysics? ancestor) =>
      _FeedPhysics(startPage: startPage, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final tolerance = toleranceFor(position);
    final start = startPage();
    final moved = position.pixels / position.viewportDimension - start;
    if (position.outOfRange ||
        velocity.abs() > tolerance.velocity ||
        moved.abs() < _threshold ||
        moved.abs() >= 1) {
      return super.createBallisticSimulation(position, velocity);
    }
    final target = ((start + moved.sign) * position.viewportDimension).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}
