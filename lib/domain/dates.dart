/// Calendar dates without times. A fitting is "on the 12th", not at an instant.
library;

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime? parseIsoDate(Object? s) {
  if (s is! String) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m == null) return null;
  final d = DateTime(
    int.parse(m.group(1)!),
    int.parse(m.group(2)!),
    int.parse(m.group(3)!),
  );
  return isoDate(d) == s ? d : null;
}

/// Adds calendar months, clamping the day: 31 Jan + 1 month = 28/29 Feb.
DateTime addMonths(DateTime d, int months) {
  final total = d.year * 12 + (d.month - 1) + months;
  final year = total ~/ 12;
  final month = total % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, d.day > lastDay ? lastDay : d.day);
}

/// Whole days from [from] to [to] (negative if [to] is earlier). Counted on
/// UTC dates so a daylight-saving change cannot lose a day.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// `8 Dec 2026`.
String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// `3 months ago`, `2 years ago`, `today` — how old a measurement is.
String formatAge(DateTime taken, DateTime today) {
  final days = daysBetween(taken, today);
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 31) return '$days days ago';
  var months = (today.year - taken.year) * 12 + today.month - taken.month;
  if (today.day < taken.day) months--;
  if (months < 1) months = 1;
  if (months < 24) return months == 1 ? '1 month ago' : '$months months ago';
  return '${months ~/ 12} years ago';
}
