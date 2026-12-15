import 'dart:convert';

import 'package:aircon_subs/domain/canonical.dart';
import 'package:aircon_subs/domain/chain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  Book fullBook() {
    final book = Book()
      ..household()
      ..unit()
      ..block();
    book
      ..pay()
      ..deliver(on: '2026-02-01');
    return book;
  }

  test('a fresh register verifies and links to the genesis hash', () {
    final chain = EventChain.empty();
    expect(chain.verify().isIntact, isTrue);
    expect(chain.headHash, genesisHash);
  });

  test('every entry carries its canonical form version', () {
    for (final event in fullBook().chain.events) {
      expect(event.version, currentCanonicalForm);
      expect(event.canonicalForm, startsWith('$currentCanonicalForm\n'));
    }
  });

  test('a book written entry by entry verifies', () {
    final verdict = fullBook().chain.verify();
    expect(verdict.isIntact, isTrue);
    expect(verdict.entriesChecked, 5);
    expect(verdict.breakAtSeq, isNull);
  });

  test('it survives a JSON round trip', () {
    final original = fullBook().chain;
    final result = EventChain.fromJsonString(original.toJsonString());
    expect(result.ok, isTrue);
    final reloaded = result.chain!;
    expect(reloaded.events.length, original.events.length);
    expect(reloaded.verify().isIntact, isTrue);
    expect(reloaded.headHash, original.headHash);
  });

  test('changing one centavo in a stored entry breaks the chain, and verify '
      'names the entry', () {
    final stored =
        jsonDecode(fullBook().chain.toJsonString()) as Map<String, Object?>;
    final events = stored['events']! as List<Object?>;
    final tampered = events[2]! as Map<String, Object?>;
    final fields = tampered['fields']! as Map<String, Object?>;
    expect(fields['price_centavos'], '240000');
    fields['price_centavos'] = '140000';

    final result = EventChain.fromJsonString(jsonEncode(stored));
    expect(result.ok, isTrue);
    final verdict = result.chain!.verify();
    expect(verdict.isIntact, isFalse);
    expect(verdict.breakAtSeq, 3);
    expect(verdict.reason, contains('entry 3'));
    expect(verdict.reason, contains('changed after it was recorded'));
  });

  test('removing an entry breaks the link and says so', () {
    final stored =
        jsonDecode(fullBook().chain.toJsonString()) as Map<String, Object?>;
    final events = stored['events']! as List<Object?>..removeAt(1);
    stored['events'] = events;
    final chain = EventChain.fromJsonString(jsonEncode(stored)).chain!;
    final verdict = chain.verify();
    expect(verdict.isIntact, isFalse);
    expect(verdict.breakAtSeq, 2);
    expect(verdict.reason, contains('out of order or an entry is missing'));
  });

  test('re-ordering two entries breaks the chain', () {
    final stored =
        jsonDecode(fullBook().chain.toJsonString()) as Map<String, Object?>;
    final events = stored['events']! as List<Object?>;
    final third = events[2];
    events[2] = events[3];
    events[3] = third;
    final chain = EventChain.fromJsonString(jsonEncode(stored)).chain!;
    expect(chain.verify().isIntact, isFalse);
  });

  group('a register that cannot be read', () {
    test('comes back as an error, never as an empty book', () {
      for (final raw in <String>[
        '{"events": "nope"}',
        '[]',
        '{"events": [{"seq": 1}]}',
        '{"events": [1, 2]}',
      ]) {
        final result = EventChain.fromJsonString(raw);
        expect(result.ok, isFalse, reason: raw);
        expect(result.chain, isNull);
        expect(result.error, isNotNull);
      }
    });

    test('an empty file is an empty register, which is different', () {
      final result = EventChain.fromJsonString('   ');
      expect(result.ok, isTrue);
      expect(result.chain!.isEmpty, isTrue);
    });

    test('an entry from a newer version is refused by name', () {
      final result = EventChain.fromJsonString(
        jsonEncode(<String, Object?>{
          'events': <Object?>[
            <String, Object?>{
              'seq': 1,
              'v': 'aircon-event-v9',
              'kind': 'household_added',
              'recorded_at': '2026-01-01T00:00:00.000Z',
              'fields': <String, String>{},
              'prev_hash': genesisHash,
              'hash': 'x',
            },
          ],
        }),
      );
      expect(result.ok, isFalse);
      expect(result.error, contains('aircon-event-v9'));
    });

    test('an unknown kind is refused rather than skipped', () {
      final result = EventChain.fromJsonString(
        jsonEncode(<String, Object?>{
          'events': <Object?>[
            <String, Object?>{
              'seq': 1,
              'v': currentCanonicalForm,
              'kind': 'tariff_imposed',
              'recorded_at': '2026-01-01T00:00:00.000Z',
              'fields': <String, String>{},
              'prev_hash': genesisHash,
              'hash': 'x',
            },
          ],
        }),
      );
      expect(result.ok, isFalse);
      expect(result.error, contains('tariff_imposed'));
    });
  });

  group('the canonical form', () {
    test('does not depend on the order the fields were written in', () {
      final at = DateTime.utc(2026, 5, 1, 9, 30);
      final a = canonicalise(
        version: currentCanonicalForm,
        seq: 1,
        kind: 'unit_added',
        recordedAt: at,
        fields: const <String, String>{'b': '2', 'a': '1'},
      );
      final b = canonicalise(
        version: currentCanonicalForm,
        seq: 1,
        kind: 'unit_added',
        recordedAt: at,
        fields: const <String, String>{'a': '1', 'b': '2'},
      );
      expect(a, b);
    });

    test('cannot be forged by a value that looks like a field line', () {
      final at = DateTime.utc(2026, 5, 1);
      final honest = canonicalise(
        version: currentCanonicalForm,
        seq: 1,
        kind: 'note',
        recordedAt: at,
        fields: const <String, String>{'note': 'a', 'x': 'b'},
      );
      final forged = canonicalise(
        version: currentCanonicalForm,
        seq: 1,
        kind: 'note',
        recordedAt: at,
        fields: const <String, String>{'note': 'a\nx=b'},
      );
      expect(honest, isNot(forged));
    });

    test('refuses to build a version this build does not write', () {
      expect(
        () => canonicalise(
          version: 'aircon-event-v2',
          seq: 1,
          kind: 'x',
          recordedAt: DateTime.utc(2026),
          fields: const <String, String>{},
        ),
        throwsArgumentError,
      );
    });
  });
}
