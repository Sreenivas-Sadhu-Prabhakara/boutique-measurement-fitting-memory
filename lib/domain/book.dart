/// The shop's whole memory: customers, every measurement ever taken, every
/// order, and the shop's own settings. Stored as one JSON document.
library;

import 'dates.dart';
import 'length.dart';
import 'money.dart';

enum FitPreference {
  snug('Snug / close fit'),
  regular('Regular fit'),
  relaxed('Relaxed / loose fit');

  const FitPreference(this.label);
  final String label;

  static FitPreference fromName(Object? n) => FitPreference.values.firstWhere(
    (f) => f.name == n,
    orElse: () => FitPreference.regular,
  );
}

/// Where a set of numbers came from. A set a relative sent over the phone is
/// worth less than one taken in the shop, and the recall screen says so.
enum MeasureSource {
  inShop('Taken in shop'),
  sentRemotely('Sent by customer / relative'),
  fromGarment('Copied from a garment that fits');

  const MeasureSource(this.label);
  final String label;

  static MeasureSource fromName(Object? n) => MeasureSource.values.firstWhere(
    (s) => s.name == n,
    orElse: () => MeasureSource.inShop,
  );
}

enum OrderStatus {
  received('Received'),
  cutting('Cutting / stitching'),
  trial('Trial / fitting'),
  ready('Ready'),
  delivered('Delivered'),
  cancelled('Cancelled');

  const OrderStatus(this.label);
  final String label;

  bool get isOpen => this != delivered && this != cancelled;

  static OrderStatus fromName(Object? n) => OrderStatus.values.firstWhere(
    (s) => s.name == n,
    orElse: () => OrderStatus.received,
  );
}

/// How tax appears on the bill for an order.
enum TaxMode {
  none('No tax shown'),
  gstIntra('GST — same state (CGST + SGST)'),
  gstInter('GST — other state (IGST)'),
  vat('VAT (Philippines)');

  const TaxMode(this.label);
  final String label;

  static TaxMode fromName(Object? n) =>
      TaxMode.values.firstWhere((t) => t.name == n, orElse: () => TaxMode.none);
}

Map<String, Length> _lengthsFromJson(Object? j) {
  final out = <String, Length>{};
  if (j is Map) {
    j.forEach((k, v) {
      if (k is String && v is int) out[k] = Length(v);
    });
  }
  return out;
}

Map<String, int> _lengthsToJson(Map<String, Length> m) => {
  for (final e in m.entries) e.key: e.value.ticks,
};

String _s(Object? v) => v is String ? v : '';
int _i(Object? v, [int fallback = 0]) => v is int ? v : fallback;
List<Map<String, Object?>> _list(Object? v) => [
  if (v is List)
    for (final e in v)
      if (e is Map) e.cast<String, Object?>(),
];

class Customer {
  Customer({
    required this.id,
    required this.name,
    this.phone = '',
    String? householdId,
    this.relation = '',
    this.consentOn,
    this.consentNote = '',
    this.bodyNotes = '',
    this.fit = FitPreference.regular,
    this.styleNotes = '',
    Map<String, Length>? standing,
    this.erased = false,
  }) : householdId = householdId ?? id,
       standing = standing ?? {};

  final String id;
  String name;
  String phone;

  /// Customers sharing a household id are relatives; a mother can order for
  /// a daughter who lives elsewhere. Starts as the customer's own id.
  String householdId;

  /// How this person is related to the household, e.g. "daughter (Dubai)".
  String relation;

  /// When the customer agreed to the shop keeping their measurements, and
  /// for what. Required by the shop's own privacy practice; see README.
  DateTime? consentOn;
  String consentNote;

  /// Body notes a tailor would otherwise keep in their head: "right shoulder
  /// lower by 1/2 inch", "prefers no darts", "wears heels with gowns".
  String bodyNotes;
  FitPreference fit;
  String styleNotes;

  /// Standing corrections learned at fittings, keyed `garment.point`. Added to
  /// the body measurement to give the cutting measurement next time.
  final Map<String, Length> standing;

  /// Personal data removed on request; only the order money trail remains.
  bool erased;

  static String standingKey(String garmentKey, String pointKey) =>
      '$garmentKey.$pointKey';

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'householdId': householdId,
    'relation': relation,
    'consentOn': consentOn == null ? null : isoDate(consentOn!),
    'consentNote': consentNote,
    'bodyNotes': bodyNotes,
    'fit': fit.name,
    'styleNotes': styleNotes,
    'standing': _lengthsToJson(standing),
    'erased': erased,
  };

  static Customer fromJson(Map<String, Object?> j) => Customer(
    id: _s(j['id']),
    name: _s(j['name']),
    phone: _s(j['phone']),
    householdId: j['householdId'] is String ? j['householdId'] as String : null,
    relation: _s(j['relation']),
    consentOn: parseIsoDate(j['consentOn']),
    consentNote: _s(j['consentNote']),
    bodyNotes: _s(j['bodyNotes']),
    fit: FitPreference.fromName(j['fit']),
    styleNotes: _s(j['styleNotes']),
    standing: _lengthsFromJson(j['standing']),
    erased: j['erased'] == true,
  );
}

class MeasurementSet {
  MeasurementSet({
    required this.id,
    required this.customerId,
    required this.takenOn,
    required this.values,
    this.unit = LengthUnit.inch,
    this.source = MeasureSource.inShop,
    this.takenBy = '',
    this.note = '',
  });

  final String id;
  final String customerId;
  final DateTime takenOn;
  final Map<String, Length> values;

  /// The unit the tailor wrote in, so the set reads back the same way.
  final LengthUnit unit;
  final MeasureSource source;
  final String takenBy;
  final String note;

  Map<String, Object?> toJson() => {
    'id': id,
    'customerId': customerId,
    'takenOn': isoDate(takenOn),
    'values': _lengthsToJson(values),
    'unit': unit.name,
    'source': source.name,
    'takenBy': takenBy,
    'note': note,
  };

  static MeasurementSet? fromJson(Map<String, Object?> j) {
    final taken = parseIsoDate(j['takenOn']);
    if (taken == null) return null;
    return MeasurementSet(
      id: _s(j['id']),
      customerId: _s(j['customerId']),
      takenOn: taken,
      values: _lengthsFromJson(j['values']),
      unit: LengthUnit.fromName(j['unit']),
      source: MeasureSource.fromName(j['source']),
      takenBy: _s(j['takenBy']),
      note: _s(j['note']),
    );
  }
}

class OrderLine {
  OrderLine(this.description, this.qty, this.unitPriceMinor);

  final String description;
  final int qty;
  final int unitPriceMinor;

  int get amountMinor => qty * unitPriceMinor;

  Map<String, Object?> toJson() => {
    'description': description,
    'qty': qty,
    'unitPrice': unitPriceMinor,
  };

  static OrderLine fromJson(Map<String, Object?> j) =>
      OrderLine(_s(j['description']), _i(j['qty'], 1), _i(j['unitPrice']));
}

class Payment {
  Payment(this.on, this.amountMinor, [this.note = '']);

  final DateTime on;
  final int amountMinor;
  final String note;

  Map<String, Object?> toJson() => {
    'on': isoDate(on),
    'amount': amountMinor,
    'note': note,
  };

  static Payment? fromJson(Map<String, Object?> j) {
    final on = parseIsoDate(j['on']);
    return on == null ? null : Payment(on, _i(j['amount']), _s(j['note']));
  }
}

/// What the trial showed: "let out waist 1/2 inch". If [carryForward] is set
/// when the fitting is closed, the change becomes a standing correction for
/// this customer and garment, and the next order is cut with it.
class FitAdjustment {
  FitAdjustment(this.pointKey, this.delta, {this.carryForward = true});

  final String pointKey;
  final Length delta;
  final bool carryForward;

  Map<String, Object?> toJson() => {
    'point': pointKey,
    'delta': delta.ticks,
    'carry': carryForward,
  };

  static FitAdjustment fromJson(Map<String, Object?> j) => FitAdjustment(
    _s(j['point']),
    Length(_i(j['delta'])),
    carryForward: j['carry'] != false,
  );
}

class Order {
  Order({
    required this.id,
    required this.number,
    required this.forCustomerId,
    required this.placedById,
    required this.garmentKey,
    required this.receivedOn,
    required this.cutValues,
    this.unit = LengthUnit.inch,
    this.styleNotes = '',
    this.trialOn,
    this.dueOn,
    this.status = OrderStatus.received,
    List<OrderLine>? lines,
    this.taxMode = TaxMode.none,
    List<Payment>? payments,
    List<FitAdjustment>? adjustments,
    this.fittingClosed = false,
  }) : lines = lines ?? [],
       payments = payments ?? [],
       adjustments = adjustments ?? [];

  final String id;
  final int number;

  /// Who the garment is for.
  final String forCustomerId;

  /// Who placed and pays for the order; may be a relative.
  String placedById;
  final String garmentKey;
  final DateTime receivedOn;

  /// The cutting measurements this order was made to, frozen at order time.
  /// A later re-measure never changes what an old order was cut from.
  final Map<String, Length> cutValues;
  final LengthUnit unit;
  String styleNotes;
  DateTime? trialOn;
  DateTime? dueOn;
  OrderStatus status;
  final List<OrderLine> lines;
  TaxMode taxMode;
  final List<Payment> payments;
  final List<FitAdjustment> adjustments;

  /// Set once the fitting adjustments have been folded into the customer.
  bool fittingClosed;

  int get paidMinor => payments.fold(0, (a, p) => a + p.amountMinor);

  Map<String, Object?> toJson() => {
    'id': id,
    'number': number,
    'forCustomerId': forCustomerId,
    'placedById': placedById,
    'garment': garmentKey,
    'receivedOn': isoDate(receivedOn),
    'cutValues': _lengthsToJson(cutValues),
    'unit': unit.name,
    'styleNotes': styleNotes,
    'trialOn': trialOn == null ? null : isoDate(trialOn!),
    'dueOn': dueOn == null ? null : isoDate(dueOn!),
    'status': status.name,
    'lines': [for (final l in lines) l.toJson()],
    'taxMode': taxMode.name,
    'payments': [for (final p in payments) p.toJson()],
    'adjustments': [for (final a in adjustments) a.toJson()],
    'fittingClosed': fittingClosed,
  };

  static Order? fromJson(Map<String, Object?> j) {
    final received = parseIsoDate(j['receivedOn']);
    if (received == null) return null;
    return Order(
      id: _s(j['id']),
      number: _i(j['number']),
      forCustomerId: _s(j['forCustomerId']),
      placedById: _s(j['placedById']),
      garmentKey: _s(j['garment']),
      receivedOn: received,
      cutValues: _lengthsFromJson(j['cutValues']),
      unit: LengthUnit.fromName(j['unit']),
      styleNotes: _s(j['styleNotes']),
      trialOn: parseIsoDate(j['trialOn']),
      dueOn: parseIsoDate(j['dueOn']),
      status: OrderStatus.fromName(j['status']),
      lines: [for (final l in _list(j['lines'])) OrderLine.fromJson(l)],
      taxMode: TaxMode.fromName(j['taxMode']),
      payments: [for (final p in _list(j['payments'])) ?Payment.fromJson(p)],
      adjustments: [
        for (final a in _list(j['adjustments'])) FitAdjustment.fromJson(a),
      ],
      fittingClosed: j['fittingClosed'] == true,
    );
  }
}

/// The shop's own details and the parameters the rules need. Every tax rate
/// is the shop's to set: rates change and depend on registration.
class ShopSettings {
  String shopName = '';
  String shopAddress = '';

  /// GSTIN (India) or TIN (Philippines), printed on the bill worksheet.
  String taxId = '';

  /// Two-digit GST state code or place of supply text, for the bill.
  String placeOfSupply = '';

  /// SAC / HSN code the shop uses for its tailoring service. Check current rules.
  String serviceCode = '';
  Currency currency = Currency.inr;
  LengthUnit unit = LengthUnit.inch;

  /// Measurements older than this many months are flagged for re-measuring.
  int staleMonths = 12;

  /// A new number differing from the last one by more than this percentage
  /// is queried before saving — the usual sign of 34 typed as 43.
  int changeLimitPercent = 8;
  TaxMode defaultTaxMode = TaxMode.none;

  /// GST rate in basis points. No default: set by the shop. Check current rules.
  int gstRateBp = 0;

  /// VAT rate in basis points; 12% is the Philippine VAT rate in the NIRC.
  /// Check current rules.
  int vatRateBp = 1200;

  /// Whether the prices typed into an order already include tax.
  bool pricesIncludeTax = false;

  Map<String, Object?> toJson() => {
    'shopName': shopName,
    'shopAddress': shopAddress,
    'taxId': taxId,
    'placeOfSupply': placeOfSupply,
    'serviceCode': serviceCode,
    'currency': currency.code,
    'unit': unit.name,
    'staleMonths': staleMonths,
    'changeLimitPercent': changeLimitPercent,
    'defaultTaxMode': defaultTaxMode.name,
    'gstRateBp': gstRateBp,
    'vatRateBp': vatRateBp,
    'pricesIncludeTax': pricesIncludeTax,
  };

  static ShopSettings fromJson(Map<String, Object?> j) => ShopSettings()
    ..shopName = _s(j['shopName'])
    ..shopAddress = _s(j['shopAddress'])
    ..taxId = _s(j['taxId'])
    ..placeOfSupply = _s(j['placeOfSupply'])
    ..serviceCode = _s(j['serviceCode'])
    ..currency = Currency.fromCode(j['currency'])
    ..unit = LengthUnit.fromName(j['unit'])
    ..staleMonths = _i(j['staleMonths'], 12)
    ..changeLimitPercent = _i(j['changeLimitPercent'], 8)
    ..defaultTaxMode = TaxMode.fromName(j['defaultTaxMode'])
    ..gstRateBp = _i(j['gstRateBp'])
    ..vatRateBp = _i(j['vatRateBp'], 1200)
    ..pricesIncludeTax = j['pricesIncludeTax'] == true;
}

class Book {
  Book({
    ShopSettings? settings,
    List<Customer>? customers,
    List<MeasurementSet>? sets,
    List<Order>? orders,
  }) : settings = settings ?? ShopSettings(),
       customers = customers ?? [],
       sets = sets ?? [],
       orders = orders ?? [];

  static const int formatVersion = 1;

  final ShopSettings settings;
  final List<Customer> customers;
  final List<MeasurementSet> sets;
  final List<Order> orders;

  Customer? customer(String id) {
    for (final c in customers) {
      if (c.id == id) return c;
    }
    return null;
  }

  String nameOf(String customerId) => customer(customerId)?.name ?? 'Unknown';

  /// Every set for one customer, newest first. Sets taken the same day keep
  /// the order they were saved in, latest first.
  List<MeasurementSet> setsFor(String customerId) {
    final indexed = [
      for (var i = 0; i < sets.length; i++)
        if (sets[i].customerId == customerId) (i, sets[i]),
    ];
    indexed.sort((a, b) {
      final byDate = b.$2.takenOn.compareTo(a.$2.takenOn);
      return byDate != 0 ? byDate : b.$1.compareTo(a.$1);
    });
    return [for (final e in indexed) e.$2];
  }

  /// Orders for or placed by a customer, newest first.
  List<Order> ordersFor(String customerId) =>
      orders
          .where(
            (o) => o.forCustomerId == customerId || o.placedById == customerId,
          )
          .toList()
        ..sort((a, b) => b.number.compareTo(a.number));

  /// Other members of the customer's household.
  List<Customer> relativesOf(String customerId) {
    final c = customer(customerId);
    if (c == null) return [];
    return customers
        .where((o) => o.id != c.id && o.householdId == c.householdId)
        .toList();
  }

  /// Puts [a] and [b] in one household. If either already has relatives,
  /// the other joins that household, so families merge rather than split.
  void linkHousehold(String a, String b) {
    final ca = customer(a);
    final cb = customer(b);
    if (ca == null || cb == null || ca.id == cb.id) return;
    final target = relativesOf(cb.id).isNotEmpty
        ? cb.householdId
        : ca.householdId;
    final moving = {ca.householdId, cb.householdId}..remove(target);
    for (final c in customers) {
      if (moving.contains(c.householdId)) c.householdId = target;
    }
  }

  void unlinkHousehold(String id) {
    final c = customer(id);
    if (c == null) return;
    final rest = relativesOf(id);
    if (c.householdId == c.id && rest.isNotEmpty) {
      // Others hang off this person's id; give them a new anchor.
      final anchor = rest.first.id;
      for (final r in rest) {
        r.householdId = anchor;
      }
    }
    c.householdId = c.id;
  }

  int get nextOrderNumber =>
      orders.fold(0, (m, o) => o.number > m ? o.number : m) + 1;

  /// Customers whose name, phone or relation contains [query], ignoring case
  /// and spacing; erased customers are never listed.
  List<Customer> search(String query) {
    final q = query.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final digits = query.replaceAll(RegExp(r'\D'), '');
    final list = customers.where((c) {
      if (c.erased) return false;
      if (q.isEmpty) return true;
      final name = c.name.toLowerCase().replaceAll(RegExp(r'\s+'), '');
      final rel = c.relation.toLowerCase().replaceAll(RegExp(r'\s+'), '');
      if (name.contains(q) || rel.contains(q)) return true;
      return digits.length >= 3 &&
          c.phone.replaceAll(RegExp(r'\D'), '').contains(digits);
    }).toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  Map<String, Object?> toJson() => {
    'version': formatVersion,
    'settings': settings.toJson(),
    'customers': [for (final c in customers) c.toJson()],
    'sets': [for (final s in sets) s.toJson()],
    'orders': [for (final o in orders) o.toJson()],
  };

  /// Reads a stored book. Anything malformed is skipped rather than thrown,
  /// so one bad record cannot lock a shop out of every other customer.
  static Book fromJson(Object? json) {
    if (json is! Map) return Book();
    final j = json.cast<String, Object?>();
    final settings = j['settings'] is Map
        ? ShopSettings.fromJson((j['settings'] as Map).cast<String, Object?>())
        : ShopSettings();
    return Book(
      settings: settings,
      customers: [
        for (final c in _list(j['customers']))
          if (_s(c['id']).isNotEmpty) Customer.fromJson(c),
      ],
      sets: [for (final s in _list(j['sets'])) ?MeasurementSet.fromJson(s)],
      orders: [for (final o in _list(j['orders'])) ?Order.fromJson(o)],
    );
  }
}
