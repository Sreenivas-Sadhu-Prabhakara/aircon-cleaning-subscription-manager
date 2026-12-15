import 'package:aircon_subs/domain/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatting', () {
    test('always shows two decimals and the unit', () {
      expect(formatPesos(240000), 'PHP 2,400.00');
      expect(formatPesos(50), 'PHP 0.50');
      expect(formatPesos(0), 'PHP 0.00');
      expect(formatPesos(123456789), 'PHP 1,234,567.89');
      expect(formatPesos(-60000), '-PHP 600.00');
      expect(formatPesos(240000, withCode: false), '2,400.00');
    });

    test('round-trips through the input form', () {
      for (final centavos in <int>[0, 1, 99, 100, 240000, 123456789]) {
        expect(parsePesos(centavosToInput(centavos)), centavos);
      }
    });
  });

  group('parsing', () {
    test('accepts the shapes a technician types', () {
      expect(parsePesos('2400'), 240000);
      expect(parsePesos('2,400'), 240000);
      expect(parsePesos('2400.50'), 240050);
      expect(parsePesos('PHP 2400'), 240000);
      expect(parsePesos('P2400'), 240000);
      expect(parsePesos(' 600 '), 60000);
      expect(parsePesos('0.05'), 5);
    });

    test('rejects a third decimal place rather than rounding it away', () {
      // Dropping it silently would change the amount the household is asked
      // for, which is worse than making them retype it.
      expect(parsePesos('2400.505'), isNull);
    });

    test('rejects anything that is not an amount', () {
      for (final raw in <String>['', 'free', '-50', '2400-', '2.4.0', '..']) {
        expect(parsePesos(raw), isNull, reason: raw);
      }
    });

    test('rejects an amount past the cap', () {
      expect(parsePesos('10000000'), maxAmountCentavos);
      expect(parsePesos('10000001'), isNull);
    });
  });

  group('splitting a block price across units', () {
    test('the parts always add back up to the total', () {
      for (final total in <int>[0, 1, 99, 100, 240001, 999999]) {
        for (final parts in <int>[1, 2, 3, 7]) {
          final shares = splitEvenly(total, parts);
          expect(shares.length, parts);
          expect(
            shares.fold(0, (a, b) => a + b),
            total,
            reason: 'total $total over $parts parts',
          );
        }
      }
    });

    test('the leftover centavos go to the earliest units', () {
      expect(splitEvenly(1000, 3), <int>[334, 333, 333]);
      expect(splitEvenly(2, 3), <int>[1, 1, 0]);
    });

    test('refuses nonsense', () {
      expect(() => splitEvenly(100, 0), throwsArgumentError);
      expect(() => splitEvenly(-1, 2), throwsArgumentError);
    });
  });

  group('splitting a block price across services', () {
    test('the parts always add back up to the price', () {
      for (final total in <int>[0, 7, 100, 240000, 100001]) {
        for (final services in <int>[1, 2, 3, 4, 12]) {
          final values = serviceValues(total, services);
          expect(values.length, services);
          expect(values.fold(0, (a, b) => a + b), total);
        }
      }
    });

    test('the remainder sits on the LAST service, not the first', () {
      // So that part-way through a block the firm never counts more revenue
      // than it has delivered, and never under-states what it still owes.
      expect(serviceValues(1000, 3), <int>[333, 333, 334]);
      expect(earnedValue(1000, 3, 1), 333);
      expect(earnedValue(1000, 3, 2), 666);
      expect(earnedValue(1000, 3, 3), 1000);
    });

    test('delivering more than was bought cannot earn more than the block', () {
      expect(earnedValue(1000, 3, 4), 1000);
      expect(earnedValue(1000, 3, 0), 0);
      expect(earnedValue(1000, 3, -1), 0);
    });

    test('refuses a block with no services', () {
      expect(() => serviceValues(100, 0), throwsArgumentError);
      expect(() => serviceValues(-5, 2), throwsArgumentError);
    });
  });
}
