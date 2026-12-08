/// Body lengths, held exactly.
///
/// Indian tailors mostly measure in inches and quarter-inches; Philippine
/// modistas use inches or centimetres; a relative abroad may send either. A
/// measurement taken in one unit and read back in the other must not drift, so
/// every length is an integer count of **ticks**, chosen so that both a
/// millimetre and a sixteenth of an inch are whole numbers of ticks:
///
///  * 1 mm        = 160 ticks
///  * 1 inch      = 25.4 mm = 4064 ticks
///  * 1/16 inch   = 254 ticks
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

enum LengthUnit {
  inch('in'),
  cm('cm');

  const LengthUnit(this.symbol);
  final String symbol;

  static LengthUnit fromName(Object? name) => LengthUnit.values.firstWhere(
    (u) => u.name == name,
    orElse: () => LengthUnit.inch,
  );
}

/// Integer division rounding half away from zero. [b] must be positive.
int divRound(int a, int b) {
  assert(b > 0);
  final q = (a.abs() * 2 + b) ~/ (b * 2);
  return a < 0 ? -q : q;
}

class Length implements Comparable<Length> {
  const Length(this.ticks);

  static const int ticksPerMm = 160;
  static const int ticksPerCm = 1600;
  static const int ticksPerInch = 4064;
  static const int ticksPerSixteenth = 254;
  static const Length zero = Length(0);

  final int ticks;

  factory Length.inches(int whole, [int sixteenths = 0]) =>
      Length(whole * ticksPerInch + sixteenths * ticksPerSixteenth);

  factory Length.mm(int mm) => Length(mm * ticksPerMm);

  bool get isZero => ticks == 0;
  bool get isNegative => ticks < 0;

  Length operator +(Length other) => Length(ticks + other.ticks);
  Length operator -(Length other) => Length(ticks - other.ticks);
  Length operator -() => Length(-ticks);
  Length abs() => Length(ticks.abs());

  /// Whole millimetres, rounded — used for range checks and comparisons.
  int get roundedMm => divRound(ticks, ticksPerMm);

  @override
  int compareTo(Length other) => ticks.compareTo(other.ticks);

  @override
  bool operator ==(Object other) => other is Length && other.ticks == ticks;

  @override
  int get hashCode => ticks.hashCode;

  @override
  String toString() => format(LengthUnit.cm);

  /// Reads what a tailor types.
  ///
  /// Inches: `34`, `34.5`, `34 1/2`, `34-1/2`, `1/2`, `34½`, `34 ¼`.
  /// Centimetres: `87`, `87.5`, `87,5`.
  /// A leading `+` or `-` is allowed (for fitting adjustments); a trailing
  /// `in`, `"`, `cm` overrides [unit]. Returns null for anything else.
  static Length? tryParse(String input, LengthUnit unit) {
    var s = input.trim().toLowerCase();
    if (s.isEmpty) return null;
    if (s.endsWith('cm')) {
      unit = LengthUnit.cm;
      s = s.substring(0, s.length - 2).trim();
    } else if (s.endsWith('in')) {
      unit = LengthUnit.inch;
      s = s.substring(0, s.length - 2).trim();
    } else if (s.endsWith('"')) {
      unit = LengthUnit.inch;
      s = s.substring(0, s.length - 1).trim();
    }
    var sign = 1;
    if (s.startsWith('+')) {
      s = s.substring(1).trim();
    } else if (s.startsWith('-') || s.startsWith('−')) {
      sign = -1;
      s = s.substring(1).trim();
    }
    for (final e in _vulgar.entries) {
      s = s.replaceAll(e.key, ' ${e.value}');
    }
    s = s.replaceAll(',', '.').trim();
    if (s.isEmpty) return null;

    final perUnit = unit == LengthUnit.inch ? ticksPerInch : ticksPerCm;

    // whole + fraction, e.g. "34 1/2", "34-1/2", "1/2"
    final frac = RegExp(r'^(?:(\d{1,3})[\s-]+)?(\d{1,2})\s*/\s*(\d{1,2})$');
    final m = frac.firstMatch(s);
    if (m != null) {
      final whole = int.parse(m.group(1) ?? '0');
      final num = int.parse(m.group(2)!);
      final den = int.parse(m.group(3)!);
      if (den == 0 || num >= den) return null;
      final ticks = whole * perUnit + divRound(num * perUnit, den);
      return Length(sign * ticks);
    }

    final dec = RegExp(r'^(\d{1,3})(?:\.(\d{1,3}))?$').firstMatch(s);
    if (dec == null) return null;
    final whole = int.parse(dec.group(1)!);
    final fracDigits = dec.group(2) ?? '';
    var scale = 1;
    for (var i = 0; i < fracDigits.length; i++) {
      scale *= 10;
    }
    final fracValue = fracDigits.isEmpty ? 0 : int.parse(fracDigits);
    final ticks = whole * perUnit + divRound(fracValue * perUnit, scale);
    return Length(sign * ticks);
  }

  static const Map<String, String> _vulgar = {
    '½': '1/2',
    '¼': '1/4',
    '¾': '3/4',
    '⅛': '1/8',
    '⅜': '3/8',
    '⅝': '5/8',
    '⅞': '7/8',
  };

  /// Shows the length the way a tailor writes it: inches to the nearest
  /// sixteenth as a reduced fraction (`34 1/2`), centimetres to one decimal
  /// (`87.5`). [signed] adds `+` to positive values, for adjustments.
  String format(LengthUnit unit, {bool signed = false, bool withUnit = false}) {
    final sign = ticks < 0 ? '−' : (signed && ticks > 0 ? '+' : '');
    final a = ticks.abs();
    String body;
    if (unit == LengthUnit.inch) {
      final sixteenths = divRound(a, ticksPerSixteenth);
      final whole = sixteenths ~/ 16;
      var num = sixteenths % 16;
      var den = 16;
      while (num != 0 && num.isEven) {
        num ~/= 2;
        den ~/= 2;
      }
      if (num == 0) {
        body = '$whole';
      } else if (whole == 0) {
        body = '$num/$den';
      } else {
        body = '$whole $num/$den';
      }
    } else {
      final tenths = divRound(a, ticksPerCm ~/ 10);
      body = tenths % 10 == 0
          ? '${tenths ~/ 10}'
          : '${tenths ~/ 10}.${tenths % 10}';
    }
    if (body == '0') return withUnit ? '0 ${unit.symbol}' : '0';
    final out = '$sign$body';
    return withUnit ? '$out ${unit.symbol}' : out;
  }
}
