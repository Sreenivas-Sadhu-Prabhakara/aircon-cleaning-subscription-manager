/// Tests about the shape of the code itself.
///
/// Each one guards a promise the README makes that no behavioural test can
/// catch: the register is append-only, the domain runs without a device, the
/// app opens no socket, and customer names never reach a log line.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  List<File> dartFiles(String path) => Directory(path)
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('the domain holds the rules and runs without a device', () {
    final files = dartFiles('lib/domain');
    expect(files.length, greaterThanOrEqualTo(8));

    const banned = <String>[
      'package:flutter/',
      'package:flutter_test/',
      'package:shared_preferences/',
      'package:url_launcher/',
      'dart:ui',
      'dart:io',
    ];
    final offences = <String>[];
    for (final file in files) {
      for (final line in file.readAsStringSync().split('\n')) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('import ') && !trimmed.startsWith('export ')) {
          continue;
        }
        for (final needle in banned) {
          if (trimmed.contains(needle)) offences.add('${file.path}: $trimmed');
        }
      }
    }
    expect(offences, isEmpty);
  });

  test('nothing in lib opens a socket or reaches for a remote font', () {
    const banned = <String>[
      'package:http/',
      'dart:html',
      'HttpClient',
      'Socket.connect',
      'WebSocket',
      'google_fonts',
      'fonts.googleapis.com',
      'fonts.gstatic.com',
      'NetworkImage',
      'Image.network',
    ];
    final offences = <String>[];
    for (final file in dartFiles('lib')) {
      final source = file.readAsStringSync();
      for (final needle in banned) {
        if (source.contains(needle)) offences.add('${file.path}: $needle');
      }
    }
    expect(
      offences,
      isEmpty,
      reason:
          'the only URLs this app builds are wa.me and sms: links that the '
          'operator opens in their own app',
    );
  });

  test('nothing in lib writes a name or a number to a log', () {
    // The register holds customer names, addresses, mobile numbers and the
    // numbers customers supplied for other people. None of it belongs in a log
    // line, so there are no log lines.
    const banned = <String>['print(', 'debugPrint(', 'developer.log('];
    final offences = <String>[];
    for (final file in dartFiles('lib')) {
      final source = file.readAsStringSync();
      for (final needle in banned) {
        if (source.contains(needle)) offences.add('${file.path}: $needle');
      }
    }
    expect(offences, isEmpty);
  });

  test('there is no edit or delete path into the register', () {
    final chain = File('lib/domain/chain.dart').readAsStringSync();
    for (final forbidden in const <String>[
      'void remove',
      'removeEntry',
      'deleteEntry',
      'updateEntry',
      'editEntry',
      'replaceEntry',
    ]) {
      expect(chain.contains(forbidden), isFalse, reason: forbidden);
    }
    expect(
      chain.contains('EventChain append('),
      isTrue,
      reason: 'append is the only way in',
    );
  });

  test('no entity carries a stored running total', () {
    // Every balance is replayed. A stored total is the thing this design
    // exists to avoid.
    final replay = File('lib/domain/replay.dart').readAsStringSync();
    for (final forbidden in const <String>[
      'set servicesDelivered',
      'set collectedCentavos',
      'runningTotal',
      'balanceCentavos =',
    ]) {
      expect(replay.contains(forbidden), isFalse, reason: forbidden);
    }
  });

  test('the word confirmed is never used about a payment', () {
    final offences = <String>[];
    for (final file in dartFiles('lib')) {
      // Interface text only: a doc comment may quote the phrase to forbid it.
      final source = file
          .readAsStringSync()
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('///'))
          .join('\n')
          .toLowerCase();
      for (final phrase in const <String>[
        'payment confirmed',
        'confirmed payment',
        'payment verified',
        'we have received your payment',
      ]) {
        if (source.contains(phrase)) offences.add('${file.path}: $phrase');
      }
    }
    expect(offences, isEmpty);
  });

  test('every field name is spelled in commands.dart and read in replay', () {
    // Trap: a writer and a reader that drift apart lose data silently.
    final commands = File('lib/domain/commands.dart').readAsStringSync();
    final replay = File('lib/domain/replay.dart').readAsStringSync();
    final names = RegExp(
      r"static const String (\w+) = '(\w+)';",
    ).allMatches(commands);
    expect(names.length, greaterThanOrEqualTo(20));
    final unwritten = <String>[];
    final unread = <String>[];
    for (final match in names) {
      final symbol = match.group(1)!;
      if (!RegExp('F\\.$symbol\\b').hasMatch(commands)) {
        unwritten.add(symbol);
      }
      if (!RegExp('F\\.$symbol\\b').hasMatch(replay)) unread.add(symbol);
    }
    expect(unwritten, isEmpty, reason: 'declared but never written');
    expect(unread, isEmpty, reason: 'written but never read back');
  });
}
