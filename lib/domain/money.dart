/// Money as integer minor units (paise, centavos). Never `double`.
library;

enum Currency {
  inr('INR', '₹', indianGrouping: true),
  php('PHP', '₱', indianGrouping: false);

  const Currency(this.code, this.symbol, {required this.indianGrouping});

  final String code;
  final String symbol;

  /// India writes 12,34,567; the Philippines writes 1,234,567.
  final bool indianGrouping;

  static Currency fromCode(Object? code) => Currency.values.firstWhere(
    (c) => c.code == code,
    orElse: () => Currency.inr,
  );
}

/// The largest amount accepted anywhere: 1 crore rupees / 10 million pesos.
const int maxAmountMinor = 10000000 * 100;

String _group(String digits, bool indian) {
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  final rest = digits.substring(0, digits.length - 3);
  final size = indian ? 2 : 3;
  final parts = <String>[];
  for (var end = rest.length; end > 0; end -= size) {
    parts.insert(0, rest.substring(end - size < 0 ? 0 : end - size, end));
  }
  return '${parts.join(',')},$last3';
}

/// `₹1,23,456.50`, `₱1,234.00`. Always two decimals, so a bill lines up.
String formatMoney(int minor, Currency currency, {bool symbol = true}) {
  final neg = minor < 0;
  final a = minor.abs();
  final major = _group('${a ~/ 100}', currency.indianGrouping);
  final cents = (a % 100).toString().padLeft(2, '0');
  return '${neg ? '−' : ''}${symbol ? currency.symbol : ''}$major.$cents';
}

/// Reads a typed amount: `1250`, `1,250.5`, `₹1,250.50`. Returns minor units,
/// or null for anything that is not a non-negative amount with at most two
/// decimals and at most [maxAmountMinor].
int? parseMoney(String input) {
  var s = input.trim().replaceAll(RegExp(r'[₹₱,\s]'), '');
  if (s.toLowerCase().startsWith('rs.')) s = s.substring(3);
  final m = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final cents = (m.group(2) ?? '').padRight(2, '0');
  final value = int.parse(m.group(1)!) * 100 + int.parse(cents);
  return value > maxAmountMinor ? null : value;
}

/// Tax rate in basis points (1% = 100) shown as a percentage: `12`, `2.5`.
String formatRate(int basisPoints) {
  final whole = basisPoints ~/ 100;
  final rest = basisPoints % 100;
  if (rest == 0) return '$whole';
  final s = rest.toString().padLeft(2, '0');
  return '$whole.${s.endsWith('0') ? s[0] : s}';
}

/// Reads `12`, `2.5`, `0.25` as basis points. Null if not 0–100%.
int? parseRate(String input) {
  final m = RegExp(r'^(\d{1,3})(?:\.(\d{1,2}))?$').firstMatch(input.trim());
  if (m == null) return null;
  final bp =
      int.parse(m.group(1)!) * 100 +
      int.parse((m.group(2) ?? '').padRight(2, '0'));
  return bp > 10000 ? null : bp;
}
