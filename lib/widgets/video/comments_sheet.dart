import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/comment_model.dart';
import '../../models/video_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/video_provider.dart';
import '../../screens/profile/profile_screen.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/session.dart';
import '../common.dart';

class CommentsSheet extends ConsumerStatefulWidget {
  final VideoModel video;

  const CommentsSheet({super.key, required this.video});

  @override
  ConsumerState<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<CommentsSheet> {
  final _controller = TextEditingController();
  bool _isPosting = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final text = _controller.text.trim();
    final user = ref.read(userDetailsProvider).value;
    if (text.isEmpty || user == null) return;
    setState(() {
      _isPosting = true;
      _error = null;
    });
    try {
      await ref
          .read(videoServiceProvider)
          .addComment(
            videoId: widget.video.id,
            text: text,
            userId: user.uid,
            username: user.username,
            photoUrl: user.photoUrl,
          );
      _controller.clear();
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not post your comment');
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  Future<void> _delete(CommentModel comment) async {
    final videos = ref.read(videoServiceProvider);
    final isConfirmed = await confirm(
      context,
      title: 'Delete this comment?',
      message: comment.text,
      action: 'Delete',
    );
    if (!isConfirmed) return;
    try {
      await videos.deleteComment(widget.video.id, comment.id);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not delete the comment');
    }
  }

  @override
  Widget build(BuildContext context) {
    final commentsAsync = ref.watch(commentsProvider(widget.video.id));
    final user = ref.watch(userDetailsProvider).value;
    final canModerate =
        user != null && (user.isAdmin || user.uid == widget.video.userId);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.6,
        decoration: const BoxDecoration(
          color: AppTheme.backgroundColor,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[600],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                'Comments',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const Divider(),
              Expanded(
                child: commentsAsync.when(
                  data: (all) {
                    final comments = [
                      for (final comment in all)
                        if (!(user?.blockedUsers.contains(comment.userId) ??
                            false))
                          comment,
                    ];
                    if (comments.isEmpty) {
                      return const EmptyState(
                        icon: Icons.chat_bubble_outline,
                        title: 'No comments yet',
                        message: 'Be the first to say something.',
                      );
                    }
                    return ListView.builder(
                      itemCount: comments.length,
                      itemBuilder: (context, index) {
                        final comment = comments[index];
                        return _CommentTile(
                          comment: comment,
                          canOpenProfile: user != null,
                          onDelete: canModerate || comment.userId == user?.uid
                              ? () => _delete(comment)
                              : null,
                        );
                      },
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => EmptyState.error(
                    onAction: () =>
                        ref.invalidate(commentsProvider(widget.video.id)),
                  ),
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: const TextStyle(color: AppTheme.errorColor),
                ),
              if (user == null)
                TextButton(
                  onPressed: () => goToLogin(context),
                  child: const Text('Log in to comment'),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          minLines: 1,
                          maxLines: 3,
                          maxLength: 500,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Add a comment...',
                            counterText: '',
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Post comment',
                        onPressed: _isPosting ? null : _post,
                        icon: _isPosting
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.send,
                                color: AppTheme.primaryColor,
                              ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final CommentModel comment;
  final bool canOpenProfile;
  final VoidCallback? onDelete;

  const _CommentTile({
    required this.comment,
    required this.canOpenProfile,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Avatar(
        url: comment.userPhotoUrl,
        name: comment.username,
        radius: 18,
      ),
      title: Text(
        '${comment.username}  ${timeAgo(comment.createdAt)}',
        style: const TextStyle(fontSize: 12, color: Colors.white60),
      ),
      subtitle: Text(
        comment.text,
        style: const TextStyle(color: Colors.white, fontSize: 14),
      ),
      onTap: canOpenProfile
          ? () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProfileScreen(userId: comment.userId),
              ),
            )
          : null,
      trailing: onDelete == null
          ? null
          : IconButton(
              tooltip: 'Delete comment',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: onDelete,
            ),
    );
  }
}
