/// Order totals and tax, in integer minor units.
///
/// The app does not decide whether a shop must charge GST or VAT, or at what
/// rate: the shop sets the mode per order and the rate in settings. What it
/// does is the arithmetic, done exactly, and the split the law prescribes:
///
///  * India, supply within the state: CGST and SGST, each at half the rate.
///  * India, supply to another state: IGST at the full rate.
///  * Philippines: VAT on the gross selling price of the service.
library;

import 'book.dart';
import 'length.dart' show divRound;

class Totals {
  const Totals({
    required this.gross,
    required this.taxable,
    required this.rateBp,
    this.cgst = 0,
    this.sgst = 0,
    this.igst = 0,
    this.vat = 0,
    required this.paid,
  });

  /// Sum of the order lines as typed.
  final int gross;

  /// Value before tax.
  final int taxable;
  final int rateBp;
  final int cgst;
  final int sgst;
  final int igst;
  final int vat;
  final int paid;

  int get tax => cgst + sgst + igst + vat;
  int get total => taxable + tax;
  int get balance => total - paid;
}

int rateFor(TaxMode mode, ShopSettings s) => switch (mode) {
  TaxMode.none => 0,
  TaxMode.gstIntra || TaxMode.gstInter => s.gstRateBp,
  TaxMode.vat => s.vatRateBp,
};

/// Totals for [order] under the shop's settings.
///
/// Prices exclusive of tax: tax is added on top, each component rounded to
/// the nearest paisa/centavo. Prices inclusive of tax: the total stays what
/// was typed and the tax is taken out of it; for CGST + SGST the two halves
/// are kept equal and the taxable value absorbs any rounding paisa.
Totals computeTotals(Order order, ShopSettings settings) {
  final gross = order.lines.fold(0, (a, l) => a + l.amountMinor);
  final rate = rateFor(order.taxMode, settings);
  final paid = order.paidMinor;
  if (rate <= 0) {
    return Totals(gross: gross, taxable: gross, rateBp: 0, paid: paid);
  }
  final inclusive = settings.pricesIncludeTax;
  final base = inclusive ? divRound(gross * 10000, 10000 + rate) : gross;

  switch (order.taxMode) {
    case TaxMode.gstIntra:
      final half = divRound(base * rate, 20000);
      return Totals(
        gross: gross,
        taxable: inclusive ? gross - 2 * half : gross,
        rateBp: rate,
        cgst: half,
        sgst: half,
        paid: paid,
      );
    case TaxMode.gstInter:
    case TaxMode.vat:
      final tax = divRound(base * rate, 10000);
      final isVat = order.taxMode == TaxMode.vat;
      return Totals(
        gross: gross,
        taxable: inclusive ? gross - tax : gross,
        rateBp: rate,
        igst: isVat ? 0 : tax,
        vat: isVat ? tax : 0,
        paid: paid,
      );
    case TaxMode.none:
      return Totals(gross: gross, taxable: gross, rateBp: 0, paid: paid);
  }
}

/// Things a bill under the chosen mode needs that the shop has not filled in.
/// Shown before the bill text is copied, never silently skipped.
List<String> billGaps(Order order, ShopSettings s) {
  final gaps = <String>[];
  if (order.lines.isEmpty) gaps.add('The order has no priced lines.');
  if (order.taxMode == TaxMode.none) return gaps;
  if (s.shopName.trim().isEmpty) gaps.add('Shop name is not set.');
  if (s.shopAddress.trim().isEmpty) gaps.add('Shop address is not set.');
  final isGst = order.taxMode != TaxMode.vat;
  if (s.taxId.trim().isEmpty) {
    gaps.add(isGst ? 'GSTIN is not set.' : 'TIN is not set.');
  }
  if (rateFor(order.taxMode, s) <= 0) {
    gaps.add(
      isGst
          ? 'GST rate is not set (Settings — check current rules).'
          : 'VAT rate is not set.',
    );
  }
  if (isGst && s.serviceCode.trim().isEmpty) {
    gaps.add('SAC / HSN code is not set (Settings — check current rules).');
  }
  if (isGst && s.placeOfSupply.trim().isEmpty) {
    gaps.add('Place of supply is not set.');
  }
  return gaps;
}
