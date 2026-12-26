import 'package:akalt/models/restaurant_model.dart';
import 'package:akalt/utils/formatting.dart';
import 'package:akalt/utils/order_links.dart';
import 'package:flutter_test/flutter_test.dart';

RestaurantModel _restaurant({
  String? orderLink,
  Map<String, String> links = const {},
}) => RestaurantModel(
  id: 'r',
  name: 'Karak Corner',
  cuisine: 'Cafe',
  address: 'Adliya',
  orderLink: orderLink,
  referralLinks: links,
);

void main() {
  group('order links', () {
    test('local numbers get the Bahrain country code', () {
      expect(normalizePhone('3300 0000'), '97333000000');
      expect(normalizePhone('+973 3300-0000'), '97333000000');
      expect(normalizePhone('0097333000000'), '97333000000');
      expect(normalizePhone('123'), isNull);
      expect(normalizePhone(null), isNull);
    });

    test('web links work with or without https', () {
      expect(parseWebLink('talabat.com/x').toString(), 'https://talabat.com/x');
      expect(parseWebLink('https://a.bh').toString(), 'https://a.bh');
      expect(parseWebLink('javascript://alert(1)'), isNull);
      expect(parseWebLink('not a link'), isNull);
      expect(parseWebLink(''), isNull);
    });

    test('WhatsApp opens with the dish in the message', () {
      final link = orderLinksFor(
        _restaurant(links: {'whatsapp': '33000000'}),
        dishName: 'Machboos & rice',
      ).single;
      expect(link.uri.host, 'wa.me');
      expect(link.uri.path, '/97333000000');
      expect(link.uri.queryParameters['text'], contains('Machboos & rice'));
      expect(link.uri.toString(), isNot(contains('+')));
    });

    test('ordering comes first and unusable links are dropped', () {
      final links = orderLinksFor(
        _restaurant(
          orderLink: 'order.example.com',
          links: {
            'instagram': '@karak',
            'talabat': 'nope',
            'whatsapp': 'https://wa.me/97333000000',
          },
        ),
      );
      expect(links.map((l) => l.channel), [
        OrderChannel.direct,
        OrderChannel.whatsapp,
        OrderChannel.instagram,
      ]);
      expect(links.last.uri.toString(), 'https://instagram.com/karak');
    });
  });

  group('formatting', () {
    test('counts', () {
      expect(formatCount(999), '999');
      expect(formatCount(1000), '1K');
      expect(formatCount(1530), '1.5K');
      expect(formatCount(2000000), '2M');
    });

    test('prices use three decimals', () {
      expect(formatPrice(2.5), '2.500 BHD');
    });

    test('hours', () {
      expect(formatHour(0), '12 AM');
      expect(formatHour(12), '12 PM');
      expect(formatHour(19), '7 PM');
      expect(formatHour(24), '12 AM');
    });

    test('time ago', () {
      final now = DateTime(2026, 1, 10, 12);
      String ago(Duration d) => timeAgo(now.subtract(d), now);
      expect(ago(const Duration(seconds: 5)), 'now');
      expect(ago(const Duration(minutes: 5)), '5m');
      expect(ago(const Duration(hours: 5)), '5h');
      expect(ago(const Duration(days: 5)), '5d');
      expect(ago(const Duration(days: 15)), '2w');
    });

    test('tags are split, lowercased and unique', () {
      expect(parseTags('#Spicy burger, #dinner #spicy'), [
        'spicy',
        'burger',
        'dinner',
      ]);
      expect(parseTags('  '), isEmpty);
    });

    test('price validation', () {
      expect(validatePrice(''), isNull);
      expect(validatePrice('', isRequired: true), isNotNull);
      expect(validatePrice('2.500'), isNull);
      expect(validatePrice('-1'), isNotNull);
      expect(validatePrice('NaN'), isNotNull);
      expect(validatePrice('abc'), isNotNull);
    });
  });
}
