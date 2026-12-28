import 'date_parsing.dart';

/// One review per user per restaurant; the document id is the user's id.
class ReviewModel {
  final String userId;
  final String username;
  final String? userPhotoUrl;
  final int rating; // 1 to 5
  final String text;
  final DateTime createdAt;

  const ReviewModel({
    required this.userId,
    required this.username,
    this.userPhotoUrl,
    required this.rating,
    this.text = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'username': username,
      'userPhotoUrl': userPhotoUrl,
      'rating': rating,
      'text': text,
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }

  factory ReviewModel.fromMap(Map<String, dynamic> map) {
    return ReviewModel(
      userId: map['userId'] ?? '',
      username: map['username'] ?? '',
      userPhotoUrl: map['userPhotoUrl'],
      rating: map['rating'] ?? 0,
      text: map['text'] ?? '',
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
    );
  }
}
