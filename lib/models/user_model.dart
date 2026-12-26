/// Public profile, readable by every signed-in user. Email and push tokens
/// live in `users/{uid}/private/account` so other accounts can't read them.
class UserModel {
  final String uid;
  final String username;
  final String? photoUrl;
  final String bio;
  final List<String> following;
  final List<String> followers;
  final List<String> favoriteTags;
  final List<String> savedVideos;
  final List<String> likedVideos;
  final List<String> blockedUsers;
  final String role; // 'user' or 'business'
  final bool isAdmin;

  const UserModel({
    required this.uid,
    required this.username,
    this.photoUrl,
    this.bio = '',
    this.following = const [],
    this.followers = const [],
    this.favoriteTags = const [],
    this.savedVideos = const [],
    this.likedVideos = const [],
    this.blockedUsers = const [],
    this.role = 'user',
    this.isAdmin = false,
  });

  bool get isBusiness => role == 'business';

  /// `isAdmin` is left out on purpose: the security rules reject any client
  /// that tries to write it.
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'username': username,
      'photoUrl': photoUrl,
      'bio': bio,
      'following': following,
      'followers': followers,
      'favoriteTags': favoriteTags,
      'savedVideos': savedVideos,
      'likedVideos': likedVideos,
      'blockedUsers': blockedUsers,
      'role': role,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    List<String> strings(String key) => List<String>.from(map[key] ?? []);

    return UserModel(
      uid: map['uid'] ?? '',
      username: map['username'] ?? '',
      photoUrl: map['photoUrl'],
      bio: map['bio'] ?? '',
      following: strings('following'),
      followers: strings('followers'),
      favoriteTags: strings('favoriteTags'),
      savedVideos: strings('savedVideos'),
      likedVideos: strings('likedVideos'),
      blockedUsers: strings('blockedUsers'),
      role: map['role'] ?? 'user',
      isAdmin: map['isAdmin'] == true,
    );
  }
}
