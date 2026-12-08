import 'package:flutter/material.dart';

import '../domain/billing.dart';
import '../domain/book.dart';
import '../domain/dates.dart';
import '../domain/documents.dart';
import '../domain/garments.dart';
import '../domain/length.dart';
import '../domain/money.dart';
import '../domain/recall.dart';
import 'common.dart';

class OrderScreen extends StatelessWidget {
  const OrderScreen({required this.orderId, super.key});
  final String orderId;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final s = book.settings;
    Order? o;
    for (final x in book.orders) {
      if (x.id == orderId) o = x;
    }
    if (o == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This order was deleted.')),
      );
    }
    final order = o;
    final g = garmentByKey(order.garmentKey);
    final t = computeTotals(order, s);
    String m(int v) => formatMoney(v, s.currency);
    Future<void> edit(void Function() f) => store.mutate((_) => f());
    final household = [
      ?book.customer(order.forCustomerId),
      ...book.relativesOf(order.forCustomerId),
    ];
    final today = BookScope.todayOf(context);

    Future<DateTime?> pickDate(DateTime? current) => showDatePicker(
      context: context,
      initialDate: current ?? today,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 3),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('#${order.number} ${g.label}'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (_) async {
              if (await confirm(
                    context,
                    'Delete order #${order.number}?',
                    'Use this only for an order made by mistake. A real order '
                        'that was called off should be marked Cancelled.',
                    yes: 'Delete',
                  ) &&
                  context.mounted) {
                Navigator.pop(context);
                await store.mutate((b) => b.orders.remove(order));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'delete', child: Text('Delete order')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          ListTile(
            title: Text('For ${book.nameOf(order.forCustomerId)}'),
            subtitle: Text('Received ${formatDate(order.receivedOn)}'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                DropdownButtonFormField<OrderStatus>(
                  isExpanded: true,
                  initialValue: order.status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: [
                    for (final st in OrderStatus.values)
                      DropdownMenuItem(value: st, child: Text(st.label)),
                  ],
                  onChanged: (v) =>
                      edit(() => order.status = v ?? order.status),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: household.any((c) => c.id == order.placedById)
                      ? order.placedById
                      : order.forCustomerId,
                  decoration: const InputDecoration(
                    labelText: 'Ordered and paid by',
                  ),
                  items: [
                    for (final c in household)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (v) =>
                      edit(() => order.placedById = v ?? order.placedById),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.checkroom),
            title: Text(
              order.trialOn == null
                  ? 'Set trial date'
                  : 'Trial ${formatDate(order.trialOn!)}',
            ),
            onTap: () async {
              final d = await pickDate(order.trialOn);
              if (d != null) await edit(() => order.trialOn = d);
            },
          ),
          ListTile(
            leading: const Icon(Icons.event_available),
            title: Text(
              order.dueOn == null
                  ? 'Set delivery date'
                  : 'Due ${formatDate(order.dueOn!)}',
            ),
            onTap: () async {
              final d = await pickDate(order.dueOn);
              if (d != null) await edit(() => order.dueOn = d);
            },
          ),
          ListTile(
            leading: const Icon(Icons.brush_outlined),
            title: Text(
              order.styleNotes.isEmpty ? 'Add style notes' : order.styleNotes,
            ),
            onTap: () async {
              final v = await promptText(
                context,
                'Style notes',
                initial: order.styleNotes,
                maxLines: 4,
              );
              if (v != null) await edit(() => order.styleNotes = v);
            },
          ),
          SectionTitle(
            'Cut to (frozen for this order)',
            trailing: IconButton(
              tooltip: 'Copy workshop slip',
              icon: const Icon(Icons.copy),
              onPressed: () =>
                  copyText(context, orderSlip(book, order), 'Workshop slip'),
            ),
          ),
          for (final p in g.points)
            ListTile(
              dense: true,
              title: Text(p.label),
              trailing: Text(
                order.cutValues[p.key]?.format(order.unit, withUnit: true) ??
                    '—',
              ),
            ),
          SectionTitle(
            'Fitting',
            trailing: order.fittingClosed
                ? null
                : IconButton(
                    tooltip: 'Add adjustment',
                    icon: const Icon(Icons.add),
                    onPressed: () async {
                      final a = await _adjustmentDialog(context, g, order.unit);
                      if (a != null) await edit(() => order.adjustments.add(a));
                    },
                  ),
          ),
          if (order.adjustments.isEmpty)
            const ListTile(
              dense: true,
              title: Text(
                'After the trial, note each change (e.g. waist +1/2) so the '
                'next order is cut right first time.',
              ),
            ),
          for (final a in order.adjustments)
            ListTile(
              dense: true,
              title: Text(
                '${pointByKey(a.pointKey)?.label ?? a.pointKey} '
                '${a.delta.format(order.unit, signed: true, withUnit: true)}',
              ),
              subtitle: Text(
                a.carryForward ? 'Remember for next time' : 'This garment only',
              ),
              trailing: order.fittingClosed
                  ? null
                  : IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.close),
                      onPressed: () => edit(() => order.adjustments.remove(a)),
                    ),
            ),
          if (order.adjustments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: order.fittingClosed
                  ? const Text('Fitting closed — corrections remembered.')
                  : FilledButton.tonal(
                      onPressed: () async {
                        await store.mutate((b) => closeFitting(b, order));
                        if (context.mounted) {
                          toast(
                            context,
                            'Corrections remembered for next time',
                          );
                        }
                      },
                      child: const Text('Close fitting and remember'),
                    ),
            ),
          SectionTitle(
            'Bill',
            trailing: IconButton(
              tooltip: 'Add line',
              icon: const Icon(Icons.add),
              onPressed: () async {
                final l = await _lineDialog(context, g.label);
                if (l != null) await edit(() => order.lines.add(l));
              },
            ),
          ),
          for (final l in order.lines)
            ListTile(
              dense: true,
              title: Text(l.description),
              subtitle: Text('${l.qty} × ${m(l.unitPriceMinor)}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(m(l.amountMinor)),
                  IconButton(
                    tooltip: 'Remove line',
                    icon: const Icon(Icons.close),
                    onPressed: () => edit(() => order.lines.remove(l)),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DropdownButtonFormField<TaxMode>(
              isExpanded: true,
              initialValue: order.taxMode,
              decoration: const InputDecoration(labelText: 'Tax on this bill'),
              items: [
                for (final tm in TaxMode.values)
                  DropdownMenuItem(value: tm, child: Text(tm.label)),
              ],
              onChanged: (v) => edit(() => order.taxMode = v ?? order.taxMode),
            ),
          ),
          if (t.rateBp > 0)
            ListTile(
              dense: true,
              title: const Text('Taxable value'),
              trailing: Text(m(t.taxable)),
            ),
          if (t.cgst > 0) ...[
            ListTile(
              dense: true,
              title: const Text('CGST'),
              trailing: Text(m(t.cgst)),
            ),
            ListTile(
              dense: true,
              title: const Text('SGST'),
              trailing: Text(m(t.sgst)),
            ),
          ],
          if (t.igst > 0)
            ListTile(
              dense: true,
              title: const Text('IGST'),
              trailing: Text(m(t.igst)),
            ),
          if (t.vat > 0)
            ListTile(
              dense: true,
              title: const Text('VAT'),
              trailing: Text(m(t.vat)),
            ),
          ListTile(
            title: const Text('Total'),
            trailing: Text(
              m(t.total),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final p in order.payments)
            ListTile(
              dense: true,
              title: Text('Paid ${formatDate(p.on)}'),
              subtitle: p.note.isEmpty ? null : Text(p.note),
              trailing: Text(m(p.amountMinor)),
            ),
          ListTile(
            title: const Text('Balance due'),
            trailing: Text(
              m(t.balance),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Record payment'),
                  onPressed: () async {
                    final v = await promptText(
                      context,
                      'Amount received',
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validate: (x) => (parseMoney(x) ?? 0) <= 0
                          ? 'Enter an amount like 500 or 1,250.50'
                          : null,
                    );
                    final amount = v == null ? null : parseMoney(v);
                    if (amount != null) {
                      await edit(
                        () => order.payments.add(Payment(today, amount)),
                      );
                    }
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Copy bill'),
                  onPressed: () async {
                    final gaps = billGaps(order, s);
                    if (gaps.isNotEmpty &&
                        !await confirm(
                          context,
                          'The bill is missing details',
                          gaps.join('\n'),
                          yes: 'Copy anyway',
                        )) {
                      return;
                    }
                    if (context.mounted) {
                      await copyText(context, billText(book, order), 'Bill');
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<OrderLine?> _lineDialog(BuildContext context, String garment) {
  final desc = TextEditingController(text: 'Stitching — $garment');
  final qty = TextEditingController(text: '1');
  final price = TextEditingController();
  String? error;
  return showDialog<OrderLine>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Add line'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: desc,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: qty,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Quantity'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Price each',
                errorText: error,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final q = int.tryParse(qty.text.trim());
              final p = parseMoney(price.text);
              if (desc.text.trim().isEmpty || q == null || q < 1 || q > 999) {
                setState(
                  () => error = 'Need a description and a quantity 1–999',
                );
              } else if (p == null || p * q > maxAmountMinor) {
                setState(() => error = 'Enter a price like 850 or 1,250.50');
              } else {
                Navigator.pop(context, OrderLine(desc.text.trim(), q, p));
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    ),
  );
}

Future<FitAdjustment?> _adjustmentDialog(
  BuildContext context,
  GarmentType g,
  LengthUnit unit,
) {
  var point = g.pointKeys.first;
  var carry = true;
  final delta = TextEditingController();
  String? error;
  return showDialog<FitAdjustment>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Fitting change'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: point,
              decoration: const InputDecoration(labelText: 'Where'),
              items: [
                for (final p in g.points)
                  DropdownMenuItem(value: p.key, child: Text(p.label)),
              ],
              onChanged: (v) => setState(() => point = v ?? point),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: delta,
              decoration: InputDecoration(
                labelText: 'Change (${unit.symbol})',
                hintText: '+1/2 to let out, -1/4 to take in',
                errorText: error,
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: carry,
              title: const Text('Remember for next time'),
              onChanged: (v) => setState(() => carry = v),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final d = Length.tryParse(delta.text, unit);
              if (d == null || d.isZero || d.abs().roundedMm > 200) {
                setState(() => error = 'A change like +1/2 or -1 (max 20 cm)');
                return;
              }
              Navigator.pop(
                context,
                FitAdjustment(point, d, carryForward: carry),
              );
            },
            child: const Text('Add'),
          ),
        ],
      ),
    ),
  );
}
