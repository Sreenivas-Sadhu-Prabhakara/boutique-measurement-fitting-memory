/// The memory itself: what this customer measured last, how old it is, what
/// the last fitting taught, and what to cut to next time.
library;

import 'book.dart';
import 'dates.dart';
import 'garments.dart';
import 'length.dart';

class RecalledPoint {
  RecalledPoint({
    required this.point,
    this.body,
    this.takenOn,
    this.source,
    this.adjustment = Length.zero,
    this.stale = false,
  });

  final MeasurePoint point;

  /// The most recent body measurement for this point, from any set.
  final Length? body;
  final DateTime? takenOn;
  final MeasureSource? source;

  /// Standing correction for this garment learned at earlier fittings.
  final Length adjustment;

  /// Older than the shop's re-measure interval.
  final bool stale;

  /// What to cut to: body plus the learned correction.
  Length? get cut => body == null ? null : body! + adjustment;
}

class Recall {
  Recall(this.garment, this.points);

  final GarmentType garment;
  final List<RecalledPoint> points;

  List<MeasurePoint> get missing => [
    for (final p in points)
      if (p.body == null) p.point,
  ];

  List<MeasurePoint> get stale => [
    for (final p in points)
      if (p.stale) p.point,
  ];

  /// Every point this garment needs is known.
  bool get isComplete => missing.isEmpty;

  /// Some points came from a relative or an old garment, not the tape.
  bool get hasRemote =>
      points.any((p) => p.source != null && p.source != MeasureSource.inShop);

  /// The cutting values an order should freeze.
  Map<String, Length> get cutValues => {
    for (final p in points)
      if (p.cut != null) p.point.key: p.cut!,
  };
}

/// Whether a measurement taken on [takenOn] is due for re-measuring.
bool isStale(DateTime takenOn, DateTime today, int staleMonths) =>
    staleMonths > 0 &&
    !addMonths(dateOnly(takenOn), staleMonths).isAfter(dateOnly(today));

/// Recalls every point [garment] needs for [customerId], each from the most
/// recent set that contains it.
Recall recall(
  Book book,
  String customerId,
  GarmentType garment,
  DateTime today,
) {
  final sets = book.setsFor(customerId);
  final customer = book.customer(customerId);
  final points = <RecalledPoint>[];
  for (final point in garment.points) {
    MeasurementSet? from;
    for (final s in sets) {
      if (s.values.containsKey(point.key)) {
        from = s;
        break;
      }
    }
    final adj =
        customer?.standing[Customer.standingKey(garment.key, point.key)] ??
        Length.zero;
    points.add(
      RecalledPoint(
        point: point,
        body: from?.values[point.key],
        takenOn: from?.takenOn,
        source: from?.source,
        adjustment: adj,
        stale:
            from != null &&
            isStale(from.takenOn, today, book.settings.staleMonths),
      ),
    );
  }
  return Recall(garment, points);
}

enum WarningKind { outOfRange, bigChange }

class EntryWarning {
  EntryWarning(this.point, this.kind, this.value, [this.previous]);

  final MeasurePoint point;
  final WarningKind kind;
  final Length value;
  final Length? previous;

  String message(LengthUnit unit) => switch (kind) {
    WarningKind.outOfRange =>
      '${point.label}: ${value.format(unit, withUnit: true)} is outside the '
          'usual ${point.minCm}–${point.maxCm} cm. Wrong unit or a slip?',
    WarningKind.bigChange =>
      '${point.label}: ${value.format(unit, withUnit: true)} vs '
          '${previous!.format(unit, withUnit: true)} last time. Digits swapped?',
  };
}

/// Queries a new set of numbers before it is saved: values outside the
/// plausible range, and values that moved more than [changeLimitPercent]
/// from the customer's last measurement of the same point.
List<EntryWarning> checkEntry(
  Map<String, Length> values,
  Map<String, Length> previous, {
  required int changeLimitPercent,
}) {
  final out = <EntryWarning>[];
  for (final e in values.entries) {
    final point = pointByKey(e.key);
    if (point == null) continue;
    if (!point.isPlausible(e.value)) {
      out.add(EntryWarning(point, WarningKind.outOfRange, e.value));
      continue;
    }
    final prev = previous[e.key];
    if (prev == null || prev.ticks <= 0 || changeLimitPercent <= 0) continue;
    final change = (e.value - prev).abs().ticks;
    if (change * 100 > prev.ticks * changeLimitPercent) {
      out.add(EntryWarning(point, WarningKind.bigChange, e.value, prev));
    }
  }
  return out;
}

/// The latest known value of every point for a customer, from any set.
Map<String, Length> latestValues(Book book, String customerId) {
  final out = <String, Length>{};
  for (final s in book.setsFor(customerId)) {
    for (final e in s.values.entries) {
      out.putIfAbsent(e.key, () => e.value);
    }
  }
  return out;
}

class PointChange {
  PointChange(this.point, this.before, this.after);
  final MeasurePoint point;
  final Length before;
  final Length after;
  Length get delta => after - before;
}

/// What changed between two sets, for the points both contain.
List<PointChange> diffSets(MeasurementSet older, MeasurementSet newer) => [
  for (final p in measurePoints)
    if (older.values[p.key] != null &&
        newer.values[p.key] != null &&
        older.values[p.key] != newer.values[p.key])
      PointChange(p, older.values[p.key]!, newer.values[p.key]!),
];

/// Closes an order's fitting: every carry-forward adjustment is added to the
/// customer's standing correction for that garment and point, so the next
/// order of the same garment is cut with it. Closing twice does nothing.
/// Returns the corrections that changed.
Map<String, Length> closeFitting(Book book, Order order) {
  if (order.fittingClosed) return {};
  final customer = book.customer(order.forCustomerId);
  if (customer == null) return {};
  final changed = <String, Length>{};
  for (final a in order.adjustments) {
    if (!a.carryForward || a.delta.isZero) continue;
    final key = Customer.standingKey(order.garmentKey, a.pointKey);
    final next = (customer.standing[key] ?? Length.zero) + a.delta;
    if (next.isZero) {
      customer.standing.remove(key);
    } else {
      customer.standing[key] = next;
    }
    changed[key] = next;
  }
  order.fittingClosed = true;
  return changed;
}

/// Open orders with a trial or due date within [withinDays] of [today] —
/// overdue ones included — soonest first.
List<(Order, DateTime, String)> upcoming(
  Book book,
  DateTime today, {
  int withinDays = 7,
}) {
  final out = <(Order, DateTime, String)>[];
  for (final o in book.orders) {
    if (!o.status.isOpen) continue;
    final trial = o.trialOn;
    if (trial != null &&
        o.status.index <= OrderStatus.trial.index &&
        daysBetween(today, trial) <= withinDays) {
      out.add((o, trial, 'Trial'));
    } else if (o.dueOn != null && daysBetween(today, o.dueOn!) <= withinDays) {
      out.add((o, o.dueOn!, 'Due'));
    }
  }
  out.sort((a, b) => a.$2.compareTo(b.$2));
  return out;
}
