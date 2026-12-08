/// Plain text the shop copies out: a measurement slip for the cutting master
/// or a relative, and a bill worksheet for the order.
library;

import 'billing.dart';
import 'book.dart';
import 'dates.dart';
import 'garments.dart';
import 'length.dart';
import 'money.dart';
import 'recall.dart';

/// A slip of the cutting measurements for one garment, in [unit].
String measurementSlip(
  Book book,
  Recall r,
  String customerId,
  LengthUnit unit,
  DateTime today,
) {
  final c = book.customer(customerId);
  final b = StringBuffer()
    ..writeln('${c?.name ?? 'Customer'} — ${r.garment.label}')
    ..writeln('Fit: ${c?.fit.label ?? FitPreference.regular.label}')
    ..writeln('Unit: ${unit.symbol} · printed ${formatDate(today)}')
    ..writeln();
  for (final p in r.points) {
    final cut = p.cut;
    if (cut == null) {
      b.writeln('${p.point.label}: — (not measured)');
      continue;
    }
    final adj = p.adjustment.isZero
        ? ''
        : ' (body ${p.body!.format(unit)} ${p.adjustment.format(unit, signed: true)})';
    final flag = p.stale
        ? '  [re-measure: ${formatAge(p.takenOn!, today)}]'
        : '';
    b.writeln('${p.point.label}: ${cut.format(unit)}$adj$flag');
  }
  if (c != null && c.bodyNotes.trim().isNotEmpty) {
    b
      ..writeln()
      ..writeln('Body notes: ${c.bodyNotes.trim()}');
  }
  if (c != null && c.styleNotes.trim().isNotEmpty) {
    b.writeln('Style: ${c.styleNotes.trim()}');
  }
  return b.toString().trimRight();
}

/// The measurements an order was cut to, for the workshop ticket.
String orderSlip(Book book, Order o) {
  final g = garmentByKey(o.garmentKey);
  final b = StringBuffer()
    ..writeln('Order #${o.number} — ${g.label}')
    ..writeln('For: ${book.nameOf(o.forCustomerId)}');
  if (o.dueOn != null) b.writeln('Due: ${formatDate(o.dueOn!)}');
  b.writeln();
  for (final p in g.points) {
    final v = o.cutValues[p.key];
    b.writeln(
      '${p.label}: ${v == null ? '—' : v.format(o.unit, withUnit: true)}',
    );
  }
  if (o.styleNotes.trim().isNotEmpty) {
    b
      ..writeln()
      ..writeln('Style: ${o.styleNotes.trim()}');
  }
  return b.toString().trimRight();
}

/// A bill worksheet for [o]: every figure the shop needs to write its
/// invoice. It is only a tax invoice if the shop's own registration and
/// numbering rules are met, and it says so.
String billText(Book book, Order o) {
  final s = book.settings;
  final cur = s.currency;
  String m(int v) => formatMoney(v, cur);
  final t = computeTotals(o, s);
  final isGst = o.taxMode == TaxMode.gstIntra || o.taxMode == TaxMode.gstInter;
  final b = StringBuffer();
  b.writeln(switch (o.taxMode) {
    TaxMode.none => 'ORDER BILL (not a tax invoice)',
    TaxMode.gstIntra || TaxMode.gstInter => 'TAX INVOICE WORKSHEET (GST)',
    TaxMode.vat => 'INVOICE WORKSHEET (VAT)',
  });
  if (s.shopName.isNotEmpty) b.writeln(s.shopName);
  if (s.shopAddress.isNotEmpty) b.writeln(s.shopAddress);
  if (s.taxId.isNotEmpty) b.writeln('${isGst ? 'GSTIN' : 'TIN'}: ${s.taxId}');
  b
    ..writeln('No.: ${o.number} · Date: ${formatDate(o.receivedOn)}')
    ..writeln('Bill to: ${book.nameOf(o.placedById)}');
  if (o.placedById != o.forCustomerId) {
    b.writeln('Garment for: ${book.nameOf(o.forCustomerId)}');
  }
  if (isGst && s.placeOfSupply.isNotEmpty) {
    b.writeln('Place of supply: ${s.placeOfSupply}');
  }
  if (isGst && s.serviceCode.isNotEmpty) b.writeln('SAC/HSN: ${s.serviceCode}');
  b.writeln();
  for (final l in o.lines) {
    b.writeln(
      '${l.description} × ${l.qty} @ ${m(l.unitPriceMinor)} = ${m(l.amountMinor)}',
    );
  }
  b.writeln();
  if (t.rateBp > 0) {
    b.writeln('Taxable value: ${m(t.taxable)}');
    switch (o.taxMode) {
      case TaxMode.gstIntra:
        final halfRate = t.rateBp.isEven
            ? formatRate(t.rateBp ~/ 2)
            : '${formatRate(t.rateBp)}/2';
        b
          ..writeln('CGST @ $halfRate%: ${m(t.cgst)}')
          ..writeln('SGST @ $halfRate%: ${m(t.sgst)}');
      case TaxMode.gstInter:
        b.writeln('IGST @ ${formatRate(t.rateBp)}%: ${m(t.igst)}');
      case TaxMode.vat:
        b.writeln('VAT @ ${formatRate(t.rateBp)}%: ${m(t.vat)}');
      case TaxMode.none:
        break;
    }
  }
  b.writeln('Total: ${m(t.total)}');
  if (t.paid > 0) b.writeln('Paid: ${m(t.paid)}');
  b.writeln('Balance due: ${m(t.balance)}');
  return b.toString().trimRight();
}
