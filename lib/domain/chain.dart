/// The hash chain over the register, and the operation that re-walks it.
///
/// The word **tamper-evident** is used in this tool's interface, so it is
/// implemented rather than claimed: every event hashes the previous event's
/// hash together with its own canonical form, and [EventChain.verify] re-walks
/// the whole chain and names the entry where it stops matching and why. Change
/// one centavo in the stored file and verify points at that entry.
///
/// It is *evidence*, not protection. Anyone who can rewrite the file can
/// rewrite the chain with it; what they cannot do is change one entry and
/// leave the rest standing. See README > Scope and accuracy.
library;

import 'dart:convert';

import 'canonical.dart';
import 'events.dart';

/// An append-only chain of events.
///
/// Immutable: [append] returns a new chain. There is no method that edits or
/// removes an event, and `test/register_shape_test.dart` fails the build if one
/// is ever added.
class EventChain {
  EventChain(List<LedgerEvent> events)
    : events = List<LedgerEvent>.unmodifiable(events);

  /// A register with nothing in it yet.
  EventChain.empty() : events = const <LedgerEvent>[];

  final List<LedgerEvent> events;

  bool get isEmpty => events.isEmpty;

  /// The hash the next event will link to.
  String get headHash => events.isEmpty ? genesisHash : events.last.hash;

  /// Appends one event and returns the longer chain.
  ///
  /// [recordedAt] is the device clock, stored as recording time. Dates the
  /// user asserts belong in [fields] under their own names.
  EventChain append({
    required EventKind kind,
    required Map<String, String> fields,
    required DateTime recordedAt,
  }) {
    final seq = events.length + 1;
    final cleaned = <String, String>{
      for (final entry in fields.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value,
    };
    final form = canonicalise(
      version: currentCanonicalForm,
      seq: seq,
      kind: kind.wire,
      recordedAt: recordedAt,
      fields: cleaned,
    );
    final event = LedgerEvent(
      seq: seq,
      version: currentCanonicalForm,
      kind: kind,
      recordedAt: recordedAt.toUtc(),
      fields: Map<String, String>.unmodifiable(cleaned),
      prevHash: headHash,
      hash: hashEvent(prevHash: headHash, canonicalForm: form),
    );
    return EventChain(<LedgerEvent>[...events, event]);
  }

  /// Re-walks the chain from the start.
  ///
  /// Stops at the first entry that does not match and says which one and why.
  ChainVerdict verify() {
    var expectedPrev = genesisHash;
    for (var i = 0; i < events.length; i++) {
      final event = events[i];
      if (event.seq != i + 1) {
        return ChainVerdict.broken(
          i + 1,
          'entry ${i + 1} is numbered ${event.seq}: the register is out of '
          'order or an entry is missing.',
        );
      }
      if (event.prevHash != expectedPrev) {
        return ChainVerdict.broken(
          event.seq,
          'entry ${event.seq} links to a different previous entry than the '
          'one before it: an entry was inserted, removed or re-ordered.',
        );
      }
      final recomputed = hashEvent(
        prevHash: event.prevHash,
        canonicalForm: event.canonicalForm,
      );
      if (recomputed != event.hash) {
        return ChainVerdict.broken(
          event.seq,
          'entry ${event.seq} (${event.kind.wire}) does not match its own '
          'hash: its contents were changed after it was recorded.',
        );
      }
      expectedPrev = event.hash;
    }
    return ChainVerdict.intact(events.length);
  }

  String toJsonString() => jsonEncode(<String, Object?>{
    'format': 'aircon-cleaning-subscription-manager-register',
    'canonical_form': currentCanonicalForm,
    'events': events.map((e) => e.toJson()).toList(),
  });

  /// Reads a stored register.
  ///
  /// A register that cannot be read comes back as an [EventChainLoadResult]
  /// carrying the reason, **never** as an empty chain: an empty book and a
  /// corrupt book look identical on a dashboard, and only one of them means
  /// there is nothing to do.
  static EventChainLoadResult fromJsonString(String raw) {
    if (raw.trim().isEmpty) return EventChainLoadResult(EventChain.empty());
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) {
        return EventChainLoadResult.failed(
          'the register file is not an object',
        );
      }
      final rawEvents = decoded['events'];
      if (rawEvents is! List) {
        return EventChainLoadResult.failed(
          'the register file has no list of entries',
        );
      }
      final events = <LedgerEvent>[];
      for (final item in rawEvents) {
        if (item is! Map<String, Object?>) {
          throw const FormatException('an entry is not an object');
        }
        events.add(LedgerEvent.fromJson(item));
      }
      return EventChainLoadResult(EventChain(events));
    } on FormatException catch (e) {
      return EventChainLoadResult.failed(e.message);
    }
  }
}

/// The outcome of [EventChain.verify].
class ChainVerdict {
  const ChainVerdict.intact(this.entriesChecked)
    : isIntact = true,
      breakAtSeq = null,
      reason = null;

  const ChainVerdict.broken(this.breakAtSeq, this.reason)
    : isIntact = false,
      entriesChecked = 0;

  final bool isIntact;
  final int entriesChecked;

  /// The 1-based entry where the chain stops matching, when it does.
  final int? breakAtSeq;

  /// Why it stops matching, in words an operator can act on.
  final String? reason;
}

/// A loaded register, or the reason it could not be loaded.
class EventChainLoadResult {
  EventChainLoadResult(this.chain) : error = null;
  const EventChainLoadResult.failed(this.error) : chain = null;

  final EventChain? chain;
  final String? error;

  bool get ok => chain != null;
}
