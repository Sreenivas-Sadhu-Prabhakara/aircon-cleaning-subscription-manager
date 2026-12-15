/// Replaying the register into everything the app shows.
///
/// Nothing here is stored. Every count, every balance and every due date in
/// this app is produced by walking the events in order, each time they are
/// needed. There is no running total to drift, and correcting a mistake is a
/// new entry rather than a changed one.
///
/// The two facts this file exists to keep apart:
///
/// * **services paid for** - cleanings a household handed money over for;
/// * **services delivered** - cleanings a technician actually performed.
///
/// Their difference is an obligation the firm owes, and the money behind it is
/// not revenue. A dashboard that adds the two together is the defect this
/// whole design is shaped around.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'chain.dart';
import 'commands.dart';
import 'dates.dart';
import 'events.dart';
import 'money.dart';

/// A household the firm cleans for.
class Household {
  const Household({
    required this.id,
    required this.name,
    required this.phone,
    required this.address,
    required this.seq,
  });

  final String id;
  final String name;
  final String phone;
  final String address;

  /// The register entry that added this household.
  final int seq;
}

/// One aircon unit. Scheduling in this app happens here and nowhere else: a
/// home with three units has three cycles, because they were installed at
/// different times and get dirty at different rates.
class ServiceUnit {
  const ServiceUnit({
    required this.id,
    required this.householdId,
    required this.label,
    required this.machine,
    required this.initialIntervalDays,
    required this.addedOn,
    required this.seq,
    this.retiredOn,
    this.retiredReason = '',
  });

  final String id;
  final String householdId;

  /// Where it is, in the household's own words: "Sala", "Master bedroom".
  final String label;

  /// What it is, free text: "split type 1.5HP", "window 0.75HP".
  final String machine;

  /// The cycle this unit was taken on at.
  final int initialIntervalDays;

  /// The day it came under the firm's care. Not a service.
  final DateTime addedOn;
  final int seq;

  /// Set once the unit is out of service. A retired unit is never "due".
  final DateTime? retiredOn;
  final String retiredReason;

  bool get isRetired => retiredOn != null;

  ServiceUnit retire(DateTime on, String reason) => ServiceUnit(
    id: id,
    householdId: householdId,
    label: label,
    machine: machine,
    initialIntervalDays: initialIntervalDays,
    addedOn: addedOn,
    seq: seq,
    retiredOn: on,
    retiredReason: reason,
  );
}

/// A prepaid block: so many cleanings for one unit, bought in advance.
class Block {
  const Block({
    required this.id,
    required this.householdId,
    required this.unitId,
    required this.services,
    required this.priceCentavos,
    required this.purchasedOn,
    required this.seq,
    this.note = '',
    this.cancelledOn,
    this.policy,
    this.agreedRefundCentavos = 0,
    this.cancelReason = '',
  });

  final String id;
  final String householdId;
  final String unitId;

  /// Cleanings bought. The obligation, in units of work.
  final int services;

  /// What the household was charged for the whole block, in centavos.
  final int priceCentavos;

  final DateTime purchasedOn;
  final int seq;
  final String note;

  final DateTime? cancelledOn;
  final RefundPolicy? policy;
  final int agreedRefundCentavos;
  final String cancelReason;

  bool get isCancelled => cancelledOn != null;

  Block cancel({
    required DateTime on,
    required RefundPolicy policy,
    required int agreedRefundCentavos,
    required String reason,
  }) => Block(
    id: id,
    householdId: householdId,
    unitId: unitId,
    services: services,
    priceCentavos: priceCentavos,
    purchasedOn: purchasedOn,
    seq: seq,
    note: note,
    cancelledOn: on,
    policy: policy,
    agreedRefundCentavos: agreedRefundCentavos,
    cancelReason: reason,
  );
}

/// Somebody stating that money arrived. Never a wallet confirming it.
class Payment {
  const Payment({
    required this.seq,
    required this.blockId,
    required this.amountCentavos,
    required this.method,
    required this.reference,
    required this.markedBy,
    required this.paidOn,
    required this.recordedAt,
  });

  final int seq;
  final String blockId;
  final int amountCentavos;
  final PaymentMethod method;

  /// The reference the person entered - a GCash or Maya reference number, a
  /// receipt number, "cash to Nards". Required, so a "paid" can be chased.
  final String reference;

  /// Who pressed the button. Required, for the same reason.
  final String markedBy;

  /// The day that person says the money was handed over.
  final DateTime paidOn;

  /// The device clock when the claim was recorded. A different fact.
  final DateTime recordedAt;
}

/// A cleaning that actually happened.
class Delivery {
  const Delivery({
    required this.seq,
    required this.unitId,
    required this.blockId,
    required this.deliveredOn,
    required this.technician,
    required this.note,
    required this.recordedAt,
  });

  final int seq;
  final String unitId;

  /// The prepaid block this clean was drawn from, or empty when it was not
  /// covered by one.
  final String blockId;

  final DateTime deliveredOn;
  final String technician;
  final String note;
  final DateTime recordedAt;

  bool get isCovered => blockId.isNotEmpty;
}

/// Money handed back, marked paid by a person, same as any other payment.
class Refund {
  const Refund({
    required this.seq,
    required this.blockId,
    required this.amountCentavos,
    required this.method,
    required this.reference,
    required this.markedBy,
    required this.paidOn,
  });

  final int seq;
  final String blockId;
  final int amountCentavos;
  final PaymentMethod method;
  final String reference;
  final String markedBy;
  final DateTime paidOn;
}

/// A phone number a customer supplied for somebody else.
///
/// Kept in its own list, never mixed into [Household]: the person named here
/// is not a customer, has no relationship with the firm, and gave the firm
/// nothing. See README > Referrals and the Data Privacy Act.
class Referral {
  const Referral({
    required this.seq,
    required this.id,
    required this.referrerHouseholdId,
    required this.name,
    required this.phone,
    required this.permissionConfirmed,
    required this.note,
    required this.recordedAt,
  });

  final int seq;
  final String id;

  /// The customer who supplied the number. Recorded because the firm will need
  /// to say where it came from.
  final String referrerHouseholdId;

  final String name;
  final String phone;

  /// Whether the referrer stated that this person agreed to be contacted.
  ///
  /// The form refuses to record a number without it, so in a register this app
  /// wrote it is always `true`. It is read back rather than assumed, so that a
  /// hand-edited file cannot have the app claim a consent nobody gave.
  final bool permissionConfirmed;

  final String note;
  final DateTime recordedAt;
}

/// A change to one unit's cleaning cycle, from a day the operator chose.
class IntervalChange {
  const IntervalChange({
    required this.seq,
    required this.unitId,
    required this.intervalDays,
    required this.effectiveOn,
    required this.reason,
  });

  final int seq;
  final String unitId;
  final int intervalDays;
  final DateTime effectiveOn;
  final String reason;
}

/// Where one unit stands today.
enum DueStatus {
  /// Out of service. Never due.
  retired('Retired', 'This unit is out of service.'),

  /// **Never cleaned by this firm.** This is not "nothing due": there is no
  /// last service to count 90 days from, so there is no due date at all. If
  /// the household has paid for cleanings on this unit, every one of them is
  /// still owed.
  noServiceHistory(
    'No service history',
    'This unit has never been cleaned by this firm, so it has no due date '
        'yet - which is not the same as nothing being due.',
  ),

  /// Past its due date.
  overdue('Overdue', 'The due date for this unit has passed.'),

  /// Due within the window set in settings.
  dueSoon('Due soon', 'This unit falls due inside the reminder window.'),

  /// Cleaned, and the next one is further off than the reminder window.
  current('Current', 'This unit was cleaned and is not due yet.');

  const DueStatus(this.label, this.explanation);

  final String label;
  final String explanation;
}

/// A block with its delivery and money position worked out.
class BlockState {
  BlockState({
    required this.block,
    required this.servicesDelivered,
    required this.collectedCentavos,
    required this.refundedCentavos,
  });

  final Block block;

  /// Cleanings drawn against this block.
  final int servicesDelivered;

  /// Money a person has marked paid against this block.
  final int collectedCentavos;

  /// Money a person has marked refunded against this block.
  final int refundedCentavos;

  int get servicesPaidFor => block.services;

  /// Cleanings bought and not yet delivered. Zero once cancelled - after a
  /// cancellation the firm no longer owes the work, it owes whatever the
  /// policy says about the money.
  int get servicesOutstanding => block.isCancelled
      ? 0
      : (servicesPaidFor - servicesDelivered).clamp(0, servicesPaidFor);

  /// Cleanings bought that will now never be delivered, after cancellation.
  int get servicesWrittenOff => block.isCancelled
      ? (servicesPaidFor - servicesDelivered).clamp(0, servicesPaidFor)
      : 0;

  /// More cleanings were recorded against this block than it holds. Surfaced,
  /// not swallowed.
  bool get isOverDelivered => servicesDelivered > servicesPaidFor;

  /// The value of the cleanings actually delivered. The only figure in this
  /// app that may be called revenue.
  int get earnedCentavos =>
      earnedValue(block.priceCentavos, block.services, servicesDelivered);

  /// Money held for work not yet done. An obligation, not revenue.
  int get unearnedCentavos {
    final held = collectedCentavos - earnedCentavos;
    return held > 0 ? held : 0;
  }

  /// Work delivered that no money has been marked paid for.
  int get unbilledCentavos {
    final short = earnedCentavos - collectedCentavos;
    return short > 0 ? short : 0;
  }

  /// What the applied cancellation policy says is owed back, before any refund
  /// already marked paid.
  int get refundDueGrossCentavos {
    if (!block.isCancelled) return 0;
    switch (block.policy ?? RefundPolicy.agreedAmount) {
      case RefundPolicy.refundUnearned:
        return unearnedCentavos;
      case RefundPolicy.forfeitUnearned:
        return 0;
      case RefundPolicy.agreedAmount:
        return block.agreedRefundCentavos;
    }
  }

  /// Still to hand back.
  int get refundDueCentavos {
    final left = refundDueGrossCentavos - refundedCentavos;
    return left > 0 ? left : 0;
  }

  /// Money kept although the work was not delivered, because the policy
  /// applied at cancellation said so. Shown under its own name and never
  /// counted as earned.
  int get retainedOnCancellationCentavos {
    if (!block.isCancelled) return 0;
    final kept = unearnedCentavos - refundDueGrossCentavos;
    return kept > 0 ? kept : 0;
  }

  /// `true` when work has been delivered against this block and nobody has
  /// marked a single peso paid.
  bool get deliveredWithNothingPaid =>
      servicesDelivered > 0 && collectedCentavos == 0;
}

/// Where one unit stands: its cycle, its history and what is owed on it.
class UnitState {
  UnitState({
    required this.unit,
    required this.household,
    required this.blocks,
    required this.deliveries,
    required this.intervalChanges,
    required this.asOf,
    required this.dueSoonDays,
  });

  final ServiceUnit unit;
  final Household? household;

  /// This unit's blocks, oldest purchase first.
  final List<BlockState> blocks;

  /// This unit's cleanings, most recent day first.
  final List<Delivery> deliveries;

  final List<IntervalChange> intervalChanges;
  final DateTime asOf;
  final int dueSoonDays;

  /// The day of the most recent cleaning, or `null` if there has never been
  /// one.
  DateTime? get lastServiceOn =>
      deliveries.isEmpty ? null : deliveries.first.deliveredOn;

  /// The cycle in force on [on]: the most recent change effective on or before
  /// that day, otherwise the cycle the unit was taken on at.
  int intervalDaysOn(DateTime on) {
    var days = unit.initialIntervalDays;
    for (final change in intervalChanges) {
      if (!change.effectiveOn.isAfter(civilDate(on))) {
        days = change.intervalDays;
      }
    }
    return days;
  }

  /// The cycle the current due date was worked out from.
  ///
  /// **It is read on the day of the last clean, not today.** Changing the
  /// cycle therefore never moves a due date that has already been worked out -
  /// the change applies from the next cleaning. See
  /// [intervalDaysFromNextService].
  int get intervalDaysInForce {
    final last = lastServiceOn;
    return last == null ? intervalDaysOn(asOf) : intervalDaysOn(last);
  }

  /// The cycle the next clean will be counted on.
  int get intervalDaysFromNextService => intervalDaysOn(asOf);

  /// Set when a cycle change is waiting for the next clean to take effect, so
  /// the UI can say so rather than let it happen silently.
  int? get pendingIntervalDays =>
      intervalDaysFromNextService == intervalDaysInForce
      ? null
      : intervalDaysFromNextService;

  /// The day this unit next falls due, or `null` when it has no service
  /// history (and so nothing to count from) or has been retired.
  DateTime? get nextDueOn {
    if (unit.isRetired) return null;
    final last = lastServiceOn;
    if (last == null) return null;
    return addDays(last, intervalDaysInForce);
  }

  DueStatus get status {
    if (unit.isRetired) return DueStatus.retired;
    final due = nextDueOn;
    if (due == null) return DueStatus.noServiceHistory;
    final days = daysBetween(asOf, due);
    if (days < 0) return DueStatus.overdue;
    if (days <= dueSoonDays) return DueStatus.dueSoon;
    return DueStatus.current;
  }

  /// Days past the due date; zero unless [status] is [DueStatus.overdue].
  int get daysOverdue {
    final due = nextDueOn;
    if (due == null) return 0;
    final days = daysBetween(asOf, due);
    return days < 0 ? -days : 0;
  }

  int get servicesPaidFor =>
      blocks.fold(0, (sum, b) => sum + b.servicesPaidFor);

  int get servicesDelivered => deliveries.length;

  /// Cleanings this household has paid for on this unit and not received.
  int get servicesOutstanding =>
      blocks.fold(0, (sum, b) => sum + b.servicesOutstanding);

  /// Cleanings performed on this unit that were not drawn from a prepaid
  /// block.
  int get deliveriesNotCovered => deliveries.where((d) => !d.isCovered).length;

  /// The one line that must never be mistaken for revenue.
  int get unearnedCentavos =>
      blocks.fold(0, (sum, b) => sum + b.unearnedCentavos);

  /// Blocks still open, oldest first: where the next cleaning should be drawn
  /// from. **First bought, first used** - stated here, and the only rule the
  /// app applies.
  List<BlockState> get openBlocks =>
      blocks.where((b) => b.servicesOutstanding > 0).toList();
}

/// The firm-wide position. Every figure here is a different kind of money and
/// is labelled as one; none of them is "revenue" except [earnedCentavos].
class Obligations {
  const Obligations({
    required this.collectedCentavos,
    required this.earnedCentavos,
    required this.unearnedCentavos,
    required this.unbilledCentavos,
    required this.refundDueCentavos,
    required this.refundedCentavos,
    required this.retainedOnCancellationCentavos,
    required this.servicesPaidFor,
    required this.servicesDelivered,
    required this.servicesOutstanding,
    required this.servicesWrittenOff,
    required this.deliveriesNotCovered,
  });

  /// Money a person has marked paid.
  final int collectedCentavos;

  /// The value of cleanings actually delivered.
  final int earnedCentavos;

  /// Money collected for cleanings not yet delivered. **A liability.**
  final int unearnedCentavos;

  /// Cleanings delivered that nothing has been marked paid for.
  final int unbilledCentavos;

  /// Refunds the applied policy says are owed and have not been handed back.
  final int refundDueCentavos;

  /// Refunds already marked paid.
  final int refundedCentavos;

  /// Money kept on cancellation although the work was never delivered.
  final int retainedOnCancellationCentavos;

  final int servicesPaidFor;
  final int servicesDelivered;

  /// Cleanings owed: paid for, not delivered, not cancelled.
  final int servicesOutstanding;

  /// Cleanings paid for that a cancellation means will never be delivered.
  final int servicesWrittenOff;

  /// Cleanings delivered outside any prepaid block.
  final int deliveriesNotCovered;
}

/// The whole register, replayed.
class LedgerView {
  LedgerView._({
    required this.asOf,
    required this.dueSoonDays,
    required this.households,
    required this.units,
    required this.blocks,
    required this.payments,
    required this.deliveries,
    required this.refunds,
    required this.referrals,
    required this.supersededSeqs,
    required this.issues,
    required this.entryCount,
    required this._intervalChanges,
  });

  final DateTime asOf;
  final int dueSoonDays;

  final List<Household> households;
  final List<ServiceUnit> units;
  final List<BlockState> blocks;
  final List<Payment> payments;
  final List<Delivery> deliveries;
  final List<Refund> refunds;
  final List<Referral> referrals;

  /// Entries a later correction superseded. Still in the register, not counted.
  final Set<int> supersededSeqs;

  /// Anything in the register that does not add up - an event pointing at a
  /// unit or block that does not exist, a cleaning drawn from a cancelled
  /// block. Shown in the app, never swallowed.
  final List<String> issues;

  final int entryCount;

  /// Walks [chain] and works out everything the app shows.
  ///
  /// [asOf] is the day due dates are judged against; [dueSoonDays] is the
  /// reminder window from settings.
  static LedgerView replay(
    EventChain chain, {
    required DateTime asOf,
    required int dueSoonDays,
  }) {
    final today = civilDate(asOf);
    final superseded = <int>{};
    for (final event in chain.events) {
      if (event.kind != EventKind.correction) continue;
      final target = int.tryParse(event.fields[F.supersedesSeq] ?? '');
      if (target != null) superseded.add(target);
    }

    final households = <String, Household>{};
    final units = <String, ServiceUnit>{};
    final blocks = <String, Block>{};
    final payments = <Payment>[];
    final deliveries = <Delivery>[];
    final refunds = <Refund>[];
    final referrals = <Referral>[];
    final intervalChanges = <IntervalChange>[];
    final issues = <String>[];

    DateTime date(LedgerEvent e, String key) =>
        parseDate(e.fields[key] ?? '') ??
        (throw FormatException(
          'entry ${e.seq} has an unreadable $key: "${e.fields[key]}"',
        ));
    int number(LedgerEvent e, String key) =>
        int.tryParse(e.fields[key] ?? '') ??
        (throw FormatException(
          'entry ${e.seq} has an unreadable $key: "${e.fields[key]}"',
        ));

    for (final event in chain.events) {
      if (superseded.contains(event.seq)) continue;
      final f = event.fields;
      switch (event.kind) {
        case EventKind.correction:
          break;

        case EventKind.householdAdded:
          final id = f[F.householdId]!;
          households[id] = Household(
            id: id,
            name: f[F.name] ?? '',
            phone: f[F.phone] ?? '',
            address: f[F.address] ?? '',
            seq: event.seq,
          );

        case EventKind.unitAdded:
          final id = f[F.unitId]!;
          final householdId = f[F.householdId] ?? '';
          if (!households.containsKey(householdId)) {
            issues.add(
              'Entry ${event.seq} adds unit $id to household $householdId, '
              'which is not in the register.',
            );
          }
          units[id] = ServiceUnit(
            id: id,
            householdId: householdId,
            label: f[F.label] ?? '',
            machine: f[F.machine] ?? '',
            initialIntervalDays: number(event, F.intervalDays),
            addedOn: date(event, F.addedOn),
            seq: event.seq,
          );

        case EventKind.unitRetired:
          final id = f[F.unitId]!;
          final unit = units[id];
          if (unit == null) {
            issues.add(
              'Entry ${event.seq} retires unit $id, which is not in the '
              'register.',
            );
          } else {
            units[id] = unit.retire(
              date(event, F.retiredOn),
              f[F.reason] ?? '',
            );
          }

        case EventKind.intervalChanged:
          final id = f[F.unitId]!;
          if (!units.containsKey(id)) {
            issues.add(
              'Entry ${event.seq} changes the cycle of unit $id, which is not '
              'in the register.',
            );
          }
          intervalChanges.add(
            IntervalChange(
              seq: event.seq,
              unitId: id,
              intervalDays: number(event, F.intervalDays),
              effectiveOn: date(event, F.effectiveOn),
              reason: f[F.reason] ?? '',
            ),
          );

        case EventKind.blockPurchased:
          final id = f[F.blockId]!;
          final unitId = f[F.unitId] ?? '';
          if (!units.containsKey(unitId)) {
            issues.add(
              'Entry ${event.seq} sells a block for unit $unitId, which is '
              'not in the register.',
            );
          }
          blocks[id] = Block(
            id: id,
            householdId: f[F.householdId] ?? '',
            unitId: unitId,
            services: number(event, F.services),
            priceCentavos: number(event, F.priceCentavos),
            purchasedOn: date(event, F.purchasedOn),
            seq: event.seq,
            note: f[F.note] ?? '',
          );

        case EventKind.blockCancelled:
          final id = f[F.blockId]!;
          final block = blocks[id];
          if (block == null) {
            issues.add(
              'Entry ${event.seq} cancels block $id, which is not in the '
              'register.',
            );
          } else {
            blocks[id] = block.cancel(
              on: date(event, F.effectiveOn),
              policy: RefundPolicy.fromWire(f[F.refundPolicy]),
              agreedRefundCentavos:
                  int.tryParse(f[F.agreedRefundCentavos] ?? '') ?? 0,
              reason: f[F.reason] ?? '',
            );
          }

        case EventKind.paymentMarkedPaid:
          final blockId = f[F.blockId]!;
          if (!blocks.containsKey(blockId)) {
            issues.add(
              'Entry ${event.seq} marks a payment against block $blockId, '
              'which is not in the register.',
            );
          }
          payments.add(
            Payment(
              seq: event.seq,
              blockId: blockId,
              amountCentavos: number(event, F.amountCentavos),
              method: PaymentMethod.fromWire(f[F.method]),
              reference: f[F.reference] ?? '',
              markedBy: f[F.markedBy] ?? '',
              paidOn: date(event, F.paidOn),
              recordedAt: event.recordedAt,
            ),
          );

        case EventKind.refundMarkedPaid:
          final blockId = f[F.blockId]!;
          if (!blocks.containsKey(blockId)) {
            issues.add(
              'Entry ${event.seq} marks a refund against block $blockId, '
              'which is not in the register.',
            );
          }
          refunds.add(
            Refund(
              seq: event.seq,
              blockId: blockId,
              amountCentavos: number(event, F.amountCentavos),
              method: PaymentMethod.fromWire(f[F.method]),
              reference: f[F.reference] ?? '',
              markedBy: f[F.markedBy] ?? '',
              paidOn: date(event, F.paidOn),
            ),
          );

        case EventKind.serviceDelivered:
          final unitId = f[F.unitId]!;
          final blockId = f[F.blockId] ?? '';
          if (!units.containsKey(unitId)) {
            issues.add(
              'Entry ${event.seq} records a cleaning of unit $unitId, which '
              'is not in the register.',
            );
          }
          if (blockId.isNotEmpty && !blocks.containsKey(blockId)) {
            issues.add(
              'Entry ${event.seq} draws a cleaning from block $blockId, which '
              'is not in the register.',
            );
          }
          deliveries.add(
            Delivery(
              seq: event.seq,
              unitId: unitId,
              blockId: blockId,
              deliveredOn: date(event, F.deliveredOn),
              technician: f[F.technician] ?? '',
              note: f[F.note] ?? '',
              recordedAt: event.recordedAt,
            ),
          );

        case EventKind.referralCaptured:
          final id = f[F.referralId]!;
          final confirmed = f[F.permissionConfirmed] == 'yes';
          if (!confirmed) {
            issues.add(
              'Entry ${event.seq} holds a referred contact without the '
              'referrer confirming that person agreed to be contacted. Do not '
              'contact them.',
            );
          }
          referrals.add(
            Referral(
              seq: event.seq,
              id: id,
              referrerHouseholdId: f[F.referrerHouseholdId] ?? '',
              name: f[F.name] ?? '',
              phone: f[F.phone] ?? '',
              permissionConfirmed: confirmed,
              note: f[F.note] ?? '',
              recordedAt: event.recordedAt,
            ),
          );
      }
    }

    final deliveredPerBlock = <String, int>{};
    for (final delivery in deliveries) {
      if (!delivery.isCovered) continue;
      deliveredPerBlock.update(
        delivery.blockId,
        (n) => n + 1,
        ifAbsent: () => 1,
      );
    }
    final collectedPerBlock = <String, int>{};
    for (final payment in payments) {
      collectedPerBlock.update(
        payment.blockId,
        (n) => n + payment.amountCentavos,
        ifAbsent: () => payment.amountCentavos,
      );
    }
    final refundedPerBlock = <String, int>{};
    for (final refund in refunds) {
      refundedPerBlock.update(
        refund.blockId,
        (n) => n + refund.amountCentavos,
        ifAbsent: () => refund.amountCentavos,
      );
    }

    final blockStates =
        blocks.values
            .map(
              (block) => BlockState(
                block: block,
                servicesDelivered: deliveredPerBlock[block.id] ?? 0,
                collectedCentavos: collectedPerBlock[block.id] ?? 0,
                refundedCentavos: refundedPerBlock[block.id] ?? 0,
              ),
            )
            .toList()
          ..sort((a, b) => a.block.seq.compareTo(b.block.seq));

    for (final state in blockStates) {
      if (state.isOverDelivered) {
        issues.add(
          'Block ${state.block.id} holds ${state.servicesPaidFor} cleanings '
          'but ${state.servicesDelivered} have been drawn from it.',
        );
      }
    }

    return LedgerView._(
      asOf: today,
      dueSoonDays: dueSoonDays,
      households: households.values.toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      units: units.values.toList()..sort((a, b) => a.seq.compareTo(b.seq)),
      blocks: blockStates,
      payments: payments,
      deliveries: deliveries,
      refunds: refunds,
      referrals: referrals,
      intervalChanges: List<IntervalChange>.unmodifiable(intervalChanges),
      supersededSeqs: Set<int>.unmodifiable(superseded),
      issues: List<String>.unmodifiable(issues),
      entryCount: chain.events.length,
    );
  }

  final List<IntervalChange> _intervalChanges;

  /// Cycle changes for [unitId], oldest effective date first.
  List<IntervalChange> intervalChangesFor(String unitId) =>
      (_intervalChanges.where((c) => c.unitId == unitId).toList()..sort((a, b) {
            final byDate = a.effectiveOn.compareTo(b.effectiveOn);
            return byDate != 0 ? byDate : a.seq.compareTo(b.seq);
          }))
          .toList(growable: false);

  Household? household(String id) {
    for (final h in households) {
      if (h.id == id) return h;
    }
    return null;
  }

  ServiceUnit? unit(String id) {
    for (final u in units) {
      if (u.id == id) return u;
    }
    return null;
  }

  BlockState? block(String id) {
    for (final b in blocks) {
      if (b.block.id == id) return b;
    }
    return null;
  }

  /// Everything known about one unit.
  UnitState unitState(String unitId) {
    final found = unit(unitId);
    if (found == null) {
      throw ArgumentError.value(unitId, 'unitId', 'no such unit');
    }
    final unitDeliveries = deliveries.where((d) => d.unitId == unitId).toList()
      ..sort((a, b) {
        final byDate = b.deliveredOn.compareTo(a.deliveredOn);
        return byDate != 0 ? byDate : b.seq.compareTo(a.seq);
      });
    return UnitState(
      unit: found,
      household: household(found.householdId),
      blocks: blocks.where((b) => b.block.unitId == unitId).toList(),
      deliveries: unitDeliveries,
      intervalChanges: intervalChangesFor(unitId),
      asOf: asOf,
      dueSoonDays: dueSoonDays,
    );
  }

  /// Every unit, in the order a technician should look at them: overdue first
  /// and longest-overdue at the top, then due soon, then units with no service
  /// history at all, then the rest.
  List<UnitState> get unitsByUrgency {
    const order = <DueStatus, int>{
      DueStatus.overdue: 0,
      DueStatus.dueSoon: 1,
      DueStatus.noServiceHistory: 2,
      DueStatus.current: 3,
      DueStatus.retired: 4,
    };
    final states = units.map((u) => unitState(u.id)).toList()
      ..sort((a, b) {
        final byStatus = order[a.status]!.compareTo(order[b.status]!);
        if (byStatus != 0) return byStatus;
        if (a.status == DueStatus.overdue) {
          return b.daysOverdue.compareTo(a.daysOverdue);
        }
        final aDue = a.nextDueOn;
        final bDue = b.nextDueOn;
        if (aDue != null && bDue != null) return aDue.compareTo(bDue);
        return a.unit.seq.compareTo(b.unit.seq);
      });
    return states;
  }

  List<UnitState> unitsOf(String householdId) => units
      .where((u) => u.householdId == householdId)
      .map((u) => unitState(u.id))
      .toList();

  /// Referrals supplied by one household.
  List<Referral> referralsFrom(String householdId) =>
      referrals.where((r) => r.referrerHouseholdId == householdId).toList();

  /// The firm-wide position, every figure derived from the events above.
  Obligations get obligations {
    var collected = 0;
    var earned = 0;
    var unearned = 0;
    var unbilled = 0;
    var refundDue = 0;
    var refunded = 0;
    var retained = 0;
    var paidFor = 0;
    var outstanding = 0;
    var writtenOff = 0;
    for (final state in blocks) {
      collected += state.collectedCentavos;
      earned += state.earnedCentavos;
      unearned += state.block.isCancelled ? 0 : state.unearnedCentavos;
      unbilled += state.unbilledCentavos;
      refundDue += state.refundDueCentavos;
      refunded += state.refundedCentavos;
      retained += state.retainedOnCancellationCentavos;
      paidFor += state.servicesPaidFor;
      outstanding += state.servicesOutstanding;
      writtenOff += state.servicesWrittenOff;
    }
    return Obligations(
      collectedCentavos: collected,
      earnedCentavos: earned,
      unearnedCentavos: unearned,
      unbilledCentavos: unbilled,
      refundDueCentavos: refundDue,
      refundedCentavos: refunded,
      retainedOnCancellationCentavos: retained,
      servicesPaidFor: paidFor,
      servicesDelivered: deliveries.length,
      servicesOutstanding: outstanding,
      servicesWrittenOff: writtenOff,
      deliveriesNotCovered: deliveries.where((d) => !d.isCovered).length,
    );
  }
}
