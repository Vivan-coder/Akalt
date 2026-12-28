import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/video_provider.dart';
import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/session.dart';
import '../../widgets/common.dart';
import '../admin/admin_screen.dart';
import '../auth/login_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _becomeBusiness(
    BuildContext context,
    WidgetRef ref,
    UserModel user,
  ) async {
    final service = ref.read(userServiceProvider);
    final isConfirmed = await confirm(
      context,
      title: 'Switch to a restaurant account?',
      message:
          'You\'ll set up a restaurant page, and we check it before you can '
          'post again. Your existing posts stay up.',
      action: 'Continue',
    );
    if (!isConfirmed) return;
    try {
      await service.becomeBusiness(user.uid);
      if (context.mounted) openApp(context);
    } catch (_) {
      if (context.mounted) showMessage(context, 'Could not switch. Try again.');
    }
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final auth = ref.read(authServiceProvider);
    final videos = ref.read(videoServiceProvider);
    final restaurants = ref.read(restaurantServiceProvider);
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(
        title: 'Delete your account?',
        message:
            'Your profile, posts and restaurant page will be deleted. '
            'This can\'t be undone.',
        action: 'Delete account',
        needsPassword: auth.hasPassword,
      ),
    );
    if (password == null || !context.mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
    try {
      await auth.deleteAccount(
        password: password,
        deleteContent: (uid) async {
          await videos.deleteAllPosts(uid);
          await restaurants.delete(uid);
        },
      );
      if (context.mounted) goToLogin(context);
    } catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context); // The progress dialog.
      showMessage(context, authErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userDetailsProvider).value;
    final auth = ref.watch(authServiceProvider);
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (user.isAdmin)
            _Section('Admin', [
              _tile(
                Icons.shield_outlined,
                'Moderation',
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminScreen()),
                ),
              ),
            ]),
          _Section('Account', [
            if (auth.currentUser?.email case final email?)
              ListTile(
                leading: const Icon(Icons.email_outlined),
                title: const Text('Email'),
                subtitle: Text(email),
              ),
            if (auth.hasPassword)
              _tile(
                Icons.lock_outline,
                'Change password',
                () => showDialog<void>(
                  context: context,
                  builder: (_) => const _ChangePasswordDialog(),
                ),
              ),
            _tile(
              Icons.block,
              'Blocked accounts',
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const _BlockedScreen()),
              ),
            ),
            if (!user.isBusiness)
              _tile(
                Icons.storefront_outlined,
                'I own a restaurant',
                () => _becomeBusiness(context, ref, user),
              ),
          ]),
          _Section('', [
            _tile(Icons.logout, 'Log out', () => logOut(context, ref)),
            ListTile(
              leading: const Icon(
                Icons.delete_forever_outlined,
                color: AppTheme.errorColor,
              ),
              title: const Text(
                'Delete account',
                style: TextStyle(color: AppTheme.errorColor),
              ),
              onTap: () => _deleteAccount(context, ref),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _tile(IconData icon, String title, VoidCallback onTap) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right, color: Colors.grey),
    onTap: onTap,
  );
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _Section(this.title, this.children);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 8),
              child: Text(
                title,
                style: const TextStyle(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

/// Returns the password, an empty string if none is needed, or null if the
/// user cancelled.
class _PasswordDialog extends StatefulWidget {
  final String title;
  final String message;
  final String action;
  final bool needsPassword;

  const _PasswordDialog({
    required this.title,
    required this.message,
    required this.action,
    required this.needsPassword,
  });

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          if (widget.needsPassword) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              obscureText: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Your password'),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: widget.needsPassword && _controller.text.isEmpty
              ? null
              : () => Navigator.pop(context, _controller.text),
          child: Text(widget.action),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends ConsumerStatefulWidget {
  const _ChangePasswordDialog();

  @override
  ConsumerState<_ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _updated = TextEditingController();
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _updated.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await ref
          .read(authServiceProvider)
          .changePassword(_current.text, _updated.text);
      if (!mounted) return;
      showMessage(context, 'Password changed');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change password'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _current,
              obscureText: true,
              validator: validatePassword,
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _updated,
              obscureText: true,
              validator: validatePassword,
              decoration: const InputDecoration(labelText: 'New password'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppTheme.errorColor),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isBusy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _isBusy ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _BlockedScreen extends ConsumerWidget {
  const _BlockedScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userDetailsProvider).value;
    final blocked = user?.blockedUsers ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked accounts')),
      body: blocked.isEmpty
          ? const EmptyState(
              icon: Icons.block,
              title: 'You haven\'t blocked anyone',
            )
          : ListView(
              children: [
                for (final id in blocked)
                  Consumer(
                    builder: (context, ref, _) {
                      final account = ref.watch(userByIdProvider(id)).value;
                      final name = account?.username ?? 'Deleted account';
                      return ListTile(
                        leading: Avatar(url: account?.photoUrl, name: name),
                        title: Text(name),
                        trailing: TextButton(
                          onPressed: () => ref
                              .read(userServiceProvider)
                              .setBlocked(user!.uid, id, false),
                          child: const Text('Unblock'),
                        ),
                      );
                    },
                  ),
              ],
            ),
    );
  }
}
