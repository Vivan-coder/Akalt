import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/video_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/video_provider.dart';
import '../../screens/upload/edit_post_screen.dart';
import '../../utils/session.dart';

const _reportReasons = [
  'Not about food',
  'Spam or misleading',
  'Offensive or harmful',
  'Uses my content without permission',
];

Future<void> showPostMenu(
  BuildContext context,
  WidgetRef ref,
  VideoModel video,
) async {
  final user = ref.read(userDetailsProvider).value;
  final isOwner = user?.uid == video.userId;

  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      Widget tile(String value, IconData icon, String label) => ListTile(
        leading: Icon(icon),
        title: Text(label),
        onTap: () => Navigator.pop(context, value),
      );
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isOwner) tile('edit', Icons.edit_outlined, 'Edit post'),
            if (isOwner || (user?.isAdmin ?? false))
              tile('delete', Icons.delete_outline, 'Delete post'),
            if (!isOwner) ...[
              tile('report', Icons.flag_outlined, 'Report post'),
              tile('block', Icons.block, 'Block @${video.username}'),
            ],
          ],
        ),
      );
    },
  );
  if (action == null || !context.mounted) return;

  switch (action) {
    case 'edit':
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => EditPostScreen(video: video)),
      );
    case 'delete':
      await deletePost(context, ref, video);
    case 'report':
      await _report(context, ref, video);
    case 'block':
      await _block(context, ref, video);
  }
}

Future<bool> deletePost(
  BuildContext context,
  WidgetRef ref,
  VideoModel video,
) async {
  final videos = ref.read(videoServiceProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  final isConfirmed = await confirm(
    context,
    title: 'Delete this post?',
    message: 'It will be removed for everyone. This can\'t be undone.',
    action: 'Delete',
  );
  if (!isConfirmed) return false;
  try {
    await videos.deletePost(video);
    container.invalidate(homeFeedProvider);
    if (context.mounted) showMessage(context, 'Post deleted');
    return true;
  } catch (_) {
    if (context.mounted) showMessage(context, 'Could not delete the post');
    return false;
  }
}

Future<void> _report(
  BuildContext context,
  WidgetRef ref,
  VideoModel video,
) async {
  final user = requireUser(context, ref, 'report posts');
  if (user == null) return;
  final videos = ref.read(videoServiceProvider);
  final reason = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Why are you reporting this?'),
      children: [
        for (final reason in _reportReasons)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, reason),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(reason),
            ),
          ),
      ],
    ),
  );
  if (reason == null) return;
  try {
    await videos.report(video.id, user.uid, reason);
    if (context.mounted) {
      showMessage(context, 'Thanks. We will review this post.');
    }
  } catch (_) {
    if (context.mounted) showMessage(context, 'Could not send the report');
  }
}

Future<void> _block(
  BuildContext context,
  WidgetRef ref,
  VideoModel video,
) async {
  final user = requireUser(context, ref, 'block accounts');
  if (user == null) return;
  final users = ref.read(userServiceProvider);
  final isConfirmed = await confirm(
    context,
    title: 'Block @${video.username}?',
    message: 'You won\'t see their posts. You can undo this in Settings.',
    action: 'Block',
  );
  if (!isConfirmed) return;
  try {
    await users.setBlocked(user.uid, video.userId, true);
  } catch (_) {
    if (context.mounted) showMessage(context, 'Could not block this account');
  }
}
