import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/notification_service.dart';
import 'auth_provider.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

/// Registers this device for push while someone is signed in.
final notificationRegistrationProvider = Provider<void>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return;
  final service = ref.watch(notificationServiceProvider);
  service.register(userId);
  final refreshes = service.tokenRefreshes.listen(
    (token) => service.saveToken(userId, token),
  );
  ref.onDispose(refreshes.cancel);
});
