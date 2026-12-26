/// Bahraini dinar has three decimal places.
String formatPrice(double price) => '${price.toStringAsFixed(3)} BHD';

String formatCount(int count) {
  String short(double value, String unit) {
    final text = value.toStringAsFixed(1);
    return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}'
        '$unit';
  }

  if (count >= 1000000) return short(count / 1000000, 'M');
  if (count >= 1000) return short(count / 1000, 'K');
  return '$count';
}

String timeAgo(DateTime date, [DateTime? now]) {
  final elapsed = (now ?? DateTime.now()).difference(date);
  if (elapsed.inMinutes < 1) return 'now';
  if (elapsed.inHours < 1) return '${elapsed.inMinutes}m';
  if (elapsed.inDays < 1) return '${elapsed.inHours}h';
  if (elapsed.inDays < 7) return '${elapsed.inDays}d';
  if (elapsed.inDays < 365) return '${elapsed.inDays ~/ 7}w';
  return '${elapsed.inDays ~/ 365}y';
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String formatDay(DateTime date) => '${date.day} ${_months[date.month - 1]}';

/// 19 becomes "7 PM".
String formatHour(int hour) {
  final h = hour % 24;
  return '${h % 12 == 0 ? 12 : h % 12} ${h < 12 ? 'AM' : 'PM'}';
}

/// "#Spicy burger, #dinner" becomes [spicy, burger, dinner].
List<String> parseTags(String input) => input
    .toLowerCase()
    .split(RegExp(r'[\s,#]+'))
    .where((tag) => tag.isNotEmpty)
    .toSet()
    .take(10)
    .toList();

String? validatePrice(String? value, {bool isRequired = false}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return isRequired ? 'Enter a price' : null;
  final price = double.tryParse(text);
  return price != null && price >= 0 && price < 10000
      ? null
      : 'Enter a price like 2.500';
}
