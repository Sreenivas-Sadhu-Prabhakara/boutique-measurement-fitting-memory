import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sukat/data/book_repository.dart';
import 'package:sukat/data/book_store.dart';
import 'package:sukat/domain/length.dart';
import 'package:sukat/main.dart';

/// The real widget tree over a book held in memory: add a customer, measure
/// them once, and the numbers come back for the order.
Future<BookStore> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(480, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = BookStore(BookRepository.unavailable());
  await tester.pumpWidget(SukatApp(store: store, today: DateTime(2026, 12, 8)));
  await tester.pumpAndSettle();
  return store;
}

void main() {
  testWidgets('empty book invites the first customer', (tester) async {
    await pumpApp(tester);
    expect(find.text('Sukat'), findsOneWidget);
    expect(find.textContaining('No customers yet'), findsOneWidget);
    expect(find.text('New customer'), findsOneWidget);
  });

  testWidgets('measure once, recall for the order', (tester) async {
    final store = await pumpApp(tester);

    await tester.tap(find.text('New customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save customer'));
    await tester.pumpAndSettle();
    expect(find.text('A name is needed'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Meena');
    await tester.tap(find.text('Save customer'));
    await tester.pumpAndSettle();

    // On her page, with no consent recorded yet.
    expect(find.text('Meena'), findsOneWidget);
    expect(find.textContaining('No consent recorded'), findsOneWidget);
    expect(find.textContaining('12 not measured yet'), findsOneWidget);

    await tester.tap(find.text('Measure'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('m-bust')), '34 1/2');
    await tester.enterText(find.byKey(const ValueKey('m-waist')), 'abc');
    await tester.ensureVisible(find.text('Save measurements'));
    await tester.tap(find.text('Save measurements'));
    await tester.pumpAndSettle();
    expect(find.text('Write it like 34, 34.5 or 34 1/2'), findsOneWidget);
    expect(store.book.sets, isEmpty, reason: 'nothing saved with an error');

    await tester.enterText(find.byKey(const ValueKey('m-waist')), '28');
    await tester.ensureVisible(find.text('Save measurements'));
    await tester.tap(find.text('Save measurements'));
    await tester.pumpAndSettle();

    expect(store.book.sets.single.values['bust'], Length.inches(34, 8));
    expect(find.text('34 1/2'), findsOneWidget);
    expect(find.textContaining('10 not measured yet'), findsOneWidget);

    // Same body, read in centimetres.
    await tester.tap(find.text('cm').first);
    await tester.pumpAndSettle();
    expect(find.text('87.6'), findsOneWidget);

    // A second measure with digits swapped is queried before saving.
    await tester.tap(find.text('Measure'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('inches'));
    await tester.pumpAndSettle();
    expect(find.text('last: 34 1/2 in'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('m-bust')), '43 1/2');
    await tester.ensureVisible(find.text('Save measurements'));
    await tester.tap(find.text('Save measurements'));
    await tester.pumpAndSettle();
    expect(find.text('Check these before saving'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(store.book.sets, hasLength(1));
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Start the order despite missing points: it freezes what is known.
    await tester.ensureVisible(find.text('New order'));
    await tester.tap(find.text('New order'));
    await tester.pumpAndSettle();
    expect(find.text('Some measurements are missing'), findsOneWidget);
    await tester.tap(find.text('Start order'));
    await tester.pumpAndSettle();

    expect(find.text('#1 Saree blouse'), findsOneWidget);
    final order = store.book.orders.single;
    expect(order.cutValues['bust'], Length.inches(34, 8));
    expect(order.unit, LengthUnit.cm);
    expect(find.text('87.6 cm'), findsOneWidget);
    expect(find.text('Balance due'), findsOneWidget);
  });
}
