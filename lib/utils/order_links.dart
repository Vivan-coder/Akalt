import '../models/restaurant_model.dart';

enum OrderChannel { direct, whatsapp, talabat, instagram, website }

class OrderLink {
  final OrderChannel channel;
  final String label;
  final Uri uri;

  const OrderLink(this.channel, this.label, this.uri);
}

/// Accepts "talabat.com/x" as well as "https://talabat.com/x". Returns null
/// for anything that is not a web address.
Uri? parseWebLink(String? input) {
  final text = input?.trim() ?? '';
  if (text.isEmpty || text.contains(' ')) return null;
  final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
    return null;
  }
  return uri.host.contains('.') ? uri : null;
}

/// Digits only, with Bahrain's 973 added to local eight-digit numbers.
String? normalizePhone(String? input) {
  var digits = (input ?? '').replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.length == 8) digits = '973$digits';
  return digits.length >= 10 && digits.length <= 15 ? digits : null;
}

Uri? _whatsappLink(String? value, String? dishName) {
  // Older pages stored a full wa.me link instead of a number.
  if (value != null && value.contains('/')) return parseWebLink(value);
  final phone = normalizePhone(value);
  if (phone == null) return null;
  final message = dishName == null
      ? 'Hi! I found you on Akalt and would like to order.'
      : 'Hi! I saw "$dishName" on Akalt and would like to order.';
  // WhatsApp documents %20 for spaces; Uri.https would write them as +.
  return Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(message)}');
}

Uri? _instagramLink(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  if (value.contains('/')) return parseWebLink(value);
  final handle = value.trim().replaceFirst('@', '');
  return Uri.https('instagram.com', '/$handle');
}

/// Every way to reach a restaurant, ordering channels first.
List<OrderLink> orderLinksFor(RestaurantModel restaurant, {String? dishName}) {
  final links = restaurant.referralLinks;
  final candidates = [
    (OrderChannel.direct, 'Order Now', parseWebLink(restaurant.orderLink)),
    (
      OrderChannel.whatsapp,
      'WhatsApp',
      _whatsappLink(links['whatsapp'], dishName),
    ),
    (OrderChannel.talabat, 'Talabat', parseWebLink(links['talabat'])),
    (OrderChannel.instagram, 'Instagram', _instagramLink(links['instagram'])),
    (OrderChannel.website, 'Website', parseWebLink(links['website'])),
  ];
  return [
    for (final (channel, label, uri) in candidates)
      if (uri != null) OrderLink(channel, label, uri),
  ];
}
