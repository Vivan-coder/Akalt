import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_model.dart';
import '../services/storage_service.dart';
import '../services/user_service.dart';
import 'auth_provider.dart';

final userServiceProvider = Provider<UserService>((ref) => UserService());

final storageServiceProvider = Provider<StorageService>((ref) {
  return StorageService();
});

/// Whether the signed-in user follows this person or restaurant.
final isFollowingProvider = Provider.autoDispose.family<bool, String>((
  ref,
  targetId,
) {
  final user = ref.watch(userDetailsProvider).value;
  return user?.following.contains(targetId) ?? false;
});

final userByIdProvider = StreamProvider.autoDispose.family<UserModel?, String>((
  ref,
  userId,
) {
  return ref.watch(userServiceProvider).streamUserById(userId);
});
