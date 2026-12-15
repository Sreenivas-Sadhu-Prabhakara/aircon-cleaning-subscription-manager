import 'package:aircon_subs/domain/commands.dart';
import 'package:aircon_subs/domain/export.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  Book book() => Book()
    ..household(name: 'Dela Cruz, Maria')
    ..unit(label: 'Sala')
    ..unit(id: 'U2', label: 'Master bedroom')
    ..block()
    ..pay()
    ..deliver(on: '2026-02-01')
    ..referral();

  test('a field holding a comma is quoted', () {
    final csv = unitsCsv(book().viewOn('2026-06-01'));
    expect(csv, contains('"Dela Cruz, Maria"'));
  });

  test('the units file keeps paid-for and delivered in separate columns', () {
    final csv = unitsCsv(book().viewOn('2026-06-01'));
    final header = csv.split('\n').first.split(',');
    expect(header, contains('services_paid_for'));
    expect(header, contains('services_delivered'));
    expect(header, contains('services_outstanding'));
    expect(header, contains('unearned_centavos'));

    final sala = csv
        .split('\n')
        .firstWhere((line) => line.contains('Sala'))
        .split(',');
    // paid for 4, delivered 1, outstanding 3.
    expect(sala, containsAllInOrder(<String>['4', '1', '3']));
  });

  test('a unit with no history exports an empty due date, not a guess', () {
    final csv = unitsCsv(book().viewOn('2026-06-01'));
    final bedroom = csv
        .split('\n')
        .firstWhere((line) => line.contains('Master bedroom'));
    expect(bedroom, contains('No service history'));
    expect(bedroom, contains(',,'));
  });

  test('the blocks file carries every money line separately', () {
    final csv = blocksCsv(book().viewOn('2026-06-01'));
    final header = csv.split('\n').first;
    for (final column in <String>[
      'price_centavos',
      'collected_centavos',
      'earned_centavos',
      'unearned_centavos',
      'unbilled_centavos',
      'refund_due_centavos',
      'retained_on_cancellation_centavos',
    ]) {
      expect(header, contains(column));
    }
    expect(csv.split('\n')[1], contains('240000'));
  });

  test('the register file keeps superseded entries and marks them', () {
    final b = book()..correct(supersedesSeq: 4);
    final view = b.viewOn('2026-06-01');
    final csv = registerCsv(view, b.chain.events);
    final lines = csv.split('\n');
    expect(lines.length, b.chain.events.length + 1);
    expect(lines[4], contains('yes'), reason: 'entry 4 is superseded');
  });

  test('the referral file says the permission was the referrer\'s claim', () {
    final csv = referralsCsv(book().viewOn('2026-06-01'));
    expect(csv.split('\n').first, contains('referrer_confirmed_permission'));
    expect(csv, contains('Aling Baby'));
    expect(csv, contains('Dela Cruz, Maria'));
  });

  group('the household statement', () {
    test('separates paid for, delivered and owed', () {
      final text = householdStatement(book().viewOn('2026-06-01'), 'H1');
      expect(text, contains('Cleanings paid for: 4'));
      expect(text, contains('Cleanings delivered: 1'));
      expect(text, contains('Cleanings still owed to you: 3'));
      expect(
        text,
        contains(
          'Value of cleanings paid for and not yet delivered: '
          'PHP 1,800.00',
        ),
      );
    });

    test('says a unit has never been cleaned in words', () {
      final text = householdStatement(book().viewOn('2026-06-01'), 'H1');
      expect(text, contains('never - no service history'));
      expect(text, contains('no due date yet (nothing to count from)'));
    });

    test('shows a cancellation and the policy applied', () {
      final b = book()
        ..cancel(on: '2026-06-01', policy: RefundPolicy.refundUnearned);
      final text = householdStatement(b.viewOn('2026-06-02'), 'H1');
      expect(text, contains('Cancelled 1 Jun 2026'));
      expect(text, contains('Refund the unearned balance'));
      expect(text, contains('Refund due to you: PHP 1,800.00'));
    });

    test('says when nothing has been marked paid', () {
      final b = Book()
        ..household()
        ..unit()
        ..block()
        ..deliver(on: '2026-02-01');
      final text = householdStatement(b.viewOn('2026-03-01'), 'H1');
      expect(text, contains('nothing has been marked paid'));
    });

    test('a household that is not in the register says so', () {
      final text = householdStatement(book().viewOn('2026-06-01'), 'H99');
      expect(text, contains('No household with id H99'));
    });
  });

  test('every export carries the disclaimer about its own layout', () {
    expect(exportDisclaimer, contains('own working layout'));
    expect(exportDisclaimer, contains('cannot confirm a payment'));
  });
}
