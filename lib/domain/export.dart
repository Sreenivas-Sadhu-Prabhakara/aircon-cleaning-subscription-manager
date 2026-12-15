/// Every layout this tool emits, in one file.
///
/// **These are this tool's own working layouts.** No government form, no BIR
/// return and no prescribed register is involved in aircon cleaning
/// subscriptions, so nothing here claims to be one: the columns below were
/// chosen to be readable in a spreadsheet, and they are the only place in the
/// app where a column list is spelled. If you need to hand a file to an
/// accountant or an auditor, check what *they* want before relying on these
/// headings.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'commands.dart';
import 'dates.dart';
import 'events.dart';
import 'money.dart';
import 'replay.dart';

/// The banner that goes at the top of every export, so a file that travels can
/// never be mistaken for a confirmation of anything.
const String exportDisclaimer =
    'This file is produced by the Open MSME Aircon Cleaning Subscription '
    'Manager. Its columns are this tool\'s own working layout, not a '
    'prescribed '
    'form. "Marked paid" means a named person stated the money arrived - this '
    'tool cannot confirm a payment.';

String _csvField(Object? value) {
  final text = '$value';
  if (text.contains(RegExp(r'[",\n\r]'))) {
    return '"${text.replaceAll('"', '""')}"';
  }
  return text;
}

String _csvRow(List<Object?> cells) => cells.map(_csvField).join(',');

/// Every entry in the register, in order, with its chain position.
///
/// One row per entry, including superseded ones: this is the register, and a
/// register that hides its corrections is not one.
String registerCsv(LedgerView view, List<LedgerEvent> events) {
  final rows = <String>[
    _csvRow(<Object?>[
      'entry',
      'recorded_at_utc',
      'kind',
      'superseded',
      'hash_first_12',
      'details',
    ]),
  ];
  for (final event in events) {
    final details = (event.fields.keys.toList()..sort())
        .map((k) => '$k=${event.fields[k]}')
        .join('; ');
    rows.add(
      _csvRow(<Object?>[
        event.seq,
        event.recordedAt.toUtc().toIso8601String(),
        event.kind.wire,
        view.supersededSeqs.contains(event.seq) ? 'yes' : '',
        event.hash.substring(0, 12),
        details,
      ]),
    );
  }
  return rows.join('\n');
}

/// One row per unit: its cycle, where it stands, and what is owed on it.
///
/// The two service counts are deliberately adjacent and deliberately separate.
String unitsCsv(LedgerView view) {
  final rows = <String>[
    _csvRow(<Object?>[
      'household',
      'unit',
      'machine',
      'cycle_days',
      'last_service',
      'next_due',
      'status',
      'services_paid_for',
      'services_delivered',
      'services_outstanding',
      'cleanings_not_covered_by_a_block',
      'unearned_centavos',
      'unearned_php',
    ]),
  ];
  for (final state in view.unitsByUrgency) {
    rows.add(
      _csvRow(<Object?>[
        state.household?.name ?? state.unit.householdId,
        state.unit.label,
        state.unit.machine,
        state.intervalDaysInForce,
        state.lastServiceOn == null ? '' : formatDate(state.lastServiceOn!),
        state.nextDueOn == null ? '' : formatDate(state.nextDueOn!),
        state.status.label,
        state.servicesPaidFor,
        state.servicesDelivered,
        state.servicesOutstanding,
        state.deliveriesNotCovered,
        state.unearnedCentavos,
        formatPesos(state.unearnedCentavos, withCode: false),
      ]),
    );
  }
  return rows.join('\n');
}

/// One row per prepaid block: what was bought, delivered, collected and owed.
String blocksCsv(LedgerView view) {
  final rows = <String>[
    _csvRow(<Object?>[
      'block',
      'household',
      'unit',
      'purchased_on',
      'services_paid_for',
      'services_delivered',
      'services_outstanding',
      'price_centavos',
      'collected_centavos',
      'earned_centavos',
      'unearned_centavos',
      'unbilled_centavos',
      'cancelled_on',
      'refund_policy',
      'refund_due_centavos',
      'refunded_centavos',
      'retained_on_cancellation_centavos',
    ]),
  ];
  for (final state in view.blocks) {
    final block = state.block;
    rows.add(
      _csvRow(<Object?>[
        block.id,
        view.household(block.householdId)?.name ?? block.householdId,
        view.unit(block.unitId)?.label ?? block.unitId,
        formatDate(block.purchasedOn),
        state.servicesPaidFor,
        state.servicesDelivered,
        state.servicesOutstanding,
        block.priceCentavos,
        state.collectedCentavos,
        state.earnedCentavos,
        state.unearnedCentavos,
        state.unbilledCentavos,
        block.cancelledOn == null ? '' : formatDate(block.cancelledOn!),
        block.policy?.wire ?? '',
        state.refundDueCentavos,
        state.refundedCentavos,
        state.retainedOnCancellationCentavos,
      ]),
    );
  }
  return rows.join('\n');
}

/// The referred-contact list, kept apart from customers on purpose.
///
/// Exporting it moves third-party phone numbers onto whatever the operator
/// shares the file with. The header says so.
String referralsCsv(LedgerView view) {
  final rows = <String>[
    _csvRow(<Object?>[
      'referred_name',
      'referred_phone',
      'supplied_by',
      'referrer_confirmed_permission',
      'recorded_at_utc',
      'note',
    ]),
  ];
  for (final referral in view.referrals) {
    rows.add(
      _csvRow(<Object?>[
        referral.name,
        referral.phone,
        view.household(referral.referrerHouseholdId)?.name ??
            referral.referrerHouseholdId,
        referral.permissionConfirmed ? 'yes' : 'NO - DO NOT CONTACT',
        referral.recordedAt.toUtc().toIso8601String(),
        referral.note,
      ]),
    );
  }
  return rows.join('\n');
}

/// A plain-text statement for one household: what they paid for, what they
/// received, what is still owed to them, and when each unit is next due.
String householdStatement(LedgerView view, String householdId) {
  final household = view.household(householdId);
  if (household == null) {
    return 'No household with id $householdId is in this register.';
  }
  final units = view.unitsOf(householdId);
  final out = StringBuffer()
    ..writeln('AIRCON CLEANING - STATEMENT')
    ..writeln(household.name)
    ..writeln(household.address)
    ..writeln('As at ${formatDateHuman(view.asOf)}')
    ..writeln()
    ..writeln('UNITS AND DUE DATES');
  if (units.isEmpty) {
    out.writeln('  No units are recorded for this household.');
  }
  for (final state in units) {
    out
      ..writeln('  ${state.unit.label} (${state.unit.machine})')
      ..writeln('    Cycle: every ${state.intervalDaysInForce} days')
      ..writeln(
        '    Last cleaned: ${state.lastServiceOn == null ? 'never - no service history' : formatDateHuman(state.lastServiceOn!)}',
      )
      ..writeln(
        '    Next due: ${state.nextDueOn == null ? 'no due date yet (nothing to count from)' : formatDateHuman(state.nextDueOn!)}',
      )
      ..writeln('    Status: ${state.status.label}')
      ..writeln(
        '    Cleanings paid for: ${state.servicesPaidFor}   '
        'delivered: ${state.servicesDelivered}   '
        'still owed to you: ${state.servicesOutstanding}',
      );
  }
  var paidFor = 0;
  var delivered = 0;
  var outstanding = 0;
  var unearned = 0;
  var refundDue = 0;
  out
    ..writeln()
    ..writeln('PREPAID BLOCKS');
  final blocks = view.blocks
      .where((b) => b.block.householdId == householdId)
      .toList();
  if (blocks.isEmpty) out.writeln('  No prepaid blocks are recorded.');
  for (final state in blocks) {
    paidFor += state.servicesPaidFor;
    delivered += state.servicesDelivered;
    outstanding += state.servicesOutstanding;
    unearned += state.block.isCancelled ? 0 : state.unearnedCentavos;
    refundDue += state.refundDueCentavos;
    out
      ..writeln(
        '  ${state.block.id} - ${view.unit(state.block.unitId)?.label ?? state.block.unitId}'
        ' - bought ${formatDateHuman(state.block.purchasedOn)}',
      )
      ..writeln(
        '    ${state.servicesPaidFor} cleanings for '
        '${formatPesos(state.block.priceCentavos)}; '
        '${state.servicesDelivered} delivered, '
        '${state.servicesOutstanding} still owed',
      )
      ..writeln(
        '    Marked paid: ${formatPesos(state.collectedCentavos)}'
        '${state.collectedCentavos == 0 ? ' (nothing has been marked paid)' : ''}',
      );
    if (state.block.isCancelled) {
      out
        ..writeln(
          '    Cancelled ${formatDateHuman(state.block.cancelledOn!)} - '
          '${(state.block.policy ?? RefundPolicy.agreedAmount).label}',
        )
        ..writeln(
          '    Refund due: ${formatPesos(state.refundDueCentavos)} '
          '(refunded so far: ${formatPesos(state.refundedCentavos)})',
        );
    }
  }
  out
    ..writeln()
    ..writeln('SUMMARY')
    ..writeln('  Cleanings paid for: $paidFor')
    ..writeln('  Cleanings delivered: $delivered')
    ..writeln('  Cleanings still owed to you: $outstanding')
    ..writeln(
      '  Value of cleanings paid for and not yet delivered: '
      '${formatPesos(unearned)}',
    )
    ..writeln('  Refund due to you: ${formatPesos(refundDue)}')
    ..writeln()
    ..writeln(exportDisclaimer);
  return out.toString();
}
