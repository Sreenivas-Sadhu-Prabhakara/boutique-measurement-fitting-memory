import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/dates.dart';
import '../domain/garments.dart';
import '../domain/recall.dart';
import 'common.dart';
import 'customer_form.dart';
import 'customer_screen.dart';
import 'order_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final today = BookScope.todayOf(context);
    final soon = upcoming(book, today);
    final customers = book.search(_query);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sukat'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final id = await showCustomerForm(context);
          if (id != null && context.mounted) openCustomer(context, id);
        },
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('New customer'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          if (store.saveError != null)
            MaterialBanner(
              content: Text(store.saveError!),
              actions: const [SizedBox.shrink()],
            ),
          if (soon.isNotEmpty) ...[
            const SectionTitle('Coming up'),
            for (final (order, date, what) in soon)
              ListTile(
                leading: Icon(
                  what == 'Trial' ? Icons.checkroom : Icons.event_available,
                  color: date.isBefore(today)
                      ? Theme.of(context).colorScheme.error
                      : null,
                ),
                title: Text(
                  '$what ${_when(date, today)} · '
                  '${book.nameOf(order.forCustomerId)}',
                ),
                subtitle: Text(
                  '#${order.number} ${garmentByKey(order.garmentKey).label} · '
                  '${order.status.label}',
                ),
                onTap: () => openOrder(context, order.id),
              ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Find by name, phone or relation',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (book.customers.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No customers yet. Add one, take their measurements once, '
                'and they are remembered for every order after.',
                textAlign: TextAlign.center,
              ),
            )
          else if (customers.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nobody matches.', textAlign: TextAlign.center),
            ),
          for (final c in customers)
            ListTile(
              leading: CircleAvatar(
                child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase()),
              ),
              title: Text(c.name),
              subtitle: Text(
                [
                  if (c.relation.isNotEmpty) c.relation,
                  if (c.phone.isNotEmpty) c.phone,
                  _lastMeasured(store.book.setsFor(c.id), today),
                ].join(' · '),
              ),
              onTap: () => openCustomer(context, c.id),
            ),
        ],
      ),
    );
  }

  static String _lastMeasured(List<MeasurementSet> sets, DateTime today) =>
      sets.isEmpty
      ? 'not measured'
      : 'measured ${formatAge(sets.first.takenOn, today)}';

  static String _when(DateTime d, DateTime today) {
    final n = daysBetween(today, d);
    if (n < 0) return '${-n}d overdue';
    if (n == 0) return 'today';
    if (n == 1) return 'tomorrow';
    return 'in $n days';
  }
}

void openCustomer(BuildContext context, String id) => Navigator.push(
  context,
  MaterialPageRoute<void>(builder: (_) => CustomerScreen(customerId: id)),
);

void openOrder(BuildContext context, String id) => Navigator.push(
  context,
  MaterialPageRoute<void>(builder: (_) => OrderScreen(orderId: id)),
);
