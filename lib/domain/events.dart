/// The append-only event log that is the whole of this tool's memory.
///
/// A prepaid cleaning subscription is an obligation: a household that pays for
/// four cleanings and receives two is owed two. That makes this book
/// legally significant, so it is a **register**, not a table of rows the app
/// edits:
///
/// * events are only ever appended - there is no edit path and no delete path;
/// * a mistake is corrected by appending a [EventKind.correction] that names
///   the event it supersedes, and both stay visible;
/// * every count, balance and due date is **derived by replaying the events**,
///   never stored as a running total somebody could nudge;
/// * [LedgerEvent.recordedAt] is the device clock at the moment of recording.
///   Any date the user asserts - when a clean actually happened, when money
///   was actually handed over - is a separate, differently-named field.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'canonical.dart';

/// The kinds of event this register holds.
///
/// The wire name is stored, not the enum index, so re-ordering this list can
/// never change what an existing chain means.
enum EventKind {
  householdAdded('household_added'),
  unitAdded('unit_added'),
  unitRetired('unit_retired'),
  intervalChanged('interval_changed'),
  blockPurchased('block_purchased'),
  paymentMarkedPaid('payment_marked_paid'),
  serviceDelivered('service_delivered'),
  blockCancelled('block_cancelled'),
  refundMarkedPaid('refund_marked_paid'),
  referralCaptured('referral_captured'),
  correction('correction');

  const EventKind(this.wire);

  /// The stored name of this kind.
  final String wire;

  /// The kind stored under [wire], or `null` if this build does not know it.
  ///
  /// A register written by a later version can hold a kind this build has
  /// never heard of. That is reported, never ignored: see
  /// [EventChainLoadResult].
  static EventKind? fromWire(String wire) {
    for (final kind in EventKind.values) {
      if (kind.wire == wire) return kind;
    }
    return null;
  }
}

/// One appended event.
///
/// [fields] holds the payload as plain strings, which is what the canonical
/// form hashes. Typed reading happens in `replay.dart` so there is exactly one
/// place where a field name is spelled.
class LedgerEvent {
  const LedgerEvent({
    required this.seq,
    required this.version,
    required this.kind,
    required this.recordedAt,
    required this.fields,
    required this.prevHash,
    required this.hash,
  });

  /// Position in the register, starting at 1.
  final int seq;

  /// The canonical-form version this event was hashed under.
  ///
  /// Tagged from the first release so that adding a field to a later version
  /// cannot make every existing chain verify as broken: an old event keeps
  /// hashing the way it was written. See [canonicalFormVersions].
  final String version;

  final EventKind kind;

  /// Device clock when the event was appended, in UTC. Not a user claim.
  final DateTime recordedAt;

  /// The payload. Keys are `snake_case`; values are strings.
  final Map<String, String> fields;

  /// Hash of the previous event, or [genesisHash] for the first.
  final String prevHash;

  /// `sha256` of [prevHash] followed by this event's canonical form.
  final String hash;

  /// This event's canonical form, under its own [version].
  String get canonicalForm => canonicalise(
    version: version,
    seq: seq,
    kind: kind.wire,
    recordedAt: recordedAt,
    fields: fields,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'seq': seq,
    'v': version,
    'kind': kind.wire,
    'recorded_at': recordedAt.toUtc().toIso8601String(),
    'fields': fields,
    'prev_hash': prevHash,
    'hash': hash,
  };

  /// Reads one event back.
  ///
  /// Throws [FormatException] on anything it cannot read - a short or mangled
  /// register must stop the load loudly, not come back as an empty book that
  /// reads like a business with no customers.
  static LedgerEvent fromJson(Map<String, Object?> json) {
    final kindWire = _str(json, 'kind');
    final kind = EventKind.fromWire(kindWire);
    if (kind == null) {
      throw FormatException(
        'event ${json['seq']} has kind "$kindWire", which this version of the '
        'app does not know. It was probably written by a newer version.',
      );
    }
    final version = _str(json, 'v');
    if (!canonicalFormVersions.contains(version)) {
      throw FormatException(
        'event ${json['seq']} was hashed under canonical form "$version", '
        'which this version of the app cannot re-create.',
      );
    }
    final rawFields = json['fields'];
    if (rawFields is! Map) {
      throw FormatException('event ${json['seq']} has no fields map');
    }
    final fields = <String, String>{};
    rawFields.forEach((key, value) {
      fields['$key'] = value == null ? '' : '$value';
    });
    final seq = json['seq'];
    if (seq is! int) throw FormatException('event seq is not a number: $seq');
    final recordedAt = DateTime.tryParse(_str(json, 'recorded_at'));
    if (recordedAt == null) {
      throw FormatException('event $seq has an unreadable recorded_at');
    }
    return LedgerEvent(
      seq: seq,
      version: version,
      kind: kind,
      recordedAt: recordedAt.toUtc(),
      fields: Map<String, String>.unmodifiable(fields),
      prevHash: _str(json, 'prev_hash'),
      hash: _str(json, 'hash'),
    );
  }

  static String _str(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is String) return value;
    throw FormatException('event field "$key" is missing or not text');
  }
}
