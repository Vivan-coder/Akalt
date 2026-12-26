import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/menu_item_model.dart';
import '../models/restaurant_model.dart';
import '../models/review_model.dart';

class RestaurantService {
  final FirebaseFirestore _firestore;

  RestaurantService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _restaurants =>
      _firestore.collection('restaurants');

  List<RestaurantModel> _fromDocs(QuerySnapshot<Map<String, dynamic>> snap) => [
    for (final doc in snap.docs)
      RestaurantModel.fromMap({...doc.data(), 'id': doc.id}),
  ];

  /// Restaurants an admin has approved; the only ones shown publicly.
  Stream<List<RestaurantModel>> streamVerified() => _restaurants
      .where('isVerified', isEqualTo: true)
      .snapshots()
      .map(_fromDocs);

  Stream<List<RestaurantModel>> streamPending() => _restaurants
      .where('isVerified', isEqualTo: false)
      .snapshots()
      .map(_fromDocs);

  Stream<RestaurantModel?> streamById(String id) {
    return _restaurants.doc(id).snapshots().map((doc) {
      final data = doc.data();
      return data == null
          ? null
          : RestaurantModel.fromMap({...data, 'id': doc.id});
    });
  }

  /// Creates the owner's page, or updates it without touching the counters.
  /// Clearing the note puts a page that was sent back in the queue again.
  Future<void> save(RestaurantModel restaurant, {required bool isNew}) {
    final ref = _restaurants.doc(restaurant.id);
    return isNew
        ? ref.set(restaurant.toMap())
        : ref.update({...restaurant.toEditableMap(), 'reviewNote': ''});
  }

  Future<void> verify(String id) =>
      _restaurants.doc(id).update({'isVerified': true, 'reviewNote': ''});

  Future<void> sendBack(String id, String note) =>
      _restaurants.doc(id).update({'isVerified': false, 'reviewNote': note});

  Future<void> delete(String id) async {
    final menu = await _restaurants.doc(id).collection('menu').get();
    for (final item in menu.docs) {
      await item.reference.delete();
    }
    await _restaurants.doc(id).delete();
  }

  // Menu

  Stream<List<MenuItemModel>> streamMenu(String restaurantId) => _restaurants
      .doc(restaurantId)
      .collection('menu')
      .orderBy('name')
      .snapshots()
      .map(
        (snap) => [
          for (final doc in snap.docs)
            MenuItemModel.fromMap({...doc.data(), 'id': doc.id}),
        ],
      );

  /// Pass an item with an empty id to add a new one.
  Future<void> saveMenuItem(String restaurantId, MenuItemModel item) {
    final menu = _restaurants.doc(restaurantId).collection('menu');
    final ref = item.id.isEmpty ? menu.doc() : menu.doc(item.id);
    return ref.set({...item.toMap(), 'id': ref.id});
  }

  Future<void> deleteMenuItem(String restaurantId, String itemId) =>
      _restaurants.doc(restaurantId).collection('menu').doc(itemId).delete();

  // Reviews

  Stream<List<ReviewModel>> streamReviews(String restaurantId) => _restaurants
      .doc(restaurantId)
      .collection('reviews')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => [for (final d in s.docs) ReviewModel.fromMap(d.data())]);

  /// Saves the review and moves the restaurant's rating totals in the same
  /// transaction; the security rules check that the two agree.
  Future<void> saveReview(String restaurantId, ReviewModel review) {
    final restaurantRef = _restaurants.doc(restaurantId);
    final reviewRef = restaurantRef.collection('reviews').doc(review.userId);
    return _firestore.runTransaction((transaction) async {
      final previous = (await transaction.get(reviewRef)).data();
      final previousRating = (previous?['rating'] ?? 0) as int;
      transaction.set(reviewRef, review.toMap());
      transaction.update(restaurantRef, {
        'ratingSum': FieldValue.increment(review.rating - previousRating),
        'ratingCount': FieldValue.increment(previous == null ? 1 : 0),
      });
    });
  }

  Future<void> deleteReview(String restaurantId, String userId) {
    final restaurantRef = _restaurants.doc(restaurantId);
    final reviewRef = restaurantRef.collection('reviews').doc(userId);
    return _firestore.runTransaction((transaction) async {
      final previous = (await transaction.get(reviewRef)).data();
      if (previous == null) return;
      transaction.delete(reviewRef);
      transaction.update(restaurantRef, {
        'ratingSum': FieldValue.increment(-(previous['rating'] as int)),
        'ratingCount': FieldValue.increment(-1),
      });
    });
  }
}
