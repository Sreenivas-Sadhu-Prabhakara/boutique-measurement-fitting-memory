import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sukat/domain/book.dart';
import 'package:sukat/domain/length.dart';
import 'package:sukat/domain/money.dart';
import 'package:sukat/domain/privacy.dart';

Book family() {
  final b = Book();
  b.customers.addAll([
    Customer(id: 'amma', name: 'Lakshmi', phone: '98450 12345'),
    Customer(id: 'priya', name: 'Priya', relation: 'daughter, Dubai'),
    Customer(id: 'ravi', name: 'Ravi'),
    Customer(id: 'tess', name: 'Tess Santos', phone: '0917 555 0101'),
  ]);
  b.linkHousehold('amma', 'priya');
  return b;
}

void main() {
  group('household', () {
    test('linking makes relatives both ways', () {
      final b = family();
      expect(b.relativesOf('amma').map((c) => c.id), ['priya']);
      expect(b.relativesOf('priya').map((c) => c.id), ['amma']);
      expect(b.relativesOf('ravi'), isEmpty);
    });

    test('linking into a family joins that family', () {
      final b = family();
      b.linkHousehold('ravi', 'priya');
      expect(b.relativesOf('amma').map((c) => c.id).toSet(), {'priya', 'ravi'});
    });

    test('two families merge into one', () {
      final b = family();
      b.customers.add(Customer(id: 'x', name: 'X'));
      b.linkHousehold('ravi', 'x');
      b.linkHousehold('ravi', 'amma');
      expect(b.relativesOf('x').map((c) => c.id).toSet(), {
        'ravi',
        'amma',
        'priya',
      });
    });

    test('the anchor leaving does not break the rest', () {
      final b = family();
      b.customers.add(Customer(id: 'son', name: 'Son'));
      b.linkHousehold('amma', 'son');
      b.unlinkHousehold('amma');
      expect(b.relativesOf('amma'), isEmpty);
      expect(b.relativesOf('priya').map((c) => c.id), ['son']);
    });
  });

  test('search by name, relation or phone digits; erased never listed', () {
    final b = family();
    expect(b.search('pri').map((c) => c.id), ['priya']);
    expect(b.search('dubai').map((c) => c.id), ['priya']);
    expect(b.search('5550').map((c) => c.id), ['tess']);
    expect(b.search('tesssantos').map((c) => c.id), ['tess']);
    expect(b.search('').length, 4);
    b.customer('ravi')!.erased = true;
    expect(b.search('').length, 3);
  });

  test('order numbers continue from the highest', () {
    final b = family();
    expect(b.nextOrderNumber, 1);
    b.orders.add(
      Order(
        id: 'o',
        number: 41,
        forCustomerId: 'amma',
        placedById: 'amma',
        garmentKey: 'blouse',
        receivedOn: DateTime(2026, 1, 1),
        cutValues: {},
      ),
    );
    expect(b.nextOrderNumber, 42);
  });

  group('storage format', () {
    Book full() {
      final b = family();
      b.settings
        ..currency = Currency.php
        ..unit = LengthUnit.cm
        ..vatRateBp = 1200
        ..pricesIncludeTax = true;
      b.customer('amma')!
        ..consentOn = DateTime(2026, 12, 1)
        ..fit = FitPreference.relaxed
        ..standing['blouse.armhole'] = Length.inches(0, 8);
      b.sets.add(
        MeasurementSet(
          id: 's',
          customerId: 'amma',
          takenOn: DateTime(2026, 12, 1),
          values: {'bust': Length.mm(912)},
          unit: LengthUnit.cm,
          source: MeasureSource.fromGarment,
        ),
      );
      b.orders.add(
        Order(
          id: 'o',
          number: 1,
          forCustomerId: 'priya',
          placedById: 'amma',
          garmentKey: 'dress',
          receivedOn: DateTime(2026, 12, 2),
          dueOn: DateTime(2026, 12, 20),
          cutValues: {'bust': Length.mm(912)},
          lines: [OrderLine('Gown', 1, 450000)],
          payments: [Payment(DateTime(2026, 12, 2), 200000, 'GCash')],
          adjustments: [FitAdjustment('waist', -Length.mm(10))],
          taxMode: TaxMode.vat,
          status: OrderStatus.trial,
        ),
      );
      return b;
    }

    test('round trip through JSON keeps everything', () {
      final before = full();
      final text = jsonEncode(before.toJson());
      final after = Book.fromJson(jsonDecode(text));
      expect(jsonEncode(after.toJson()), text);
      expect(after.settings.currency, Currency.php);
      expect(
        after.customer('amma')!.standing['blouse.armhole'],
        Length.inches(0, 8),
      );
      expect(after.orders.single.paidMinor, 200000);
      expect(after.relativesOf('priya').single.id, 'amma');
    });

    test('malformed records are skipped, not fatal', () {
      final b = Book.fromJson({
        'customers': [
          {'id': 'a', 'name': 'A'},
          {'name': 'no id'},
          'garbage',
        ],
        'sets': [
          {'id': 's', 'customerId': 'a', 'takenOn': 'not a date'},
        ],
        'orders': [
          {'id': 'o', 'receivedOn': '2026-12-01', 'lines': 'nope'},
        ],
      });
      expect(b.customers.single.id, 'a');
      expect(b.sets, isEmpty);
      expect(b.orders.single.lines, isEmpty);
      expect(Book.fromJson('nonsense').customers, isEmpty);
      final wrongTypes = Book.fromJson({
        'settings': {'unit': 3, 'currency': false, 'staleMonths': 'x'},
        'sets': [
          {'id': 's', 'customerId': 'a', 'takenOn': '2026-01-01', 'unit': 7},
        ],
      });
      expect(wrongTypes.settings.unit, LengthUnit.inch);
      expect(wrongTypes.settings.staleMonths, 12);
      expect(wrongTypes.sets.single.unit, LengthUnit.inch);
    });
  });

  group('privacy', () {
    Book withData() {
      final b = family();
      b.customer('priya')!
        ..bodyNotes = 'Scar on left arm'
        ..standing['dress.waist'] = Length.mm(10);
      b.sets.add(
        MeasurementSet(
          id: 's',
          customerId: 'priya',
          takenOn: DateTime(2026, 12, 1),
          values: {'bust': Length.mm(880)},
        ),
      );
      b.orders.add(
        Order(
          id: 'o',
          number: 1,
          forCustomerId: 'priya',
          placedById: 'amma',
          garmentKey: 'dress',
          receivedOn: DateTime(2026, 12, 2),
          cutValues: {'bust': Length.mm(880)},
          styleNotes: 'Hide the scar',
          lines: [OrderLine('Gown', 1, 450000)],
          adjustments: [FitAdjustment('waist', Length.mm(10))],
        ),
      );
      return b;
    }

    test('export holds the customer, relatives, measurements and orders', () {
      final e = customerExport(withData(), 'priya');
      expect((e['customer'] as Map)['bodyNotes'], 'Scar on left arm');
      expect((e['relatives'] as List).single, {
        'name': 'Lakshmi',
        'relation': '',
      });
      expect(e['measurements'], hasLength(1));
      expect(e['orders'], hasLength(1));
      expect(customerExport(withData(), 'nobody'), isEmpty);
    });

    test('erasing removes body data but keeps the order money', () {
      final b = withData();
      expect(eraseCustomer(b, 'priya'), isFalse);
      final c = b.customer('priya')!;
      expect(c.erased, isTrue);
      expect(c.name, 'Erased customer');
      expect(c.bodyNotes, isEmpty);
      expect(c.standing, isEmpty);
      expect(b.sets, isEmpty);
      expect(b.relativesOf('amma'), isEmpty);
      final o = b.orders.single;
      expect(o.cutValues, isEmpty);
      expect(o.styleNotes, isEmpty);
      expect(o.adjustments, isEmpty);
      expect(o.lines.single.amountMinor, 450000);
      expect(b.search('').map((c) => c.id), isNot(contains('priya')));
    });

    test('a customer with no orders is removed entirely', () {
      final b = withData();
      expect(eraseCustomer(b, 'ravi'), isTrue);
      expect(b.customer('ravi'), isNull);
    });
  });
}
