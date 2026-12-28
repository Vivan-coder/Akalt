import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _account(String userId) => _firestore
      .collection('users')
      .doc(userId)
      .collection('private')
      .doc('account');

  Future<void> register(String userId) async {
    try {
      await _messaging.requestPermission();
      final token = await _messaging.getToken();
      if (token != null) await saveToken(userId, token);
    } catch (e) {
      debugPrint('Push notifications unavailable: $e');
    }
  }

  Future<void> saveToken(String userId, String token) => _account(userId).set({
    'fcmTokens': FieldValue.arrayUnion([token]),
  }, SetOptions(merge: true));

  /// Call before signing out, so the next person to use this phone does not
  /// get the previous account's notifications. Gives up after a few seconds,
  /// because Firestore writes wait forever without a connection.
  Future<void> unregister(String userId) async {
    try {
      await _removeToken(userId).timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Could not remove push token: $e');
    }
  }

  Future<void> _removeToken(String userId) async {
    final token = await _messaging.getToken();
    if (token == null) return;
    await _account(userId).set({
      'fcmTokens': FieldValue.arrayRemove([token]),
    }, SetOptions(merge: true));
    await _messaging.deleteToken();
  }

  Stream<String> get tokenRefreshes => _messaging.onTokenRefresh;

  Stream<RemoteMessage> get foregroundMessages => FirebaseMessaging.onMessage;

  /// Post ids from notifications the user tapped, including the one that
  /// launched the app.
  Stream<String> openedPosts() async* {
    final initial = await _messaging.getInitialMessage();
    final initialId = initial?.data['videoId'];
    if (initialId is String) yield initialId;

    await for (final message in FirebaseMessaging.onMessageOpenedApp) {
      final id = message.data['videoId'];
      if (id is String) yield id;
    }
  }
}
