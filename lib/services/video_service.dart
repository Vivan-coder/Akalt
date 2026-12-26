import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import '../models/comment_model.dart';
import '../models/report_model.dart';
import '../models/video_model.dart';
import 'storage_service.dart';

class OfflineException implements Exception {
  const OfflineException();
}

class VideoPage {
  final List<VideoModel> videos;
  final DocumentSnapshot<Map<String, dynamic>>? cursor;
  final bool hasMore;

  const VideoPage(this.videos, this.cursor, this.hasMore);
}

class VideoService {
  static const pageSize = 40;
  static const _maxFavoriteTags = 30;

  final FirebaseFirestore _firestore;
  final StorageService Function() _storage;

  VideoService({
    FirebaseFirestore? firestore,
    StorageService Function()? storage,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _storage = storage ?? StorageService.new;

  CollectionReference<Map<String, dynamic>> get _videos =>
      _firestore.collection('videos');

  List<VideoModel> _fromDocs(QuerySnapshot<Map<String, dynamic>> snapshot) => [
    for (final doc in snapshot.docs)
      VideoModel.fromMap({...doc.data(), 'id': doc.id}),
  ];

  // Posting

  /// Uploads the files, then publishes [draft] with their URLs filled in.
  Future<void> publish({
    required VideoModel draft,
    required List<XFile> files,
    void Function(double progress)? onProgress,
  }) async {
    final storage = _storage();
    var videoUrl = '';
    var thumbnailUrl = '';
    final imageUrls = <String>[];

    if (draft.isPhoto) {
      for (var i = 0; i < files.length; i++) {
        imageUrls.add(
          await storage.upload(
            folder: 'photos',
            userId: draft.userId,
            file: files[i],
            contentType: 'image/jpeg',
            onProgress: (p) => onProgress?.call((i + p) / files.length),
          ),
        );
      }
      thumbnailUrl = imageUrls.first;
    } else {
      videoUrl = await storage.upload(
        folder: 'videos',
        userId: draft.userId,
        file: files.first,
        contentType: 'video/mp4',
        onProgress: onProgress,
      );
      thumbnailUrl = await _uploadThumbnail(storage, files.first, draft.userId);
    }

    final ref = _videos.doc();
    await ref.set({
      ...draft.toMap(),
      'id': ref.id,
      'videoUrl': videoUrl,
      'imageUrls': imageUrls,
      'thumbnailUrl': thumbnailUrl,
    });
  }

  /// A missing thumbnail is not worth failing the post for.
  Future<String> _uploadThumbnail(
    StorageService storage,
    XFile video,
    String userId,
  ) async {
    if (kIsWeb) return ''; // The plugin only supports Android and iOS.
    try {
      final path = await VideoThumbnail.thumbnailFile(
        video: video.path,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 480,
        quality: 80,
        timeMs: 1000,
      );
      if (path == null) return '';
      return await storage.uploadImage('thumbnails', userId, XFile(path));
    } catch (e) {
      debugPrint('Could not create thumbnail: $e');
      return '';
    }
  }

  Future<void> updatePost(
    String videoId, {
    required String dishName,
    required double price,
    required String offerText,
    required DateTime? offerEndsAt,
  }) {
    return _videos.doc(videoId).update({
      'dishName': dishName,
      'price': price,
      'offerText': offerText,
      'offerEndsAt': offerEndsAt?.toUtc().toIso8601String(),
    });
  }

  Future<void> deletePost(VideoModel video) async {
    await _videos.doc(video.id).delete();
    final storage = _storage();
    for (final url in {
      video.videoUrl,
      video.thumbnailUrl,
      ...video.imageUrls,
    }) {
      await storage.deleteUrl(url);
    }
  }

  Future<void> deleteAllPosts(String userId) async {
    final snapshot = await _videos.where('userId', isEqualTo: userId).get();
    for (final video in _fromDocs(snapshot)) {
      await deletePost(video);
    }
  }

  // Reading

  Future<VideoPage> fetchPage([
    DocumentSnapshot<Map<String, dynamic>>? after,
  ]) async {
    var query = _videos.orderBy('createdAt', descending: true).limit(pageSize);
    if (after != null) query = query.startAfterDocument(after);
    final snapshot = await query.get();
    // Offline, Firestore answers from its cache. An empty cache means we
    // don't know, not that there are no posts.
    if (snapshot.docs.isEmpty && snapshot.metadata.isFromCache) {
      throw const OfflineException();
    }
    return VideoPage(
      _fromDocs(snapshot),
      snapshot.docs.isEmpty ? after : snapshot.docs.last,
      snapshot.docs.length == pageSize,
    );
  }

  /// Newest posts by, or about, the accounts in [ids].
  Future<List<VideoModel>> fetchByAccounts(List<String> ids) async {
    const chunkSize = 30; // Firestore's limit for a whereIn query.
    final queries = <Future<QuerySnapshot<Map<String, dynamic>>>>[];
    for (var i = 0; i < ids.length; i += chunkSize) {
      final chunk = ids.sublist(i, min(i + chunkSize, ids.length));
      for (final field in ['userId', 'restaurantId']) {
        queries.add(
          _videos
              .where(field, whereIn: chunk)
              .orderBy('createdAt', descending: true)
              .limit(pageSize)
              .get(),
        );
      }
    }
    final byId = <String, VideoModel>{};
    for (final snapshot in await Future.wait(queries)) {
      for (final video in _fromDocs(snapshot)) {
        byId[video.id] = video;
      }
    }
    return byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<List<VideoModel>> fetchByIds(List<String> ids) async {
    final docs = await Future.wait(ids.map((id) => _videos.doc(id).get()));
    return [
      for (final doc in docs)
        if (doc.data() != null)
          VideoModel.fromMap({...doc.data()!, 'id': doc.id}),
    ];
  }

  Stream<VideoModel?> streamById(String id) {
    return _videos.doc(id).snapshots().map((doc) {
      final data = doc.data();
      return data == null ? null : VideoModel.fromMap({...data, 'id': doc.id});
    });
  }

  Stream<List<VideoModel>> streamByUser(String userId) =>
      _streamWhere('userId', userId);

  Stream<List<VideoModel>> streamByRestaurant(String restaurantId) =>
      _streamWhere('restaurantId', restaurantId);

  Stream<List<VideoModel>> _streamWhere(String field, String value) => _videos
      .where(field, isEqualTo: value)
      .orderBy('createdAt', descending: true)
      .limit(120)
      .snapshots()
      .map(_fromDocs);

  // Engagement

  /// Returns true if the post is liked afterwards.
  Future<bool> toggleLike(VideoModel video, String userId) {
    final videoRef = _videos.doc(video.id);
    final likeRef = videoRef.collection('likes').doc(userId);
    final userRef = _firestore.collection('users').doc(userId);

    return _firestore.runTransaction((transaction) async {
      final like = await transaction.get(likeRef);
      final user = (await transaction.get(userRef)).data();
      if (like.exists) {
        transaction.delete(likeRef);
        transaction.update(videoRef, {'likes': FieldValue.increment(-1)});
        transaction.update(userRef, {
          'likedVideos': FieldValue.arrayRemove([video.id]),
        });
        return false;
      }
      transaction.set(likeRef, {'createdAt': FieldValue.serverTimestamp()});
      transaction.update(videoRef, {'likes': FieldValue.increment(1)});
      transaction.update(userRef, {
        'likedVideos': FieldValue.arrayUnion([video.id]),
        'favoriteTags': _learnTags(user, video.tags),
      });
      return true;
    });
  }

  /// Returns true if the post is saved afterwards.
  Future<bool> toggleSave(VideoModel video, String userId) {
    final videoRef = _videos.doc(video.id);
    final userRef = _firestore.collection('users').doc(userId);

    return _firestore.runTransaction((transaction) async {
      final user = (await transaction.get(userRef)).data();
      final isSaved = List<String>.from(
        user?['savedVideos'] ?? [],
      ).contains(video.id);
      transaction.update(videoRef, {
        'saves': FieldValue.increment(isSaved ? -1 : 1),
      });
      transaction.update(userRef, {
        'savedVideos': isSaved
            ? FieldValue.arrayRemove([video.id])
            : FieldValue.arrayUnion([video.id]),
        if (!isSaved) 'favoriteTags': _learnTags(user, video.tags),
      });
      return !isSaved;
    });
  }

  /// Tags from posts the user liked or saved, most recent last.
  List<String> _learnTags(Map<String, dynamic>? user, List<String> tags) {
    final known = List<String>.from(user?['favoriteTags'] ?? []);
    final merged = [...known.where((t) => !tags.contains(t)), ...tags];
    return merged.sublist(max(0, merged.length - _maxFavoriteTags));
  }

  Stream<bool> isLiked(String videoId, String userId) => _videos
      .doc(videoId)
      .collection('likes')
      .doc(userId)
      .snapshots()
      .map((doc) => doc.exists);

  Future<void> recordView(String videoId) =>
      _increment(_videos.doc(videoId), 'views', 1);

  Future<void> recordWatchTime(String videoId, int seconds) =>
      _increment(_videos.doc(videoId), 'watchSeconds', min(seconds, 120));

  Future<void> recordShare(String videoId) =>
      _increment(_videos.doc(videoId), 'shares', 1);

  Future<void> recordOrderClick(VideoModel video) async {
    await _increment(_videos.doc(video.id), 'orderClicks', 1);
    await recordRestaurantOrderClick(video.restaurantId);
  }

  Future<void> recordRestaurantOrderClick(String restaurantId) => _increment(
    _firestore.collection('restaurants').doc(restaurantId),
    'totalOrderClicks',
    1,
  );

  /// Counters are best effort and must never interrupt the user.
  Future<void> _increment(
    DocumentReference<Map<String, dynamic>> ref,
    String field,
    int amount,
  ) async {
    try {
      await ref.update({field: FieldValue.increment(amount)});
    } catch (e) {
      debugPrint('Could not update $field: $e');
    }
  }

  // Comments

  Future<void> addComment({
    required String videoId,
    required String text,
    required String userId,
    required String username,
    String? photoUrl,
  }) async {
    final videoRef = _videos.doc(videoId);
    final commentRef = videoRef.collection('comments').doc();
    final comment = CommentModel(
      id: commentRef.id,
      userId: userId,
      username: username,
      userPhotoUrl: photoUrl,
      text: text,
      createdAt: DateTime.now(),
    );
    final batch = _firestore.batch()
      ..set(commentRef, comment.toMap())
      ..update(videoRef, {'comments': FieldValue.increment(1)});
    await batch.commit();
  }

  Future<void> deleteComment(String videoId, String commentId) async {
    final videoRef = _videos.doc(videoId);
    final batch = _firestore.batch()
      ..delete(videoRef.collection('comments').doc(commentId))
      ..update(videoRef, {'comments': FieldValue.increment(-1)});
    await batch.commit();
  }

  Stream<List<CommentModel>> getComments(String videoId) => _videos
      .doc(videoId)
      .collection('comments')
      .orderBy('createdAt', descending: true)
      .limit(200)
      .snapshots()
      .map((s) => [for (final d in s.docs) CommentModel.fromMap(d.data())]);

  // Moderation

  Future<void> report(String videoId, String reporterId, String reason) {
    // One report per person per post.
    return _firestore.collection('reports').doc('${videoId}_$reporterId').set({
      'videoId': videoId,
      'reporterId': reporterId,
      'reason': reason,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<ReportModel>> streamReports() => _firestore
      .collection('reports')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map(
        (s) => [for (final d in s.docs) ReportModel.fromMap(d.id, d.data())],
      );

  Future<void> dismissReport(String reportId) =>
      _firestore.collection('reports').doc(reportId).delete();
}
