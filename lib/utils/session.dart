import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../screens/auth/login_screen.dart';

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// The signed-in user, or null after offering guests the login screen.
UserModel? requireUser(BuildContext context, WidgetRef ref, String action) {
  final user = ref.read(userDetailsProvider).value;
  if (user != null) return user;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Log in to $action'),
        action: SnackBarAction(
          label: 'Log in',
          onPressed: () {
            if (context.mounted) goToLogin(context);
          },
        ),
      ),
    );
  return null;
}

void goToLogin(BuildContext context) {
  Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (_) => false,
  );
}

Future<void> logOut(BuildContext context, WidgetRef ref) async {
  final auth = ref.read(authServiceProvider);
  final notifications = ref.read(notificationServiceProvider);
  final userId = ref.read(currentUserIdProvider);
  if (userId != null) await notifications.unregister(userId);
  await auth.signOut();
  if (context.mounted) goToLogin(context);
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}
