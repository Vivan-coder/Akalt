import 'package:flutter/material.dart';
import '../../models/video_model.dart';
import '../../widgets/video/video_feed.dart';

/// A full-screen feed of a fixed set of posts, e.g. one restaurant's.
class LocationFeedScreen extends StatelessWidget {
  final List<VideoModel> videos;
  final String title;
  final int initialIndex;

  const LocationFeedScreen({
    super.key,
    required this.videos,
    required this.title,
    this.initialIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(title)),
      body: VideoFeed(videos: videos, initialIndex: initialIndex),
    );
  }
}
