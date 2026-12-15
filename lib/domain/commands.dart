/// What may be appended to the register, and the field names it is written
/// under.
///
/// Every field name in this app is spelled here and read back in `replay.dart`,
/// so a writer and a reader can never drift apart. Each builder validates its
/// own payload and throws [ArgumentError] on anything it will not record - the
/// form in `lib/ui/` is the only caller, and a form is a trust boundary.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dates.dart';
import 'money.dart';

/// Field names. One spelling, one place.
class F {
  static const String householdId = 'household_id';
  static const String unitId = 'unit_id';
  static const String blockId = 'block_id';
  static const String referralId = 'referral_id';
  static const String name = 'name';
  static const String phone = 'phone';
  static const String address = 'address';
  static const String label = 'label';
  static const String machine = 'machine';
  static const String intervalDays = 'interval_days';
  static const String addedOn = 'added_on';
  static const String retiredOn = 'retired_on';
  static const String effectiveOn = 'effective_on';
  static const String purchasedOn = 'purchased_on';
  static const String deliveredOn = 'delivered_on';
  static const String paidOn = 'paid_on';
  static const String services = 'services';
  static const String priceCentavos = 'price_centavos';
  static const String amountCentavos = 'amount_centavos';
  static const String agreedRefundCentavos = 'agreed_refund_centavos';
  static const String method = 'method';
  static const String reference = 'reference';
  static const String markedBy = 'marked_by';
  static const String technician = 'technician';
  static const String refundPolicy = 'refund_policy';
  static const String permissionConfirmed = 'permission_confirmed';
  static const String referrerHouseholdId = 'referrer_household_id';
  static const String supersedesSeq = 'supersedes_seq';
  static const String reason = 'reason';
  static const String note = 'note';
}

/// How money was handed over.
///
/// GCash and Maya are e-wallets run by Bangko Sentral ng Pilipinas supervised
/// e-money issuers. **This app never touches either of them.** It prepares a
/// payment request the household pays in its own wallet app, and what is
/// recorded here is a person stating that the money arrived.
enum PaymentMethod {
  gcash('gcash', 'GCash'),
  maya('maya', 'Maya'),
  cash('cash', 'Cash'),
  bankTransfer('bank_transfer', 'Bank transfer'),
  other('other', 'Other');

  const PaymentMethod(this.wire, this.label);

  final String wire;
  final String label;

  /// Whether this method is an e-wallet, for the request text.
  bool get isEWallet =>
      this == PaymentMethod.gcash || this == PaymentMethod.maya;

  static PaymentMethod fromWire(String? wire) => PaymentMethod.values
      .firstWhere((m) => m.wire == wire, orElse: () => PaymentMethod.other);
}

/// What happens to services a household paid for and will now not receive.
///
/// **This tool does not know what the law requires.** It has no view on what a
/// Philippine household may demand back for unused prepaid cleanings; the
/// policy below is the firm's own, the firm picks it per cancellation, and the
/// register records which one was applied. See README > Scope and accuracy.
enum RefundPolicy {
  refundUnearned(
    'refund_unearned',
    'Refund the unearned balance',
    'Money collected for cleanings not delivered is owed back in full.',
  ),
  forfeitUnearned(
    'forfeit_unearned',
    'Unearned balance forfeited',
    'Money collected for cleanings not delivered is kept, per the firm terms '
        'the household agreed to.',
  ),
  agreedAmount(
    'agreed_amount',
    'A figure agreed with the household',
    'Neither of the above: the operator records the amount agreed, and the '
        'register keeps it.',
  );

  const RefundPolicy(this.wire, this.label, this.explanation);

  final String wire;
  final String label;
  final String explanation;

  static RefundPolicy fromWire(String? wire) => RefundPolicy.values.firstWhere(
    (p) => p.wire == wire,
    orElse: () => RefundPolicy.agreedAmount,
  );
}

/// The most cleanings one prepaid block may hold. A year of monthly cleans for
/// one unit is 12; 60 leaves room for an unusual arrangement and still rejects
/// a slipped finger.
const int maxServicesPerBlock = 60;

/// The widest cleaning cycle this tool will accept, in days.
const int maxIntervalDays = 1095;

/// Builders for every event payload. Each one validates and throws on bad
/// input rather than writing a record nobody can trust.
class Commands {
  const Commands._();

  static Map<String, String> householdAdded({
    required String householdId,
    required String name,
    required String phone,
    required String address,
  }) => <String, String>{
    F.householdId: _id(householdId, 'householdId'),
    F.name: _text(name, 'name'),
    F.phone: phone.trim(),
    F.address: address.trim(),
  };

  static Map<String, String> unitAdded({
    required String unitId,
    required String householdId,
    required String label,
    required String machine,
    required int intervalDays,
    required DateTime addedOn,
  }) => <String, String>{
    F.unitId: _id(unitId, 'unitId'),
    F.householdId: _id(householdId, 'householdId'),
    F.label: _text(label, 'label'),
    F.machine: machine.trim(),
    F.intervalDays: _interval(intervalDays).toString(),
    F.addedOn: formatDate(addedOn),
  };

  static Map<String, String> unitRetired({
    required String unitId,
    required DateTime retiredOn,
    required String reason,
  }) => <String, String>{
    F.unitId: _id(unitId, 'unitId'),
    F.retiredOn: formatDate(retiredOn),
    F.reason: reason.trim(),
  };

  static Map<String, String> intervalChanged({
    required String unitId,
    required int intervalDays,
    required DateTime effectiveOn,
    required String reason,
  }) => <String, String>{
    F.unitId: _id(unitId, 'unitId'),
    F.intervalDays: _interval(intervalDays).toString(),
    F.effectiveOn: formatDate(effectiveOn),
    F.reason: reason.trim(),
  };

  static Map<String, String> blockPurchased({
    required String blockId,
    required String householdId,
    required String unitId,
    required int services,
    required int priceCentavos,
    required DateTime purchasedOn,
    required String note,
  }) {
    if (services < 1 || services > maxServicesPerBlock) {
      throw ArgumentError.value(
        services,
        'services',
        'a block holds 1 to $maxServicesPerBlock cleanings',
      );
    }
    return <String, String>{
      F.blockId: _id(blockId, 'blockId'),
      F.householdId: _id(householdId, 'householdId'),
      F.unitId: _id(unitId, 'unitId'),
      F.services: services.toString(),
      F.priceCentavos: _amount(priceCentavos, 'priceCentavos').toString(),
      F.purchasedOn: formatDate(purchasedOn),
      F.note: note.trim(),
    };
  }

  /// A person stating that money arrived. Never a confirmation from a wallet.
  ///
  /// [markedBy] and [reference] are required: an unattributed "paid" is the
  /// defect this field exists to prevent.
  static Map<String, String> paymentMarkedPaid({
    required String blockId,
    required int amountCentavos,
    required PaymentMethod method,
    required String reference,
    required String markedBy,
    required DateTime paidOn,
  }) => <String, String>{
    F.blockId: _id(blockId, 'blockId'),
    F.amountCentavos: _amount(amountCentavos, 'amountCentavos').toString(),
    F.method: method.wire,
    F.reference: _text(reference, 'reference'),
    F.markedBy: _text(markedBy, 'markedBy'),
    F.paidOn: formatDate(paidOn),
  };

  /// A cleaning that actually happened.
  ///
  /// [blockId] is empty when the clean is not covered by a prepaid block. It
  /// is never guessed afterwards: whichever block the operator chose is in the
  /// event itself, so replaying the register always consumes the same
  /// obligation.
  static Map<String, String> serviceDelivered({
    required String unitId,
    required String blockId,
    required DateTime deliveredOn,
    required String technician,
    required String note,
  }) => <String, String>{
    F.unitId: _id(unitId, 'unitId'),
    if (blockId.trim().isNotEmpty) F.blockId: blockId.trim(),
    F.deliveredOn: formatDate(deliveredOn),
    F.technician: _text(technician, 'technician'),
    F.note: note.trim(),
  };

  static Map<String, String> blockCancelled({
    required String blockId,
    required DateTime effectiveOn,
    required RefundPolicy policy,
    required int agreedRefundCentavos,
    required String reason,
  }) {
    if (policy == RefundPolicy.agreedAmount && agreedRefundCentavos < 0) {
      throw ArgumentError.value(
        agreedRefundCentavos,
        'agreedRefundCentavos',
        'an agreed refund cannot be negative',
      );
    }
    return <String, String>{
      F.blockId: _id(blockId, 'blockId'),
      F.effectiveOn: formatDate(effectiveOn),
      F.refundPolicy: policy.wire,
      if (policy == RefundPolicy.agreedAmount)
        F.agreedRefundCentavos: agreedRefundCentavos.toString(),
      F.reason: reason.trim(),
    };
  }

  static Map<String, String> refundMarkedPaid({
    required String blockId,
    required int amountCentavos,
    required PaymentMethod method,
    required String reference,
    required String markedBy,
    required DateTime paidOn,
  }) => <String, String>{
    F.blockId: _id(blockId, 'blockId'),
    F.amountCentavos: _amount(amountCentavos, 'amountCentavos').toString(),
    F.method: method.wire,
    F.reference: _text(reference, 'reference'),
    F.markedBy: _text(markedBy, 'markedBy'),
    F.paidOn: formatDate(paidOn),
  };

  /// A phone number a customer gave for somebody else.
  ///
  /// That third party has not agreed to anything. [permissionConfirmed] must
  /// be `true` - the referrer has to state that the person they named knows
  /// and is willing to be contacted - and this builder **refuses to record the
  /// number at all** otherwise. See README > Referrals and the Data Privacy
  /// Act.
  static Map<String, String> referralCaptured({
    required String referralId,
    required String referrerHouseholdId,
    required String name,
    required String phone,
    required bool permissionConfirmed,
    required String note,
  }) {
    if (!permissionConfirmed) {
      throw ArgumentError.value(
        permissionConfirmed,
        'permissionConfirmed',
        'a referred person\'s number is not recorded unless the referrer '
            'states that person agreed to be contacted',
      );
    }
    return <String, String>{
      F.referralId: _id(referralId, 'referralId'),
      F.referrerHouseholdId: _id(referrerHouseholdId, 'referrerHouseholdId'),
      F.name: _text(name, 'name'),
      F.phone: _text(phone, 'phone'),
      F.permissionConfirmed: 'yes',
      F.note: note.trim(),
    };
  }

  /// Supersedes an earlier entry. The earlier entry stays in the register and
  /// stays visible; replay stops counting it.
  static Map<String, String> correction({
    required int supersedesSeq,
    required String reason,
    required String markedBy,
  }) {
    if (supersedesSeq < 1) {
      throw ArgumentError.value(
        supersedesSeq,
        'supersedesSeq',
        'must be 1 or more',
      );
    }
    return <String, String>{
      F.supersedesSeq: supersedesSeq.toString(),
      F.reason: _text(reason, 'reason'),
      F.markedBy: _text(markedBy, 'markedBy'),
    };
  }

  static String _id(String raw, String field) {
    final value = raw.trim();
    if (value.isEmpty) {
      throw ArgumentError.value(raw, field, 'must not be empty');
    }
    return value;
  }

  static String _text(String raw, String field) {
    final value = raw.trim();
    if (value.isEmpty) {
      throw ArgumentError.value(raw, field, 'must not be empty');
    }
    return value;
  }

  static int _interval(int days) {
    if (days < 1 || days > maxIntervalDays) {
      throw ArgumentError.value(
        days,
        'intervalDays',
        'a cleaning cycle is 1 to $maxIntervalDays days',
      );
    }
    return days;
  }

  static int _amount(int centavos, String field) {
    if (centavos <= 0 || centavos > maxAmountCentavos) {
      throw ArgumentError.value(
        centavos,
        field,
        'must be more than zero and at most ${formatPesos(maxAmountCentavos)}',
      );
    }
    return centavos;
  }
}
