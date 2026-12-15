/// The canonical byte form that the hash chain signs, and nothing else.
///
/// **Why the version tag.** A hash chain is only tamper-evident while the
/// bytes it hashed can be re-created exactly. Add a field to an event next
/// year, change how the fields are joined, and every chain written this year
/// verifies as broken - the tool would accuse honest books of tampering. So
/// each event carries the version of the form it was hashed under
/// ([currentCanonicalForm] when written), this file keeps the rule for every
/// version it has ever written, and an old event keeps hashing its old way
/// forever.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

/// The canonical form new events are written under.
const String currentCanonicalForm = 'aircon-event-v1';

/// Every canonical form this build can re-create. Never remove one.
const Set<String> canonicalFormVersions = <String>{currentCanonicalForm};

/// The `prev_hash` of the first event in a register.
const String genesisHash =
    '0000000000000000000000000000000000000000000000000000000000000000';

/// Builds the exact string that is hashed for one event.
///
/// Form `aircon-event-v1`, line by line, `\n` separated:
///
/// ```text
/// aircon-event-v1
/// <seq>
/// <kind wire name>
/// <recordedAt as ISO-8601 UTC, millisecond precision>
/// <key>=<value>      # one line per field, keys sorted, both sides escaped
/// ```
///
/// Keys are sorted so that two apps writing the same event in a different
/// order still hash the same. Backslashes, newlines and `=` are escaped in
/// keys and values, so no payload can forge a field boundary.
String canonicalise({
  required String version,
  required int seq,
  required String kind,
  required DateTime recordedAt,
  required Map<String, String> fields,
}) {
  if (version != currentCanonicalForm) {
    throw ArgumentError.value(
      version,
      'version',
      'this build can only build canonical form $currentCanonicalForm',
    );
  }
  final keys = fields.keys.toList()..sort();
  final buffer = StringBuffer()
    ..writeln(version)
    ..writeln(seq)
    ..writeln(kind)
    ..writeln(_utcMillis(recordedAt));
  for (final key in keys) {
    buffer.writeln('${_escape(key)}=${_escape(fields[key]!)}');
  }
  return buffer.toString();
}

/// `sha256` over the previous hash followed by this event's canonical form.
String hashEvent({required String prevHash, required String canonicalForm}) =>
    sha256.convert(utf8.encode('$prevHash$canonicalForm')).toString();

/// ISO-8601 UTC trimmed to milliseconds, so a microsecond that a JSON
/// round-trip may drop can never change the hash.
String _utcMillis(DateTime at) {
  final utc = at.toUtc();
  return DateTime.utc(
    utc.year,
    utc.month,
    utc.day,
    utc.hour,
    utc.minute,
    utc.second,
    utc.millisecond,
  ).toIso8601String();
}

String _escape(String raw) =>
    raw.replaceAll('\\', r'\\').replaceAll('\n', r'\n').replaceAll('=', r'\=');
