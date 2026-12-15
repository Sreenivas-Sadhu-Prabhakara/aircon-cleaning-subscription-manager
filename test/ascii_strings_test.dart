import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// **Why this test exists.**
///
/// Flutter's web engine fetches a Noto fallback font from Google's CDN *per
/// character* for characters it decides the registered font does not cover -
/// an em dash, a middle dot or a curly apostrophe is enough to trigger it,
/// even when the bundled font declares those glyphs. This app promises it
/// makes no network call at all, so the interface text is held to plain ASCII
/// and the promise is kept by a test rather than by remembering.
///
/// The allow-list is **empirical**, not a style rule: it is the set of
/// non-ASCII characters this app has established it can draw without a font
/// being fetched. It is empty, because the app needs no peso sign (it writes
/// `PHP`) and no typographic punctuation. **Re-verify it after any Flutter SDK
/// upgrade.**
void main() {
  /// Non-ASCII characters allowed in `lib/`. Pinned, and empty on purpose.
  const Set<int> allowedNonAscii = <int>{};

  test('every source file under lib/ is plain ASCII', () {
    final offences = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsStringSync().split('\n');
      for (var i = 0; i < lines.length; i++) {
        for (final unit in lines[i].runes) {
          if (unit > 0x7F && !allowedNonAscii.contains(unit)) {
            offences.add(
              '${entity.path}:${i + 1}: U+'
              '${unit.toRadixString(16).toUpperCase().padLeft(4, '0')}',
            );
          }
        }
      }
    }
    expect(
      offences,
      isEmpty,
      reason:
          'Non-ASCII text in the interface makes Flutter web fetch a fallback '
          'font from a CDN, which breaks the no-network promise. Use "-" for a '
          'dash and a straight apostrophe, or add the character to '
          'allowedNonAscii after proving in a browser that no font is fetched.',
    );
  });

  test('the bundled font and its licence are both in the repository', () {
    for (final path in <String>[
      'fonts/Roboto-Regular.ttf',
      'fonts/Roboto-Medium.ttf',
      'fonts/Roboto-Bold.ttf',
      'fonts/Roboto_LICENSE.txt',
    ]) {
      expect(File(path).existsSync(), isTrue, reason: '$path is missing');
    }
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(
      pubspec,
      contains('family: Roboto'),
      reason:
          'the family name must be exactly Roboto, or the engine asks the '
          'CDN for the Roboto it cannot find',
    );
    expect(pubspec, contains('fonts/Roboto-Regular.ttf'));
    expect(
      File('lib/ui/theme.dart').readAsStringSync(),
      contains("fontFamily = 'Roboto'"),
      reason: 'the theme has to name the bundled family',
    );
  });

  test('no web build output is committed', () {
    // Trap: a built web app loads CanvasKit from a CDN unless it is built with
    // --no-web-resources-cdn. The repository ships the sources, never a build.
    for (final path in <String>[
      'web/main.dart.js',
      'web/flutter_service_worker.js',
      'docs/main.dart.js',
      'docs/flutter.js',
    ]) {
      expect(File(path).existsSync(), isFalse, reason: '$path is a build');
    }
    expect(Directory('web/canvaskit').existsSync(), isFalse);
    expect(File('.gitignore').readAsStringSync(), contains('/build/'));
  });
}
