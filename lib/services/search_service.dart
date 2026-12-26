import '../models/restaurant_model.dart';
import '../models/video_model.dart';

/// Firestore has no text search, so results are matched on the device from
/// the verified restaurants and the most recent posts. That is fine for a
/// few hundred of each; beyond that, use a search service such as Algolia.
class SearchService {
  /// Every word of the query has to appear somewhere in the text.
  static bool matches(String query, Iterable<String> fields) {
    final text = fields.join(' ').toLowerCase();
    return query
        .toLowerCase()
        .replaceAll('#', ' ')
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .every(text.contains);
  }

  List<RestaurantModel> restaurants(String query, List<RestaurantModel> all) =>
      all
          .where(
            (r) => matches(query, [
              r.name,
              r.cuisine,
              r.address,
              r.bio,
              ...r.tags,
            ]),
          )
          .toList();

  List<VideoModel> posts(String query, List<VideoModel> all) => all
      .where(
        (v) => matches(query, [
          v.dishName,
          v.restaurantName,
          v.offerText,
          ...v.tags,
        ]),
      )
      .toList();
}
