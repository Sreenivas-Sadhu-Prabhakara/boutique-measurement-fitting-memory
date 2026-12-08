import 'package:flutter_test/flutter_test.dart';
import 'package:sukat/domain/dates.dart';
import 'package:sukat/domain/money.dart';
import 'package:sukat/domain/recall.dart';

void main() {
  group('money', () {
    test('Indian and western grouping', () {
      expect(formatMoney(1234567, Currency.inr), '₹12,345.67');
      expect(formatMoney(12345678900, Currency.inr), '₹12,34,56,789.00');
      expect(formatMoney(12345678900, Currency.php), '₱123,456,789.00');
      expect(formatMoney(5, Currency.php), '₱0.05');
      expect(formatMoney(-150, Currency.inr), '−₹1.50');
    });

    test('parsing typed amounts', () {
      expect(parseMoney('1250'), 125000);
      expect(parseMoney('1,250.5'), 125050);
      expect(parseMoney('₹1,250.50'), 125050);
      expect(parseMoney('₱ 99.99'), 9999);
      expect(parseMoney('Rs.500'), 50000);
      expect(parseMoney('1.234'), isNull);
      expect(parseMoney('-5'), isNull);
      expect(parseMoney('abc'), isNull);
      expect(parseMoney('100000001'), isNull, reason: 'above the cap');
    });

    test('rates in basis points', () {
      expect(parseRate('12'), 1200);
      expect(parseRate('2.5'), 250);
      expect(parseRate('0.25'), 25);
      expect(parseRate('101'), isNull);
      expect(formatRate(1200), '12');
      expect(formatRate(250), '2.5');
      expect(formatRate(25), '0.25');
    });
  });

  group('dates', () {
    test('adding months clamps the day', () {
      expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
      expect(addMonths(DateTime(2028, 1, 31), 1), DateTime(2028, 2, 29));
      expect(addMonths(DateTime(2026, 11, 15), 3), DateTime(2027, 2, 15));
    });

    test('iso round trip and rejection of impossible dates', () {
      expect(parseIsoDate('2026-12-08'), DateTime(2026, 12, 8));
      expect(isoDate(DateTime(2026, 3, 5)), '2026-03-05');
      expect(parseIsoDate('2026-02-30'), isNull);
      expect(parseIsoDate(42), isNull);
    });

    test('staleness is a calendar-month boundary', () {
      final taken = DateTime(2025, 12, 8);
      expect(isStale(taken, DateTime(2026, 12, 7), 12), isFalse);
      expect(isStale(taken, DateTime(2026, 12, 8), 12), isTrue);
      expect(isStale(taken, DateTime(2040, 1, 1), 0), isFalse);
    });

    test('ages read naturally', () {
      final today = DateTime(2026, 12, 8);
      expect(formatAge(today, today), 'today');
      expect(formatAge(DateTime(2026, 12, 7), today), 'yesterday');
      expect(formatAge(DateTime(2026, 11, 20), today), '18 days ago');
      expect(formatAge(DateTime(2026, 9, 8), today), '3 months ago');
      expect(formatAge(DateTime(2023, 12, 8), today), '3 years ago');
    });
  });
}
