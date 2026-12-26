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

  void _onPageChanged(int index) {
    setState(() => _currentIndex = index);
    if (index >= widget.videos.length - 5) widget.onNearEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final pages = PageView.builder(
      controller: _pageController,
      scrollDirection: Axis.vertical,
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
    );
    final onRefresh = widget.onRefresh;
    if (onRefresh == null) return pages;
    return RefreshIndicator(onRefresh: onRefresh, edgeOffset: 80, child: pages);
  }
}
