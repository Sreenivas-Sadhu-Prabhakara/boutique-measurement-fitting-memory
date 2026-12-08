import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/length.dart';
import '../domain/money.dart';
import 'common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final s = store.book.settings;
    Future<void> set(void Function(ShopSettings s) f) =>
        store.mutate((b) => f(b.settings));

    Widget text(
      String label,
      String value,
      void Function(ShopSettings s, String v) apply, {
      String? hint,
    }) => ListTile(
      title: Text(label),
      subtitle: Text(value.isEmpty ? (hint ?? 'Not set') : value),
      onTap: () async {
        final v = await promptText(context, label, initial: value, hint: hint);
        if (v != null) await set((s) => apply(s, v));
      },
    );

    Widget number(
      String label,
      String shown,
      int? Function(String) parse,
      void Function(ShopSettings s, int v) apply, {
      String? note,
    }) => ListTile(
      title: Text(label),
      subtitle: Text(note == null ? shown : '$shown · $note'),
      onTap: () async {
        final v = await promptText(
          context,
          label,
          initial: shown,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          validate: (x) => parse(x) == null ? 'Not a valid number' : null,
        );
        final n = v == null ? null : parse(v);
        if (n != null) await set((s) => apply(s, n));
      },
    );

    int? whole(String x, int max) {
      final n = int.tryParse(x.trim());
      return n == null || n < 0 || n > max ? null : n;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const SectionTitle('Shop'),
          text('Shop name', s.shopName, (s, v) => s.shopName = v),
          text('Address', s.shopAddress, (s, v) => s.shopAddress = v),
          text(
            'GSTIN / TIN',
            s.taxId,
            (s, v) => s.taxId = v.toUpperCase(),
            hint: 'Printed on bills if set',
          ),
          ListTile(
            title: const Text('Currency'),
            trailing: SegmentedButton<Currency>(
              showSelectedIcon: false,
              segments: [
                for (final c in Currency.values)
                  ButtonSegment(value: c, label: Text(c.code)),
              ],
              selected: {s.currency},
              onSelectionChanged: (v) => set((s) => s.currency = v.first),
            ),
          ),
          const SectionTitle('Measuring'),
          ListTile(
            title: const Text('Default unit'),
            trailing: SegmentedButton<LengthUnit>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: LengthUnit.inch, label: Text('in')),
                ButtonSegment(value: LengthUnit.cm, label: Text('cm')),
              ],
              selected: {s.unit},
              onSelectionChanged: (v) => set((s) => s.unit = v.first),
            ),
          ),
          number(
            'Re-measure after (months)',
            '${s.staleMonths}',
            (x) => whole(x, 120),
            (s, v) => s.staleMonths = v,
            note: '0 = never flag',
          ),
          number(
            'Query a change bigger than (%)',
            '${s.changeLimitPercent}',
            (x) => whole(x, 100),
            (s, v) => s.changeLimitPercent = v,
            note: 'against the last measurement',
          ),
          const SectionTitle('Tax on bills — check current rules'),
          ListTile(
            title: const Text('Default for new orders'),
            subtitle: Text(s.defaultTaxMode.label),
            onTap: () async {
              final v = await showDialog<TaxMode>(
                context: context,
                builder: (context) => SimpleDialog(
                  title: const Text('Default tax'),
                  children: [
                    for (final t in TaxMode.values)
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(context, t),
                        child: Text(t.label),
                      ),
                  ],
                ),
              );
              if (v != null) await set((s) => s.defaultTaxMode = v);
            },
          ),
          number(
            'GST rate (%)',
            formatRate(s.gstRateBp),
            parseRate,
            (s, v) => s.gstRateBp = v,
            note: s.gstRateBp == 0
                ? 'not set — enter your rate'
                : 'check current rules',
          ),
          text(
            'SAC / HSN code',
            s.serviceCode,
            (s, v) => s.serviceCode = v,
            hint: 'Not set — check current rules',
          ),
          text(
            'Place of supply (state)',
            s.placeOfSupply,
            (s, v) => s.placeOfSupply = v,
            hint: 'e.g. 29-Karnataka',
          ),
          number(
            'VAT rate (%)',
            formatRate(s.vatRateBp),
            parseRate,
            (s, v) => s.vatRateBp = v,
            note: 'check current rules',
          ),
          SwitchListTile(
            title: const Text('Prices I type include tax'),
            value: s.pricesIncludeTax,
            onChanged: (v) => set((s) => s.pricesIncludeTax = v),
          ),
          const SectionTitle('Data on this phone'),
          ListTile(
            title: Text(
              store.isPersistent
                  ? 'Everything is stored on this phone only.'
                  : 'This phone gave no storage: nothing will be kept.',
            ),
            subtitle: const Text(
              'No account, no server, no sync. Deleting the app deletes the book.',
            ),
          ),
          ListTile(
            leading: Icon(
              Icons.delete_forever,
              color: Theme.of(context).colorScheme.error,
            ),
            title: const Text('Delete everything'),
            onTap: () async {
              if (await confirm(
                context,
                'Delete everything?',
                'Every customer, measurement and order on this phone is '
                    'deleted. There is no other copy.',
                yes: 'Delete everything',
              )) {
                await store.deleteEverything();
              }
            },
          ),
        ],
      ),
    );
  }
}
