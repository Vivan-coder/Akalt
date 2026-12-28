import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/user_provider.dart';
import '../theme/app_theme.dart';
import '../utils/session.dart';

class FollowButton extends ConsumerStatefulWidget {
  final String targetId;
  final bool isRestaurant;

  const FollowButton({
    super.key,
    required this.targetId,
    required this.isRestaurant,
  });

  @override
  ConsumerState<FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<FollowButton> {
  bool _isBusy = false;

  Future<void> _toggle() async {
    final user = requireUser(context, ref, 'follow');
    if (user == null) return;
    setState(() => _isBusy = true);
    try {
      await ref
          .read(userServiceProvider)
          .toggleFollow(
            user.uid,
            widget.targetId,
            isRestaurant: widget.isRestaurant,
          );
    } catch (_) {
      if (mounted) showMessage(context, 'Could not update. Try again.');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFollowing = ref.watch(isFollowingProvider(widget.targetId));
    return ElevatedButton(
      onPressed: _isBusy ? null : _toggle,
      style: ElevatedButton.styleFrom(
        backgroundColor: isFollowing
            ? AppTheme.surfaceColor
            : AppTheme.primaryColor,
        foregroundColor: Colors.white,
      ),
      child: Text(isFollowing ? 'Following' : 'Follow'),
    );
  }
}
