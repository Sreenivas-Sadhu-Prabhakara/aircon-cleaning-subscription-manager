/// Money for the subscription book.
///
/// Every amount in this app is a whole number of **centavos** held in an `int`.
/// One Philippine peso is 100 centavos. Integers are used instead of `double`
/// because a prepaid block gets split across units and again across services,
/// and the parts must add back up to the price the household actually paid -
/// which binary floating point cannot promise.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// Centavos in one peso.
const int centavosPerPeso = 100;

/// The largest amount a single record may hold: PHP 10,000,000.00 in centavos.
///
/// Bigger than any aircon cleaning block, small enough that multiplying it by a
/// service count cannot overflow an `int`.
const int maxAmountCentavos = 1000000000;

/// Formats [centavos] as pesos for display, e.g. `PHP 2,400.00`.
///
/// Always two decimal places and always the `PHP` marker, because a figure on
/// this screen is either money a household handed over or money the firm still
/// owes in work, and neither should be readable as a bare number. The marker
/// is the ASCII code, not the peso sign: see test/ascii_strings_test.dart.
String formatPesos(int centavos, {bool withCode = true}) {
  final negative = centavos < 0;
  final abs = negative ? -centavos : centavos;
  final major = abs ~/ centavosPerPeso;
  final frac = (abs % centavosPerPeso).toString().padLeft(2, '0');
  final body = '${_groupThousands(major.toString())}.$frac';
  return '${negative ? '-' : ''}${withCode ? 'PHP ' : ''}$body';
}

String _groupThousands(String digits) {
  if (digits.length <= 3) return digits;
  final out = <String>[];
  var end = digits.length;
  while (end > 3) {
    out.insert(0, digits.substring(end - 3, end));
    end -= 3;
  }
  out.insert(0, digits.substring(0, end));
  return out.join(',');
}

/// Renders [centavos] for a text field, e.g. `2400.00`. No code, no grouping,
/// so what comes back out of the field can be read by [parsePesos].
String centavosToInput(int centavos) {
  final negative = centavos < 0;
  final abs = negative ? -centavos : centavos;
  final frac = (abs % centavosPerPeso).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}${abs ~/ centavosPerPeso}.$frac';
}

/// Reads a typed peso amount and returns centavos, or `null` if [raw] is not a
/// number this app will accept.
///
/// Accepts `2400`, `2,400`, `2400.50`, `PHP 2400`, `P2400`. A fraction longer
/// than two digits is **rejected rather than rounded** - a third decimal place
/// in a price means a typo, and silently dropping it would change the amount
/// the household is told to pay.
int? parsePesos(String raw) {
  var s = raw.trim().toLowerCase();
  if (s.isEmpty) return null;
  for (final marker in const <String>['php', 'p']) {
    if (s.startsWith(marker)) {
      s = s.substring(marker.length).trim();
      break;
    }
  }
  s = s.replaceAll(',', '').trim();
  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(s);
  if (match == null) return null;
  final major = int.tryParse(match.group(1)!);
  if (major == null || major > maxAmountCentavos ~/ centavosPerPeso) {
    return null;
  }
  final fracText = match.group(2);
  final frac = fracText == null ? 0 : int.parse(fracText.padRight(2, '0'));
  return major * centavosPerPeso + frac;
}

/// Splits [total] centavos into [parts] shares, largest first.
///
/// **Rounding rule, stated once and tested:** each share is
/// `total ~/ parts` (floor division), and the remainder is handed out one
/// centavo at a time to the **earliest** shares. The shares therefore always
/// sum to exactly [total] - no centavo is created and none disappears when a
/// household buys one block covering three aircon units.
///
/// Throws [ArgumentError] when [parts] is not positive or [total] is negative:
/// a negative block price is a bug, not a discount.
List<int> splitEvenly(int total, int parts) {
  if (parts <= 0) throw ArgumentError.value(parts, 'parts', 'must be positive');
  if (total < 0) {
    throw ArgumentError.value(total, 'total', 'must not be negative');
  }
  final base = total ~/ parts;
  final remainder = total % parts;
  return List<int>.generate(parts, (i) => i < remainder ? base + 1 : base);
}

/// The value of each service in a block of [services] services priced at
/// [total] centavos, in delivery order.
///
/// **Rounding rule, stated once and tested:** every service except the last is
/// worth `total ~/ services`; the **last** service carries the remainder. The
/// deliberate consequence is that part-way through a block the firm's earned
/// revenue is never over-stated and the obligation it still owes is never
/// under-stated. The parts still sum to exactly [total].
List<int> serviceValues(int total, int services) {
  if (services <= 0) {
    throw ArgumentError.value(services, 'services', 'must be positive');
  }
  if (total < 0) {
    throw ArgumentError.value(total, 'total', 'must not be negative');
  }
  final base = total ~/ services;
  return List<int>.generate(
    services,
    (i) => i == services - 1 ? total - base * (services - 1) : base,
  );
}

/// The value of the first [delivered] services of a block of [services]
/// services priced at [total].
///
/// Clamped to the block: delivering more services than were bought cannot earn
/// more than the block is worth. The surplus is a service with no payment
/// behind it, and [Obligations] reports it as exactly that rather than as
/// revenue.
int earnedValue(int total, int services, int delivered) {
  if (delivered <= 0) return 0;
  final values = serviceValues(total, services);
  final n = delivered > services ? services : delivered;
  var sum = 0;
  for (var i = 0; i < n; i++) {
    sum += values[i];
  }
  return sum;
}
