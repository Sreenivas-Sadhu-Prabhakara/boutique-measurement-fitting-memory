import 'package:flutter_test/flutter_test.dart';
import 'package:sukat/domain/billing.dart';
import 'package:sukat/domain/book.dart';
import 'package:sukat/domain/documents.dart';

Order orderWith(List<OrderLine> lines, TaxMode mode, {int paid = 0}) => Order(
  id: 'o',
  number: 7,
  forCustomerId: 'a',
  placedById: 'b',
  garmentKey: 'blouse',
  receivedOn: DateTime(2026, 12, 8),
  cutValues: {},
  lines: lines,
  taxMode: mode,
  payments: [if (paid > 0) Payment(DateTime(2026, 12, 8), paid)],
);

void main() {
  final s = ShopSettings()..gstRateBp = 500;

  test('no tax: total is the lines, balance after advance', () {
    final t = computeTotals(
      orderWith([OrderLine('Blouse', 2, 85000)], TaxMode.none, paid: 50000),
      s,
    );
    expect(t.total, 170000);
    expect(t.tax, 0);
    expect(t.balance, 120000);
  });

  test('GST same state, exclusive: CGST and SGST each half the rate', () {
    final t = computeTotals(
      orderWith([OrderLine('Lehenga', 1, 100000)], TaxMode.gstIntra),
      s,
    );
    expect(t.cgst, 2500);
    expect(t.sgst, 2500);
    expect(t.total, 105000);
  });

  test('GST same state, inclusive: halves equal, total unchanged', () {
    final inc = ShopSettings()
      ..gstRateBp = 500
      ..pricesIncludeTax = true;
    final t = computeTotals(
      orderWith([OrderLine('Lehenga', 1, 105000)], TaxMode.gstIntra),
      inc,
    );
    expect(t.taxable, 100000);
    expect(t.cgst, t.sgst);
    expect(t.total, 105000);

    // An awkward price: the taxable value absorbs the rounding paisa.
    final odd = computeTotals(
      orderWith([OrderLine('Alteration', 1, 33333)], TaxMode.gstIntra),
      inc,
    );
    expect(odd.cgst, odd.sgst);
    expect(odd.total, 33333);
    expect(odd.taxable + odd.cgst + odd.sgst, 33333);
  });

  test('GST other state is one IGST line at the full rate', () {
    final t = computeTotals(
      orderWith([OrderLine('Kurta', 3, 33333)], TaxMode.gstInter),
      s,
    );
    expect(t.igst, 5000); // 5% of 999.99 = 49.9995 → 50.00
    expect(t.cgst + t.sgst, 0);
    expect(t.total, 99999 + 5000);
  });

  test('Philippine VAT inclusive: 12/112 of the price', () {
    final ph = ShopSettings()
      ..pricesIncludeTax = true
      ..vatRateBp = 1200;
    final t = computeTotals(
      orderWith([OrderLine('Barong', 1, 112000)], TaxMode.vat),
      ph,
    );
    expect(t.vat, 12000);
    expect(t.taxable, 100000);
    expect(t.total, 112000);
  });

  test('a zero rate never invents tax', () {
    final t = computeTotals(
      orderWith([OrderLine('x', 1, 1000)], TaxMode.gstIntra),
      ShopSettings(),
    );
    expect(t.tax, 0);
    expect(t.total, 1000);
  });

  test('gaps are listed before a GST bill is copied', () {
    final gaps = billGaps(orderWith([], TaxMode.gstIntra), ShopSettings());
    expect(gaps, contains('The order has no priced lines.'));
    expect(gaps, contains('GSTIN is not set.'));
    expect(gaps.any((g) => g.startsWith('GST rate is not set')), isTrue);
    expect(gaps.any((g) => g.startsWith('SAC / HSN code')), isTrue);
    final full = ShopSettings()
      ..shopName = 'Rani Tailors'
      ..shopAddress = 'Mysuru'
      ..taxId = '29ABCDE1234F1Z5'
      ..gstRateBp = 500
      ..serviceCode = 'XXXX'
      ..placeOfSupply = '29-Karnataka';
    expect(
      billGaps(orderWith([OrderLine('x', 1, 1)], TaxMode.gstIntra), full),
      isEmpty,
    );
    expect(
      billGaps(orderWith([OrderLine('x', 1, 1)], TaxMode.none), ShopSettings()),
      isEmpty,
    );
  });

  test('bill text names payer, wearer, tax split and balance', () {
    final b = Book(
      settings: ShopSettings()
        ..shopName = 'Rani Tailors'
        ..taxId = '29ABCDE1234F1Z5'
        ..gstRateBp = 500,
      customers: [
        Customer(id: 'a', name: 'Priya'),
        Customer(id: 'b', name: 'Lakshmi'),
      ],
    );
    final text = billText(
      b,
      orderWith(
        [OrderLine('Blouse', 1, 100000)],
        TaxMode.gstIntra,
        paid: 50000,
      ),
    );
    expect(text, contains('TAX INVOICE WORKSHEET (GST)'));
    expect(text, contains('GSTIN: 29ABCDE1234F1Z5'));
    expect(text, contains('Bill to: Lakshmi'));
    expect(text, contains('Garment for: Priya'));
    expect(text, contains('CGST @ 2.5%: ₹25.00'));
    expect(text, contains('SGST @ 2.5%: ₹25.00'));
    expect(text, contains('Total: ₹1,050.00'));
    expect(text, contains('Balance due: ₹550.00'));
    expect(
      billText(b, orderWith([OrderLine('x', 1, 100)], TaxMode.none)),
      startsWith('ORDER BILL (not a tax invoice)'),
    );
  });
}
