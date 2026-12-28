import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import '../../models/video_model.dart';
import '../../providers/video_provider.dart';
import '../common.dart';

/// Plays the post's video while [isPlaying]; loops and follows the shared
/// mute setting.
class PostVideo extends ConsumerStatefulWidget {
  final VideoModel video;
  final bool isPlaying;

  const PostVideo({super.key, required this.video, required this.isPlaying});

  @override
  ConsumerState<PostVideo> createState() => _PostVideoState();
}

class _PostVideoState extends ConsumerState<PostVideo> {
  VideoPlayerController? _controller;
  bool _isReady = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uri = Uri.tryParse(widget.video.videoUrl);
    if (uri == null || !uri.hasScheme) {
      _hasError = true;
      return;
    }
    final controller = VideoPlayerController.networkUrl(uri);
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted) return;
      await controller.setLooping(true);
      await controller.setVolume(ref.read(isMutedProvider) ? 0 : 1);
      if (!mounted) return;
      setState(() => _isReady = true);
      _syncPlayback();
    } catch (e) {
      debugPrint('Could not play video: $e');
      if (mounted) setState(() => _hasError = true);
    }
  }

  void _syncPlayback() {
    if (!_isReady) return;
    widget.isPlaying ? _controller!.play() : _controller!.pause();
  }

  Future<void> _retry() async {
    await _controller?.dispose();
    if (!mounted) return;
    setState(() {
      _controller = null;
      _isReady = false;
      _hasError = false;
    });
    await _load();
  }

  @override
  void didUpdateWidget(PostVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) _syncPlayback();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(isMutedProvider, (_, muted) {
      if (_isReady) _controller!.setVolume(muted ? 0 : 1);
    });

    if (_hasError) {
      return EmptyState(
        icon: Icons.videocam_off_outlined,
        title: 'This video could not be played',
        actionLabel: 'Try again',
        onAction: _retry,
      );
    }
    if (!_isReady) {
      return Stack(
        fit: StackFit.expand,
        children: [
          if (widget.video.coverUrl.isNotEmpty)
            NetworkPicture(url: widget.video.coverUrl, fit: BoxFit.contain),
          const Center(child: CircularProgressIndicator()),
        ],
      );
    }

    final size = _controller!.value.size;
    // Fill the screen for portrait clips; show landscape ones whole.
    return FittedBox(
      fit: size.height > size.width ? BoxFit.cover : BoxFit.contain,
      clipBehavior: Clip.hardEdge,
      child: SizedBox.fromSize(size: size, child: VideoPlayer(_controller!)),
    );
  }
}

/// One or more photos, swiped sideways.
class PostPhotos extends StatefulWidget {
  final List<String> urls;

  const PostPhotos({super.key, required this.urls});

  @override
  State<PostPhotos> createState() => _PostPhotosState();
}

class _PostPhotosState extends State<PostPhotos> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final urls = widget.urls;
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: urls.length,
          onPageChanged: (index) => setState(() => _index = index),
          itemBuilder: (_, index) =>
              NetworkPicture(url: urls[index], fit: BoxFit.contain),
        ),
        if (urls.length > 1)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 64,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${_index + 1}/${urls.length}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
      ],
    );
  }
}
