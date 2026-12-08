/// A customer's rights over their own data, as the shop's tool supports them:
/// see everything held about them, and have it erased.
///
/// India's Digital Personal Data Protection Act, 2023 and the Philippines'
/// Data Privacy Act of 2012 (Republic Act No. 10173) both give a person the
/// right to access and to erasure of their personal data. Measurements, body
/// notes and fit preferences are personal data about a body; they go.
///
/// The money trail of a billed order is a business record the shop may have
/// to keep under tax law, so erasure keeps an order's lines and payments
/// under an anonymous placeholder. How long to keep them is the shop's call —
/// check current rules.
library;

import 'book.dart';

/// Everything held about one customer, as a JSON-ready map.
Map<String, Object?> customerExport(Book book, String customerId) {
  final c = book.customer(customerId);
  if (c == null) return {};
  return {
    'customer': c.toJson(),
    'relatives': [
      for (final r in book.relativesOf(customerId))
        {'name': r.name, 'relation': r.relation},
    ],
    'measurements': [for (final s in book.setsFor(customerId)) s.toJson()],
    'orders': [for (final o in book.ordersFor(customerId)) o.toJson()],
  };
}

/// Erases [customerId]'s personal data. Returns true if the customer record
/// was removed entirely (no orders to keep), false if an anonymous
/// placeholder was kept for the order money trail.
bool eraseCustomer(Book book, String customerId) {
  final c = book.customer(customerId);
  if (c == null) return true;
  book.unlinkHousehold(customerId);
  book.sets.removeWhere((s) => s.customerId == customerId);

  final orders = book.ordersFor(customerId);
  for (final o in orders) {
    if (o.forCustomerId == customerId) {
      o.cutValues.clear();
      o.adjustments.clear();
      o.styleNotes = '';
    }
  }
  if (orders.isEmpty) {
    book.customers.remove(c);
    return true;
  }
  c
    ..name = 'Erased customer'
    ..phone = ''
    ..relation = ''
    ..consentOn = null
    ..consentNote = ''
    ..bodyNotes = ''
    ..fit = FitPreference.regular
    ..styleNotes = ''
    ..erased = true;
  c.standing.clear();
  return false;
}
