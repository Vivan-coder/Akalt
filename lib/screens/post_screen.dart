import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/video_provider.dart';
import '../widgets/common.dart';
import '../widgets/video/video_player_widget.dart';

/// A single post, opened from a notification.
class PostScreen extends ConsumerWidget {
  final String videoId;

  const PostScreen({super.key, required this.videoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: ref
          .watch(videoByIdProvider(videoId))
          .when(
            data: (video) => video == null
                ? const EmptyState(
                    icon: Icons.no_food_outlined,
                    title: 'This post is no longer available',
                  )
                : VideoPlayerWidget(video: video),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => EmptyState.error(
              onAction: () => ref.invalidate(videoByIdProvider(videoId)),
            ),
          ),
    );
  }
}
