/// Scheduling is per unit, not per household.
///
/// One home can have three aircon units on three different cycles, and each
/// one's due date is counted from its own last cleaning. These tests pin the
/// rules, including the two that are easy to get quietly wrong: a unit that has
/// never been cleaned, and a cycle changed in the middle of a subscription.
library;

import 'package:aircon_subs/domain/replay.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  group('a unit that has never been cleaned', () {
    test('has no due date, and that is not the same as nothing being due', () {
      final book = Book()
        ..household()
        ..unit(addedOn: '2026-01-01')
        ..block()
        ..pay();
      final state = book.viewOn('2026-06-01').unitState('U1');

      expect(state.lastServiceOn, isNull);
      expect(state.nextDueOn, isNull);
      expect(state.status, DueStatus.noServiceHistory);
      expect(state.daysOverdue, 0);

      // The distinction that matters: nothing is scheduled, and four cleanings
      // are owed.
      expect(state.servicesOutstanding, 4);
      expect(state.unearnedCentavos, 240000);
      expect(
        state.status.explanation,
        contains('not the same as nothing being due'),
      );
    });

    test('is listed above units that are merely current', () {
      final book = Book()
        ..household()
        ..unit(id: 'U1', label: 'Cleaned once')
        ..unit(id: 'U2', label: 'Never cleaned')
        ..deliver(unitId: 'U1', blockId: '', on: '2026-05-20');
      final order = book
          .viewOn('2026-06-01')
          .unitsByUrgency
          .map((s) => s.unit.id)
          .toList();
      expect(order, <String>['U2', 'U1']);
    });

    test('a retired unit is never due', () {
      final book = Book()
        ..household()
        ..unit()
        ..deliver(unitId: 'U1', blockId: '', on: '2026-01-10')
        ..retire(on: '2026-02-01');
      final state = book.viewOn('2026-12-01').unitState('U1');
      expect(state.status, DueStatus.retired);
      expect(state.nextDueOn, isNull);
    });
  });

  group('the cycle runs from the actual cleaning', () {
    test('ninety days after the last clean', () {
      final book = Book()
        ..household()
        ..unit(intervalDays: 90)
        ..block()
        ..pay()
        ..deliver(on: '2026-02-01');
      final state = book.viewOn('2026-03-01').unitState('U1');

      expect(state.lastServiceOn, d('2026-02-01'));
      expect(state.nextDueOn, d('2026-05-02'));
      expect(state.status, DueStatus.current);
    });

    test('a unit cleaned early moves its whole cycle forward', () {
      final book = Book()
        ..household()
        ..unit(intervalDays: 90)
        ..block()
        ..pay()
        ..deliver(on: '2026-02-01');
      expect(
        book.viewOn('2026-03-01').unitState('U1').nextDueOn,
        d('2026-05-02'),
      );

      // Cleaned on 15 April, more than two weeks before it was due.
      book.deliver(on: '2026-04-15');
      final state = book.viewOn('2026-04-16').unitState('U1');
      expect(state.lastServiceOn, d('2026-04-15'));
      expect(
        state.nextDueOn,
        d('2026-07-14'),
        reason:
            'counted from the day it was actually cleaned, not from the '
            'date it had been scheduled for',
      );
      expect(state.servicesDelivered, 2);
    });

    test('due soon, overdue and the days overdue', () {
      final book = Book()
        ..household()
        ..unit(intervalDays: 90)
        ..deliver(unitId: 'U1', blockId: '', on: '2026-02-01');

      expect(
        book.viewOn('2026-04-01').unitState('U1').status,
        DueStatus.current,
      );
      expect(
        book.viewOn('2026-04-20', dueSoonDays: 14).unitState('U1').status,
        DueStatus.dueSoon,
      );
      expect(
        book.viewOn('2026-05-02').unitState('U1').status,
        DueStatus.dueSoon,
      );
      final late = book.viewOn('2026-05-12').unitState('U1');
      expect(late.status, DueStatus.overdue);
      expect(late.daysOverdue, 10);
    });
  });

  group('a household with units on different cycles', () {
    test('one overdue and one current, at the same time', () {
      final book = Book()
        ..household()
        ..unit(id: 'U1', label: 'Sala', intervalDays: 90)
        ..unit(id: 'U2', label: 'Master bedroom', intervalDays: 90)
        ..deliver(unitId: 'U1', blockId: '', on: '2026-01-20')
        ..deliver(unitId: 'U2', blockId: '', on: '2026-09-10');
      final view = book.viewOn('2026-10-01');

      final sala = view.unitState('U1');
      final bedroom = view.unitState('U2');
      expect(sala.nextDueOn, d('2026-04-20'));
      expect(sala.status, DueStatus.overdue);
      expect(bedroom.nextDueOn, d('2026-12-09'));
      expect(bedroom.status, DueStatus.current);

      expect(
        view.unitsByUrgency.first.unit.id,
        'U1',
        reason: 'the overdue unit comes first',
      );
      expect(view.unitsOf('H1').length, 2);
    });

    test('each unit keeps its own cycle length', () {
      final book = Book()
        ..household()
        ..unit(id: 'U1', label: 'Kitchen', intervalDays: 45)
        ..unit(id: 'U2', label: 'Guest room', intervalDays: 180)
        ..deliver(unitId: 'U1', blockId: '', on: '2026-03-01')
        ..deliver(unitId: 'U2', blockId: '', on: '2026-03-01');
      final view = book.viewOn('2026-03-02');
      expect(view.unitState('U1').intervalDaysInForce, 45);
      expect(view.unitState('U2').intervalDaysInForce, 180);
      expect(view.unitState('U1').nextDueOn, d('2026-04-15'));
      expect(view.unitState('U2').nextDueOn, d('2026-08-28'));
    });
  });

  group('a cycle changed in the middle of a subscription', () {
    Book bookWithChange() => Book()
      ..household()
      ..unit(intervalDays: 90)
      ..block()
      ..pay()
      ..deliver(on: '2026-02-01')
      ..changeCycle(intervalDays: 60, effectiveOn: '2026-03-01');

    test('does not move the due date already worked out', () {
      final state = bookWithChange().viewOn('2026-03-15').unitState('U1');
      expect(
        state.nextDueOn,
        d('2026-05-02'),
        reason:
            'the cycle in force on the day of the last cleaning is the one '
            'that date was worked out from; changing it cannot silently pull '
            'the appointment forward',
      );
      expect(state.intervalDaysInForce, 90);
    });

    test('says out loud that the new cycle is waiting', () {
      final state = bookWithChange().viewOn('2026-03-15').unitState('U1');
      expect(state.pendingIntervalDays, 60);
      expect(state.intervalDaysFromNextService, 60);
    });

    test('applies from the next cleaning onwards', () {
      final book = bookWithChange()..deliver(on: '2026-05-02');
      final state = book.viewOn('2026-05-03').unitState('U1');
      expect(state.intervalDaysInForce, 60);
      expect(state.nextDueOn, d('2026-07-01'));
      expect(state.pendingIntervalDays, isNull);
    });

    test('leaves the obligation counts alone', () {
      final before = Book()
        ..household()
        ..unit(intervalDays: 90)
        ..block()
        ..pay()
        ..deliver(on: '2026-02-01');
      final countsBefore = before.viewOn('2026-03-15').obligations;

      before.changeCycle(intervalDays: 60, effectiveOn: '2026-03-01');
      final countsAfter = before.viewOn('2026-03-15').obligations;

      expect(countsAfter.servicesPaidFor, countsBefore.servicesPaidFor);
      expect(countsAfter.servicesOutstanding, countsBefore.servicesOutstanding);
      expect(countsAfter.unearnedCentavos, countsBefore.unearnedCentavos);
    });

    test('a change dated before the last cleaning does apply to it', () {
      final book = Book()
        ..household()
        ..unit(intervalDays: 90)
        ..changeCycle(intervalDays: 60, effectiveOn: '2026-01-15')
        ..deliver(unitId: 'U1', blockId: '', on: '2026-02-01');
      final state = book.viewOn('2026-02-02').unitState('U1');
      expect(state.intervalDaysInForce, 60);
      expect(state.nextDueOn, d('2026-04-02'));
      expect(state.pendingIntervalDays, isNull);
    });
  });
}
