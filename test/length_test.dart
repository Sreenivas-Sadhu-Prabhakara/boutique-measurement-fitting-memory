import 'package:flutter_test/flutter_test.dart';
import 'package:sukat/domain/length.dart';

void main() {
  Length? inch(String s) => Length.tryParse(s, LengthUnit.inch);
  Length? cm(String s) => Length.tryParse(s, LengthUnit.cm);

  group('parsing what a tailor writes', () {
    test('inch forms all mean the same length', () {
      final expected = Length.inches(34, 8);
      for (final s in ['34 1/2', '34-1/2', '34.5', '34½', '34 ½', '34 1/2"']) {
        expect(inch(s), expected, reason: s);
      }
    });

    test('quarters, eighths and sixteenths are exact', () {
      expect(inch('14 1/4'), Length.inches(14, 4));
      expect(inch('14 3/8'), Length.inches(14, 6));
      expect(inch('14⅞'), Length.inches(14, 14));
      expect(inch('1/16'), Length.inches(0, 1));
    });

    test('centimetres, with point or comma', () {
      expect(cm('87.5'), Length.mm(875));
      expect(cm('87,5'), Length.mm(875));
      expect(cm('87'), Length.mm(870));
    });

    test('a trailing unit overrides the field unit', () {
      expect(inch('80 cm'), Length.mm(800));
      expect(cm('10 in'), Length.inches(10));
    });

    test('signed values for fitting adjustments', () {
      expect(inch('+1/2'), Length.inches(0, 8));
      expect(inch('-1/4'), -Length.inches(0, 4));
      expect(inch('−1'), -Length.inches(1));
    });

    test('nonsense is refused, not guessed', () {
      for (final s in ['', 'abc', '3/0', '5/4', '34..5', '1 2 3', '12.3456']) {
        expect(inch(s), isNull, reason: s);
      }
    });
  });

  group('exact conversion', () {
    test('one inch is exactly 2.54 cm', () {
      expect(Length.inches(1).format(LengthUnit.cm), '2.5');
      expect(Length.inches(100).format(LengthUnit.cm), '254');
      expect(Length.inches(1).ticks * 10, Length.mm(254).ticks);
    });

    test('inches to cm and back does not drift', () {
      final bust = inch('34 1/2')!;
      expect(bust.format(LengthUnit.cm), '87.6');
      expect(bust.format(LengthUnit.inch), '34 1/2');
      // Adding many quarter-inches stays exact.
      var sum = Length.zero;
      for (var i = 0; i < 400; i++) {
        sum += inch('1/4')!;
      }
      expect(sum, Length.inches(100));
    });
  });

  group('formatting', () {
    test('inches reduce the fraction', () {
      expect(Length.inches(14, 4).format(LengthUnit.inch), '14 1/4');
      expect(Length.inches(14, 2).format(LengthUnit.inch), '14 1/8');
      expect(Length.inches(14).format(LengthUnit.inch), '14');
      expect(Length.inches(0, 8).format(LengthUnit.inch), '1/2');
    });

    test('cm shows at most one decimal, dropping .0', () {
      expect(Length.mm(875).format(LengthUnit.cm), '87.5');
      expect(Length.mm(870).format(LengthUnit.cm), '87');
      expect(Length.mm(870).format(LengthUnit.cm, withUnit: true), '87 cm');
    });

    test('signed adjustments', () {
      expect(Length.inches(0, 8).format(LengthUnit.inch, signed: true), '+1/2');
      expect((-Length.inches(1, 4)).format(LengthUnit.inch), '−1 1/4');
      expect(Length.zero.format(LengthUnit.inch, signed: true), '0');
    });

    test('a decimal inch rounds to the nearest sixteenth for display', () {
      expect(inch('34.3')!.format(LengthUnit.inch), '34 5/16');
    });
  });

  test('divRound rounds half away from zero', () {
    expect(divRound(5, 2), 3);
    expect(divRound(-5, 2), -3);
    expect(divRound(4, 3), 1);
    expect(divRound(-4, 3), -1);
  });
}
