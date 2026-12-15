/// Civil dates - the day a clean happened, the day money was handed over, the
/// day a clean is next due.
///
/// A due date is a **day**, not an instant. Every date the user asserts is held
/// as a `DateTime` in UTC with a zero time part, so that adding 90 days to it
/// can never land an hour early or late because a device changed timezone.
/// Recording times (`LedgerEvent.recordedAt`) are real instants and are kept
/// separate on purpose.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// The day [at] falls on, as a civil date.
DateTime civilDate(DateTime at) => DateTime.utc(at.year, at.month, at.day);

/// Today, read from the device clock in the device's own timezone.
///
/// Passed in explicitly everywhere in `lib/domain/` so that every rule in this
/// app can be tested on a fixed day.
DateTime todayLocal() => civilDate(DateTime.now());

/// `2026-12-15`.
String formatDate(DateTime date) {
  final d = civilDate(date);
  return '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// Reads `YYYY-MM-DD`, or `null` if [raw] is not one.
///
/// Rejects a date that does not exist (`2026-02-30`) rather than rolling it
/// forward into March, because a rolled date would quietly change a due date.
DateTime? parseDate(String raw) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(raw.trim());
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final date = DateTime.utc(year, month, day);
  if (date.month != month || date.day != day) return null;
  return date;
}

/// [date] plus [days] days.
DateTime addDays(DateTime date, int days) =>
    civilDate(date).add(Duration(days: days));

/// Whole days from [from] to [to]; negative when [to] is earlier.
int daysBetween(DateTime from, DateTime to) =>
    civilDate(to).difference(civilDate(from)).inDays;

/// A day written for a person: `15 Dec 2026`.
String formatDateHuman(DateTime date) {
  const months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final d = civilDate(date);
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}
