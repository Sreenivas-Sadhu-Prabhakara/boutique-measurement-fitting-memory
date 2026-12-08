import 'dart:convert';

import 'package:flutter/material.dart';

import '../domain/billing.dart';
import '../domain/book.dart';
import '../domain/dates.dart';
import '../domain/documents.dart';
import '../domain/garments.dart';
import '../domain/length.dart';
import '../domain/money.dart';
import '../domain/privacy.dart';
import '../domain/recall.dart';
import 'common.dart';
import 'customer_form.dart';
import 'home_screen.dart';
import 'measure_screen.dart';

class CustomerScreen extends StatefulWidget {
  const CustomerScreen({required this.customerId, super.key});
  final String customerId;

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  GarmentType? _garment;
  LengthUnit? _unit;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final today = BookScope.todayOf(context);
    final c = book.customer(widget.customerId);
    if (c == null || c.erased) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This customer is no longer here.')),
      );
    }
    final orders = book.ordersFor(c.id);
    // Default to the garment of their latest order: what they usually get.
    final garment =
        _garment ??
        (orders.isEmpty
            ? garmentTypes[0]
            : garmentByKey(orders.first.garmentKey));
    final unit = _unit ?? book.settings.unit;
    final r = recall(book, c.id, garment, today);
    final sets = book.setsFor(c.id);
    final relatives = book.relativesOf(c.id);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showCustomerForm(context, customerId: c.id),
          ),
          PopupMenuButton<String>(
            onSelected: (v) => _menu(context, v, c),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'export',
                child: Text('Copy all their data'),
              ),
              PopupMenuItem(value: 'erase', child: Text('Erase this customer')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (c.consentOn == null)
            MaterialBanner(
              backgroundColor: scheme.errorContainer,
              content: const Text(
                'No consent recorded for keeping this customer\'s measurements.',
              ),
              actions: [
                TextButton(
                  onPressed: () => showCustomerForm(context, customerId: c.id),
                  child: const Text('Record'),
                ),
              ],
            ),
          ListTile(
            title: Text(c.fit.label),
            subtitle: Text(
              [
                if (c.phone.isNotEmpty) c.phone,
                if (c.relation.isNotEmpty) c.relation,
                if (c.bodyNotes.isNotEmpty) 'Body: ${c.bodyNotes}',
                if (c.styleNotes.isNotEmpty) 'Style: ${c.styleNotes}',
              ].join('\n'),
            ),
          ),
          SectionTitle(
            'Measurements to cut',
            trailing: SegmentedButton<LengthUnit>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: LengthUnit.inch, label: Text('in')),
                ButtonSegment(value: LengthUnit.cm, label: Text('cm')),
              ],
              selected: {unit},
              onSelectionChanged: (s) => setState(() => _unit = s.first),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              key: ValueKey(garment.key),
              initialValue: garment.key,
              decoration: const InputDecoration(labelText: 'Garment'),
              items: [
                for (final g in garmentTypes)
                  DropdownMenuItem(value: g.key, child: Text(g.label)),
              ],
              onChanged: (k) => setState(() => _garment = garmentByKey(k)),
            ),
          ),
          if (!r.isComplete || r.stale.isNotEmpty || r.hasRemote)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                [
                  if (!r.isComplete) '${r.missing.length} not measured yet.',
                  if (r.stale.isNotEmpty)
                    '${r.stale.length} older than '
                        '${book.settings.staleMonths} months — re-measure.',
                  if (r.hasRemote) 'Some numbers were sent, not taken in shop.',
                ].join(' '),
                style: TextStyle(color: scheme.error),
              ),
            ),
          for (final p in r.points) _pointTile(p, unit, today, scheme),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.straighten),
                  label: const Text('Measure'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => MeasureScreen(
                        customerId: c.id,
                        garment: garment,
                        unit: unit,
                      ),
                    ),
                  ),
                ),
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.add_shopping_cart),
                  label: const Text('New order'),
                  onPressed: () => _newOrder(context, c, r, unit, today),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy slip'),
                  onPressed: () => copyText(
                    context,
                    measurementSlip(book, r, c.id, unit, today),
                    'Measurement slip',
                  ),
                ),
              ],
            ),
          ),
          SectionTitle(
            'Household',
            trailing: PopupMenuButton<String>(
              icon: const Icon(Icons.group_add_outlined),
              tooltip: 'Add relative',
              onSelected: (v) => _household(context, v, c),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'new', child: Text('New relative')),
                const PopupMenuItem(
                  value: 'link',
                  child: Text('Link existing customer'),
                ),
                if (relatives.isNotEmpty)
                  const PopupMenuItem(
                    value: 'unlink',
                    child: Text('Leave this household'),
                  ),
              ],
            ),
          ),
          if (relatives.isEmpty)
            const ListTile(
              dense: true,
              title: Text(
                'No relatives linked. Link family to order for them.',
              ),
            ),
          for (final rel in relatives)
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(rel.name),
              subtitle: rel.relation.isEmpty ? null : Text(rel.relation),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openCustomer(context, rel.id),
            ),
          SectionTitle('Orders (${orders.length})'),
          if (orders.isEmpty)
            const ListTile(dense: true, title: Text('No orders yet.')),
          for (final o in orders)
            ListTile(
              title: Text(
                '#${o.number} ${garmentByKey(o.garmentKey).label}'
                '${o.forCustomerId != c.id ? ' for ${book.nameOf(o.forCustomerId)}' : ''}',
              ),
              subtitle: Text(
                '${formatDate(o.receivedOn)} · ${o.status.label} · '
                '${formatMoney(computeTotals(o, book.settings).total, book.settings.currency)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openOrder(context, o.id),
            ),
          SectionTitle('Measurement history (${sets.length})'),
          for (var i = 0; i < sets.length; i++)
            _setTile(sets[i], i + 1 < sets.length ? sets[i + 1] : null, today),
        ],
      ),
    );
  }

  Widget _pointTile(
    RecalledPoint p,
    LengthUnit unit,
    DateTime today,
    ColorScheme scheme,
  ) {
    final cut = p.cut;
    final detail = <String>[
      if (cut != null && !p.adjustment.isZero)
        'body ${p.body!.format(unit)} ${p.adjustment.format(unit, signed: true)} from fittings',
      if (p.takenOn != null) formatAge(p.takenOn!, today),
      if (p.source != null && p.source != MeasureSource.inShop) p.source!.label,
    ];
    return ListTile(
      dense: true,
      title: Text(p.point.label),
      subtitle: detail.isEmpty ? null : Text(detail.join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (p.stale)
            Icon(
              Icons.history,
              size: 18,
              color: scheme.error,
              semanticLabel: 'old',
            ),
          const SizedBox(width: 6),
          Text(
            cut == null ? '—' : cut.format(unit),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
  }

  Widget _setTile(MeasurementSet s, MeasurementSet? previous, DateTime today) {
    final changes = previous == null ? <PointChange>[] : diffSets(previous, s);
    return ExpansionTile(
      title: Text('${formatDate(s.takenOn)} · ${s.values.length} points'),
      subtitle: Text(
        [
          s.source.label,
          if (s.takenBy.isNotEmpty) s.takenBy,
          if (changes.isNotEmpty) '${changes.length} changed',
        ].join(' · '),
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in measurePoints)
          if (s.values[p.key] != null)
            Text(
              '${p.label}: ${s.values[p.key]!.format(s.unit, withUnit: true)}',
            ),
        if (changes.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('Since the set before:'),
          for (final ch in changes)
            Text(
              '${ch.point.label}: ${ch.delta.format(s.unit, signed: true, withUnit: true)}',
            ),
        ],
        if (s.note.isNotEmpty) Text('Note: ${s.note}'),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () async {
              if (await confirm(
                    context,
                    'Delete this set?',
                    'The measurements from ${formatDate(s.takenOn)} are removed. '
                        'Orders already made keep their own copy.',
                    yes: 'Delete',
                  ) &&
                  mounted) {
                await BookScope.of(context).mutate((b) => b.sets.remove(s));
              }
            },
            child: const Text('Delete set'),
          ),
        ),
      ],
    );
  }

  Future<void> _newOrder(
    BuildContext context,
    Customer c,
    Recall r,
    LengthUnit unit,
    DateTime today,
  ) async {
    if (!r.isComplete &&
        !await confirm(
          context,
          'Some measurements are missing',
          '${r.missing.map((p) => p.label).join(', ')} not measured. '
              'Start the order anyway?',
          yes: 'Start order',
        )) {
      return;
    }
    if (!context.mounted) return;
    final store = BookScope.of(context);
    final id = store.newId('o');
    await store.mutate((b) {
      b.orders.add(
        Order(
          id: id,
          number: b.nextOrderNumber,
          forCustomerId: c.id,
          placedById: c.id,
          garmentKey: r.garment.key,
          receivedOn: today,
          cutValues: r.cutValues,
          unit: unit,
          styleNotes: c.styleNotes,
          taxMode: b.settings.defaultTaxMode,
        ),
      );
    });
    if (context.mounted) openOrder(context, id);
  }

  Future<void> _household(
    BuildContext context,
    String action,
    Customer c,
  ) async {
    final store = BookScope.of(context);
    switch (action) {
      case 'new':
        final id = await showCustomerForm(context, relativeOf: c.id);
        if (id != null && context.mounted) openCustomer(context, id);
      case 'unlink':
        await store.mutate((b) => b.unlinkHousehold(c.id));
      case 'link':
        final others = store.book
            .search('')
            .where((o) => o.id != c.id && o.householdId != c.householdId)
            .toList();
        final picked = await showDialog<String>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('Link which customer?'),
            children: [
              if (others.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No other customers.'),
                ),
              for (final o in others)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, o.id),
                  child: Text(o.name),
                ),
            ],
          ),
        );
        if (picked != null) {
          await store.mutate((b) => b.linkHousehold(c.id, picked));
        }
    }
  }

  Future<void> _menu(BuildContext context, String action, Customer c) async {
    final store = BookScope.of(context);
    if (action == 'export') {
      final json = const JsonEncoder.withIndent(
        '  ',
      ).convert(customerExport(store.book, c.id));
      await copyText(context, json, 'All data held on ${c.name}');
      return;
    }
    final ok = await confirm(
      context,
      'Erase ${c.name}?',
      'Measurements, notes, preferences and contact details are deleted from '
          'this phone. Billed orders keep only their amounts, under '
          '"Erased customer". This cannot be undone.',
      yes: 'Erase',
    );
    if (!ok || !context.mounted) return;
    await store.mutate((b) => eraseCustomer(b, c.id));
    if (context.mounted) Navigator.pop(context);
  }
}
