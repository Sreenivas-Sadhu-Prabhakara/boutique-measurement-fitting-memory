import 'package:flutter_test/flutter_test.dart';
import 'package:sukat/domain/book.dart';
import 'package:sukat/domain/documents.dart';
import 'package:sukat/domain/garments.dart';
import 'package:sukat/domain/length.dart';
import 'package:sukat/domain/recall.dart';

final today = DateTime(2026, 12, 8);
Length inch(String s) => Length.tryParse(s, LengthUnit.inch)!;

Book meenaBook() {
  final b = Book();
  b.customers.add(
    Customer(id: 'meena', name: 'Meena', bodyNotes: 'Right shoulder lower'),
  );
  // Full blouse set two years ago, in shop.
  b.sets.add(
    MeasurementSet(
      id: 's1',
      customerId: 'meena',
      takenOn: DateTime(2024, 11, 1),
      values: {
        for (final p in garmentByKey('blouse').points) p.key: inch('10'),
        'bust': inch('34'),
        'waist': inch('28'),
        'armhole': inch('16'),
      },
    ),
  );
  // Bust and waist re-taken last month, sent by her daughter.
  b.sets.add(
    MeasurementSet(
      id: 's2',
      customerId: 'meena',
      takenOn: DateTime(2026, 11, 10),
      values: {'bust': inch('35'), 'waist': inch('29 1/2')},
      source: MeasureSource.sentRemotely,
    ),
  );
  return b;
}

void main() {
  final blouse = garmentByKey('blouse');

  group('recall', () {
    test('each point comes from the newest set that has it', () {
      final r = recall(meenaBook(), 'meena', blouse, today);
      final byKey = {for (final p in r.points) p.point.key: p};
      expect(byKey['bust']!.body, inch('35'));
      expect(byKey['bust']!.takenOn, DateTime(2026, 11, 10));
      expect(byKey['armhole']!.body, inch('16'));
      expect(byKey['armhole']!.takenOn, DateTime(2024, 11, 1));
      expect(r.isComplete, isTrue);
    });

    test('old points are flagged stale, fresh ones are not', () {
      final r = recall(meenaBook(), 'meena', blouse, today);
      final stale = r.stale.map((p) => p.key).toSet();
      expect(stale, contains('armhole'));
      expect(stale, isNot(contains('bust')));
    });

    test('a remotely sent set is reported', () {
      expect(recall(meenaBook(), 'meena', blouse, today).hasRemote, isTrue);
    });

    test('missing points for a garment never measured', () {
      final r = recall(meenaBook(), 'meena', garmentByKey('trousers'), today);
      expect(r.isComplete, isFalse);
      expect(r.missing.map((p) => p.key), contains('inseam'));
      expect(r.cutValues.containsKey('inseam'), isFalse);
      expect(r.cutValues['waist'], inch('29 1/2'));
    });

    test('a standing correction is added to the cut, per garment', () {
      final b = meenaBook();
      b.customer('meena')!.standing['blouse.armhole'] = inch('1/2');
      final r = recall(b, 'meena', blouse, today);
      final arm = r.points.firstWhere((p) => p.point.key == 'armhole');
      expect(arm.body, inch('16'));
      expect(arm.cut, inch('16 1/2'));
      // The same correction does not leak into a dress.
      final d = recall(b, 'meena', garmentByKey('dress'), today);
      expect(
        d.points.firstWhere((p) => p.point.key == 'armhole').cut,
        inch('16'),
      );
    });

    test('unknown customer recalls nothing', () {
      expect(recall(Book(), 'x', blouse, today).missing, hasLength(12));
    });
  });

  group('checking a new set', () {
    final previous = {'bust': inch('34'), 'waist': inch('28')};

    test('swapped digits are queried', () {
      final w = checkEntry(
        {'bust': inch('43')},
        previous,
        changeLimitPercent: 8,
      );
      expect(w.single.kind, WarningKind.bigChange);
      expect(w.single.message(LengthUnit.inch), contains('34 in last time'));
    });

    test('a normal change passes', () {
      final w = checkEntry(
        {'bust': inch('35'), 'waist': inch('29')},
        previous,
        changeLimitPercent: 8,
      );
      expect(w, isEmpty);
    });

    test('centimetres typed into an inch field are out of range', () {
      final w = checkEntry({'bust': inch('88')}, {}, changeLimitPercent: 8);
      expect(w.single.kind, WarningKind.outOfRange);
    });

    test('a limit of 0 switches the change check off', () {
      expect(
        checkEntry({'bust': inch('43')}, previous, changeLimitPercent: 0),
        isEmpty,
      );
    });
  });

  test('diff between sets lists only changed common points', () {
    final b = meenaBook();
    final changes = diffSets(b.sets[0], b.sets[1]);
    expect(changes.map((c) => c.point.key), ['bust', 'waist']);
    expect(changes.first.delta, inch('1'));
  });

  group('fitting memory', () {
    Order order(Book b, List<FitAdjustment> adj) {
      final o = Order(
        id: 'o1',
        number: 1,
        forCustomerId: 'meena',
        placedById: 'meena',
        garmentKey: 'blouse',
        receivedOn: today,
        cutValues: {},
        adjustments: adj,
      );
      b.orders.add(o);
      return o;
    }

    test('closing a fitting carries forward only flagged changes', () {
      final b = meenaBook();
      final o = order(b, [
        FitAdjustment('armhole', inch('1/2')),
        FitAdjustment('waist', -inch('1/4'), carryForward: false),
      ]);
      final changed = closeFitting(b, o);
      expect(changed, {'blouse.armhole': inch('1/2')});
      expect(b.customer('meena')!.standing, {'blouse.armhole': inch('1/2')});
      expect(o.fittingClosed, isTrue);
    });

    test('closing twice does not double the correction', () {
      final b = meenaBook();
      final o = order(b, [FitAdjustment('armhole', inch('1/2'))]);
      closeFitting(b, o);
      expect(closeFitting(b, o), isEmpty);
      expect(b.customer('meena')!.standing['blouse.armhole'], inch('1/2'));
    });

    test('corrections accumulate and cancel out to nothing', () {
      final b = meenaBook();
      b.customer('meena')!.standing['blouse.armhole'] = inch('1/2');
      closeFitting(b, order(b, [FitAdjustment('armhole', -inch('1/2'))]));
      expect(b.customer('meena')!.standing, isEmpty);
    });

    test('the next order is cut with the learned correction', () {
      final b = meenaBook();
      closeFitting(b, order(b, [FitAdjustment('bust', inch('3/4'))]));
      final r = recall(b, 'meena', blouse, today);
      expect(r.cutValues['bust'], inch('35 3/4'));
      final slip = measurementSlip(b, r, 'meena', LengthUnit.inch, today);
      expect(slip, contains('Bust / chest: 35 3/4 (body 35 +3/4)'));
      expect(slip, contains('[re-measure: 2 years ago]'));
      expect(slip, contains('Body notes: Right shoulder lower'));
    });
  });

  test('upcoming lists trials then due dates, soonest first', () {
    final b = meenaBook();
    Order o(int n, OrderStatus st, {DateTime? trial, DateTime? due}) => Order(
      id: 'o$n',
      number: n,
      forCustomerId: 'meena',
      placedById: 'meena',
      garmentKey: 'blouse',
      receivedOn: today,
      cutValues: {},
      status: st,
      trialOn: trial,
      dueOn: due,
    );
    b.orders.addAll([
      o(1, OrderStatus.cutting, trial: DateTime(2026, 12, 10)),
      o(
        2,
        OrderStatus.ready,
        trial: DateTime(2026, 12, 1),
        due: DateTime(2026, 12, 6),
      ),
      o(3, OrderStatus.delivered, due: DateTime(2026, 12, 9)),
      o(4, OrderStatus.received, due: DateTime(2027, 1, 30)),
    ]);
    final list = upcoming(b, today);
    expect(
      [for (final e in list) (e.$1.number, e.$3)],
      [(2, 'Due'), (1, 'Trial')],
    );
  });
}
