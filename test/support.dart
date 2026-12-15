/// Helpers for building a register in a test, so each test reads as the story
/// it is about rather than as a pile of field maps.
library;

import 'package:aircon_subs/domain/chain.dart';
import 'package:aircon_subs/domain/commands.dart';
import 'package:aircon_subs/domain/dates.dart';
import 'package:aircon_subs/domain/events.dart';
import 'package:aircon_subs/domain/replay.dart';

/// `d('2026-03-01')`.
DateTime d(String iso) => parseDate(iso)!;

/// Builds a chain the way the app does, one appended entry at a time.
class Book {
  EventChain chain = EventChain.empty();

  /// Recording times are a fact about the device, not about the business, so
  /// the tests fix them and assert on the user-asserted dates instead.
  DateTime _clock = DateTime.utc(2026, 1, 1, 8);

  void _append(EventKind kind, Map<String, String> fields) {
    _clock = _clock.add(const Duration(minutes: 7));
    chain = chain.append(kind: kind, fields: fields, recordedAt: _clock);
  }

  String household({
    String id = 'H1',
    String name = 'Dela Cruz',
    String phone = '0917 123 4567',
    String address = 'Barangay San Isidro, Marikina',
  }) {
    _append(
      EventKind.householdAdded,
      Commands.householdAdded(
        householdId: id,
        name: name,
        phone: phone,
        address: address,
      ),
    );
    return id;
  }

  String unit({
    String id = 'U1',
    String householdId = 'H1',
    String label = 'Sala',
    String machine = 'split type 1.5HP',
    int intervalDays = 90,
    String addedOn = '2026-01-01',
  }) {
    _append(
      EventKind.unitAdded,
      Commands.unitAdded(
        unitId: id,
        householdId: householdId,
        label: label,
        machine: machine,
        intervalDays: intervalDays,
        addedOn: d(addedOn),
      ),
    );
    return id;
  }

  String block({
    String id = 'B1',
    String householdId = 'H1',
    String unitId = 'U1',
    int services = 4,
    int priceCentavos = 240000,
    String purchasedOn = '2026-01-05',
    String note = '',
  }) {
    _append(
      EventKind.blockPurchased,
      Commands.blockPurchased(
        blockId: id,
        householdId: householdId,
        unitId: unitId,
        services: services,
        priceCentavos: priceCentavos,
        purchasedOn: d(purchasedOn),
        note: note,
      ),
    );
    return id;
  }

  void pay({
    String blockId = 'B1',
    int amountCentavos = 240000,
    PaymentMethod method = PaymentMethod.gcash,
    String reference = '0012345678',
    String markedBy = 'Nards',
    String paidOn = '2026-01-05',
  }) {
    _append(
      EventKind.paymentMarkedPaid,
      Commands.paymentMarkedPaid(
        blockId: blockId,
        amountCentavos: amountCentavos,
        method: method,
        reference: reference,
        markedBy: markedBy,
        paidOn: d(paidOn),
      ),
    );
  }

  void deliver({
    String unitId = 'U1',
    String blockId = 'B1',
    required String on,
    String technician = 'Nards',
    String note = '',
  }) {
    _append(
      EventKind.serviceDelivered,
      Commands.serviceDelivered(
        unitId: unitId,
        blockId: blockId,
        deliveredOn: d(on),
        technician: technician,
        note: note,
      ),
    );
  }

  void cancel({
    String blockId = 'B1',
    required String on,
    RefundPolicy policy = RefundPolicy.refundUnearned,
    int agreedRefundCentavos = 0,
    String reason = 'Household moved out',
  }) {
    _append(
      EventKind.blockCancelled,
      Commands.blockCancelled(
        blockId: blockId,
        effectiveOn: d(on),
        policy: policy,
        agreedRefundCentavos: agreedRefundCentavos,
        reason: reason,
      ),
    );
  }

  void refund({
    String blockId = 'B1',
    required int amountCentavos,
    String on = '2026-06-01',
    String markedBy = 'Nards',
    String reference = 'refund-1',
  }) {
    _append(
      EventKind.refundMarkedPaid,
      Commands.refundMarkedPaid(
        blockId: blockId,
        amountCentavos: amountCentavos,
        method: PaymentMethod.gcash,
        reference: reference,
        markedBy: markedBy,
        paidOn: d(on),
      ),
    );
  }

  void changeCycle({
    String unitId = 'U1',
    required int intervalDays,
    required String effectiveOn,
    String reason = 'Household asked for more frequent cleaning',
  }) {
    _append(
      EventKind.intervalChanged,
      Commands.intervalChanged(
        unitId: unitId,
        intervalDays: intervalDays,
        effectiveOn: d(effectiveOn),
        reason: reason,
      ),
    );
  }

  void retire({
    String unitId = 'U1',
    required String on,
    String reason = 'Unit replaced',
  }) {
    _append(
      EventKind.unitRetired,
      Commands.unitRetired(unitId: unitId, retiredOn: d(on), reason: reason),
    );
  }

  void referral({
    String id = 'R1',
    String referrerHouseholdId = 'H1',
    String name = 'Aling Baby',
    String phone = '09181234567',
    String note = '',
  }) {
    _append(
      EventKind.referralCaptured,
      Commands.referralCaptured(
        referralId: id,
        referrerHouseholdId: referrerHouseholdId,
        name: name,
        phone: phone,
        permissionConfirmed: true,
        note: note,
      ),
    );
  }

  void correct({
    required int supersedesSeq,
    String reason = 'Wrong unit',
    String markedBy = 'Nards',
  }) {
    _append(
      EventKind.correction,
      Commands.correction(
        supersedesSeq: supersedesSeq,
        reason: reason,
        markedBy: markedBy,
      ),
    );
  }

  /// The replayed register, judged on [asOf].
  LedgerView viewOn(String asOf, {int dueSoonDays = 14}) =>
      LedgerView.replay(chain, asOf: d(asOf), dueSoonDays: dueSoonDays);
}
