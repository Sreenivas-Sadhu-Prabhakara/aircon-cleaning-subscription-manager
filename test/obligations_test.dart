/// A prepaid subscription is an obligation. These are the tests that say so.
///
/// Four cleanings paid for and two delivered means the firm owes two, and the
/// money behind those two is not revenue. Every case below checks the two
/// counts are kept apart and that the money follows the work, not the payment.
library;

import 'package:aircon_subs/domain/commands.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  Book book4x2400() => Book()
    ..household()
    ..unit()
    ..block();

  group('a prepaid block part-delivered', () {
    test('two of four cleanings: the firm still owes two', () {
      final book = book4x2400()
        ..pay()
        ..deliver(on: '2026-02-01')
        ..deliver(on: '2026-05-05');
      final view = book.viewOn('2026-06-01');
      final block = view.block('B1')!;

      expect(block.servicesPaidFor, 4);
      expect(block.servicesDelivered, 2);
      expect(block.servicesOutstanding, 2);

      // PHP 2400 over four cleanings: 600 each.
      expect(block.collectedCentavos, 240000);
      expect(block.earnedCentavos, 120000);
      expect(block.unearnedCentavos, 120000);
      expect(block.unbilledCentavos, 0);

      final totals = view.obligations;
      expect(totals.servicesPaidFor, 4);
      expect(totals.servicesDelivered, 2);
      expect(totals.servicesOutstanding, 2);
      expect(totals.earnedCentavos, 120000);
      expect(totals.unearnedCentavos, 120000);
      expect(
        totals.earnedCentavos + totals.unearnedCentavos,
        totals.collectedCentavos,
        reason: 'every peso collected is either earned or still owed as work',
      );
    });

    test('nothing delivered: the whole payment is an obligation', () {
      final book = book4x2400()..pay();
      final totals = book.viewOn('2026-02-01').obligations;
      expect(totals.earnedCentavos, 0);
      expect(totals.unearnedCentavos, 240000);
      expect(totals.servicesOutstanding, 4);
    });

    test('all four delivered: nothing is owed and all of it is earned', () {
      final book = book4x2400()..pay();
      for (final day in <String>[
        '2026-02-01',
        '2026-05-01',
        '2026-08-01',
        '2026-11-01',
      ]) {
        book.deliver(on: day);
      }
      final totals = book.viewOn('2026-12-01').obligations;
      expect(totals.servicesOutstanding, 0);
      expect(totals.earnedCentavos, 240000);
      expect(totals.unearnedCentavos, 0);
    });

    test('the odd centavo lands on the last cleaning, not the first', () {
      final book = Book()
        ..household()
        ..unit()
        ..block(priceCentavos: 100001, services: 3)
        ..pay(amountCentavos: 100001);
      final view = book.viewOn('2026-02-01');
      expect(view.block('B1')!.earnedCentavos, 0);

      book.deliver(on: '2026-02-01');
      expect(book.viewOn('2026-03-01').block('B1')!.earnedCentavos, 33333);

      book
        ..deliver(on: '2026-03-01')
        ..deliver(on: '2026-04-01');
      final done = book.viewOn('2026-05-01').block('B1')!;
      expect(done.earnedCentavos, 100001);
      expect(done.unearnedCentavos, 0);
    });
  });

  group('a cancellation mid-block', () {
    Book partDelivered() => book4x2400()
      ..pay()
      ..deliver(on: '2026-02-01')
      ..deliver(on: '2026-05-05');

    test('refund the unearned balance: PHP 1200 owed back', () {
      final book = partDelivered()
        ..cancel(on: '2026-06-01', policy: RefundPolicy.refundUnearned);
      final view = book.viewOn('2026-06-10');
      final block = view.block('B1')!;

      expect(block.servicesOutstanding, 0, reason: 'no work is owed any more');
      expect(block.servicesWrittenOff, 2);
      expect(block.refundDueCentavos, 120000);
      expect(block.retainedOnCancellationCentavos, 0);

      final totals = view.obligations;
      expect(
        totals.unearnedCentavos,
        0,
        reason: 'it is a refund now, not work',
      );
      expect(totals.refundDueCentavos, 120000);
      expect(totals.earnedCentavos, 120000);
    });

    test('forfeited under the firm terms: nothing owed back, and said so', () {
      final book = partDelivered()
        ..cancel(on: '2026-06-01', policy: RefundPolicy.forfeitUnearned);
      final view = book.viewOn('2026-06-10');
      final block = view.block('B1')!;

      expect(block.refundDueCentavos, 0);
      expect(
        block.retainedOnCancellationCentavos,
        120000,
        reason:
            'money kept for work never delivered is shown under its own '
            'name and never counted as earned',
      );
      expect(view.obligations.earnedCentavos, 120000);
    });

    test('an amount agreed with the household', () {
      final book = partDelivered()
        ..cancel(
          on: '2026-06-01',
          policy: RefundPolicy.agreedAmount,
          agreedRefundCentavos: 50000,
        );
      final block = book.viewOn('2026-06-10').block('B1')!;
      expect(block.refundDueCentavos, 50000);
      expect(block.retainedOnCancellationCentavos, 70000);
    });

    test('the refund is only settled when it is marked handed back', () {
      final book = partDelivered()
        ..cancel(on: '2026-06-01', policy: RefundPolicy.refundUnearned);
      expect(book.viewOn('2026-06-10').obligations.refundDueCentavos, 120000);

      book.refund(amountCentavos: 60000, on: '2026-06-11');
      expect(book.viewOn('2026-06-12').obligations.refundDueCentavos, 60000);

      book.refund(amountCentavos: 60000, on: '2026-06-20');
      final totals = book.viewOn('2026-06-21').obligations;
      expect(totals.refundDueCentavos, 0);
      expect(totals.refundedCentavos, 120000);
    });

    test('cancelling before anything was delivered owes the lot back', () {
      final book = book4x2400()
        ..pay()
        ..cancel(on: '2026-02-01', policy: RefundPolicy.refundUnearned);
      final block = book.viewOn('2026-02-02').block('B1')!;
      expect(block.servicesWrittenOff, 4);
      expect(block.refundDueCentavos, 240000);
      expect(block.earnedCentavos, 0);
    });

    test('a cancelled unpaid block owes nothing back', () {
      final book = book4x2400()
        ..cancel(on: '2026-02-01', policy: RefundPolicy.refundUnearned);
      final block = book.viewOn('2026-02-02').block('B1')!;
      expect(block.refundDueCentavos, 0);
      expect(block.servicesWrittenOff, 4);
    });
  });

  group('a unit added in the middle of a subscription', () {
    test('does not touch the obligations that already exist', () {
      final book = book4x2400()
        ..pay()
        ..deliver(on: '2026-02-01');
      final before = book.viewOn('2026-03-01');
      final beforeUnit = before.unitState('U1');

      book.unit(id: 'U2', label: 'Master bedroom', addedOn: '2026-03-01');
      final after = book.viewOn('2026-03-02');
      final afterUnit = after.unitState('U1');

      expect(afterUnit.servicesPaidFor, beforeUnit.servicesPaidFor);
      expect(afterUnit.servicesOutstanding, beforeUnit.servicesOutstanding);
      expect(afterUnit.nextDueOn, beforeUnit.nextDueOn);
      expect(
        after.obligations.unearnedCentavos,
        before.obligations.unearnedCentavos,
      );
    });

    test('the new unit carries nothing until a block is bought for it', () {
      final book = book4x2400()
        ..pay()
        ..unit(id: 'U2', label: 'Master bedroom', addedOn: '2026-03-01');
      final newUnit = book.viewOn('2026-03-02').unitState('U2');

      expect(newUnit.servicesPaidFor, 0);
      expect(newUnit.servicesOutstanding, 0);
      expect(newUnit.lastServiceOn, isNull);
      expect(
        newUnit.nextDueOn,
        isNull,
        reason: 'a unit with no cleaning has nothing to count a due date from',
      );

      book.block(id: 'B2', unitId: 'U2', services: 2, priceCentavos: 120000);
      final view = book.viewOn('2026-03-03');
      expect(view.unitState('U2').servicesOutstanding, 2);
      expect(view.unitState('U1').servicesOutstanding, 4);
      expect(view.obligations.servicesOutstanding, 6);
    });

    test('one household block split across two units adds back up', () {
      // The UI sells one block per unit and splits the price; 1000.01 over two
      // units is 500.01 and 500.00.
      final book = Book()
        ..household()
        ..unit()
        ..unit(id: 'U2', label: 'Kwarto')
        ..block(id: 'B1', unitId: 'U1', services: 2, priceCentavos: 50001)
        ..block(id: 'B2', unitId: 'U2', services: 2, priceCentavos: 50000);
      final view = book.viewOn('2026-02-01');
      expect(
        view.blocks.fold(0, (sum, b) => sum + b.block.priceCentavos),
        100001,
      );
    });
  });

  group('a cleaning delivered with no payment recorded', () {
    test('a block nobody has paid for shows the work as unbilled', () {
      final book = book4x2400()..deliver(on: '2026-02-01');
      final view = book.viewOn('2026-03-01');
      final block = view.block('B1')!;

      expect(block.collectedCentavos, 0);
      expect(block.earnedCentavos, 60000);
      expect(block.unbilledCentavos, 60000);
      expect(block.unearnedCentavos, 0);
      expect(block.deliveredWithNothingPaid, isTrue);

      final totals = view.obligations;
      expect(totals.unbilledCentavos, 60000);
      expect(totals.collectedCentavos, 0);
    });

    test('a cleaning outside any block is counted and surfaced', () {
      final book = Book()
        ..household()
        ..unit()
        ..deliver(unitId: 'U1', blockId: '', on: '2026-02-01');
      final view = book.viewOn('2026-03-01');

      expect(view.obligations.deliveriesNotCovered, 1);
      expect(view.obligations.servicesPaidFor, 0);
      expect(view.obligations.servicesDelivered, 1);
      expect(view.unitState('U1').deliveriesNotCovered, 1);
      expect(view.deliveries.single.isCovered, isFalse);
    });

    test('more cleanings than the block holds is reported, not swallowed', () {
      final book = book4x2400()..pay(amountCentavos: 240000);
      for (final day in <String>[
        '2026-02-01',
        '2026-03-01',
        '2026-04-01',
        '2026-05-01',
        '2026-06-01',
      ]) {
        book.deliver(on: day);
      }
      final view = book.viewOn('2026-07-01');
      expect(view.block('B1')!.isOverDelivered, isTrue);
      expect(view.issues, isNotEmpty);
      expect(view.issues.first, contains('B1'));
      expect(
        view.block('B1')!.earnedCentavos,
        240000,
        reason: 'the block cannot earn more than it was sold for',
      );
    });
  });

  group('corrections', () {
    test('a superseded block stops counting, and stays in the register', () {
      final book = book4x2400()..pay();
      expect(book.viewOn('2026-02-01').obligations.servicesPaidFor, 4);

      // Entry 3 is the block purchase.
      book.correct(supersedesSeq: 3, reason: 'Sold against the wrong unit');
      final view = book.viewOn('2026-02-02');

      expect(view.obligations.servicesPaidFor, 0);
      expect(view.supersededSeqs, contains(3));
      expect(
        book.chain.events.length,
        5,
        reason: 'the entry is still there - nothing is ever removed',
      );
      expect(view.issues, isNotEmpty, reason: 'the payment now has no block');
    });

    test('there is no way to edit or remove an entry', () {
      final book = book4x2400();
      final before = book.chain.events.length;
      book.correct(supersedesSeq: 1);
      expect(book.chain.events.length, before + 1);
      expect(book.chain.events.first.seq, 1);
    });
  });

  group('referrals', () {
    test('are kept apart from customers', () {
      final book = book4x2400()..referral();
      final view = book.viewOn('2026-02-01');
      expect(view.households.length, 1);
      expect(view.referrals.length, 1);
      expect(view.referralsFrom('H1').single.name, 'Aling Baby');
      expect(
        view.households.any((h) => h.name == 'Aling Baby'),
        isFalse,
        reason: 'a referred person is not a customer',
      );
    });

    test('a number is not recorded without the referrer confirming', () {
      expect(
        () => Commands.referralCaptured(
          referralId: 'R1',
          referrerHouseholdId: 'H1',
          name: 'Aling Baby',
          phone: '09181234567',
          permissionConfirmed: false,
          note: '',
        ),
        throwsArgumentError,
      );
    });
  });
}
