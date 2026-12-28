import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

class UserService {
  final FirebaseFirestore _firestore;

  UserService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _user(String id) =>
      _firestore.collection('users').doc(id);

  /// Follows or unfollows a person or a restaurant. Both live in the same
  /// `following` list; a restaurant also keeps a public follower count.
  Future<void> toggleFollow(
    String currentUserId,
    String targetId, {
    required bool isRestaurant,
  }) async {
    if (currentUserId == targetId) return;
    final currentRef = _user(currentUserId);
    final targetRef = isRestaurant
        ? _firestore.collection('restaurants').doc(targetId)
        : _user(targetId);

    await _firestore.runTransaction((transaction) async {
      final current = (await transaction.get(currentRef)).data();
      final target = await transaction.get(targetRef);
      if (current == null || !target.exists) return;

      final isFollowing = List<String>.from(
        current['following'] ?? [],
      ).contains(targetId);

      transaction.update(currentRef, {
        'following': isFollowing
            ? FieldValue.arrayRemove([targetId])
            : FieldValue.arrayUnion([targetId]),
      });
      transaction.update(
        targetRef,
        isRestaurant
            ? {'followersCount': FieldValue.increment(isFollowing ? -1 : 1)}
            : {
                'followers': isFollowing
                    ? FieldValue.arrayRemove([currentUserId])
                    : FieldValue.arrayUnion([currentUserId]),
              },
      );
    });
  }

  Stream<UserModel?> streamUserById(String userId) {
    return _user(userId).snapshots().map((doc) {
      final data = doc.data();
      return data == null ? null : UserModel.fromMap(data);
    });
  }

  Future<void> updateProfile(
    String userId, {
    required String username,
    required String bio,
    String? photoUrl,
  }) {
    return _user(userId).update({
      'username': username,
      'bio': bio,
      if (photoUrl != null) 'photoUrl': photoUrl,
    });
  }

  /// Turns a personal account into a restaurant account.
  Future<void> becomeBusiness(String userId) =>
      _user(userId).update({'role': 'business'});

  Future<void> setBlocked(String userId, String blockedId, bool blocked) {
    return _user(userId).update({
      'blockedUsers': blocked
          ? FieldValue.arrayUnion([blockedId])
          : FieldValue.arrayRemove([blockedId]),
    });
  }
}
