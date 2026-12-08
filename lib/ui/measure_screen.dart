import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/dates.dart';
import '../domain/garments.dart';
import '../domain/length.dart';
import '../domain/recall.dart';
import 'common.dart';

/// Takes a new set of body measurements. Fields start empty — last time's
/// number is shown beside each one, but a tape reading is never pre-filled,
/// so an old number cannot be saved as a new one by accident.
class MeasureScreen extends StatefulWidget {
  const MeasureScreen({
    required this.customerId,
    required this.garment,
    required this.unit,
    super.key,
  });

  final String customerId;
  final GarmentType garment;
  final LengthUnit unit;

  @override
  State<MeasureScreen> createState() => _MeasureScreenState();
}

class _MeasureScreenState extends State<MeasureScreen> {
  late GarmentType _garment = widget.garment;
  late LengthUnit _unit = widget.unit;
  MeasureSource _source = MeasureSource.inShop;
  DateTime? _takenOn;
  final _takenBy = TextEditingController();
  final _note = TextEditingController();
  final Map<String, TextEditingController> _fields = {};
  final Map<String, String> _errors = {};

  TextEditingController _field(String key) =>
      _fields.putIfAbsent(key, TextEditingController.new);

  @override
  void dispose() {
    for (final c in [..._fields.values, _takenBy, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save(DateTime today) async {
    final values = <String, Length>{};
    final errors = <String, String>{};
    for (final p in _garment.points) {
      final text = _field(p.key).text.trim();
      if (text.isEmpty) continue;
      final v = Length.tryParse(text, _unit);
      if (v == null || v.ticks <= 0) {
        errors[p.key] = _unit == LengthUnit.inch
            ? 'Write it like 34, 34.5 or 34 1/2'
            : 'Write it like 87 or 87.5';
      } else {
        values[p.key] = v;
      }
    }
    setState(() {
      _errors
        ..clear()
        ..addAll(errors);
    });
    if (errors.isNotEmpty) return;
    if (values.isEmpty) {
      toast(context, 'Enter at least one measurement');
      return;
    }
    final store = BookScope.of(context);
    final warnings = checkEntry(
      values,
      latestValues(store.book, widget.customerId),
      changeLimitPercent: store.book.settings.changeLimitPercent,
    );
    if (warnings.isNotEmpty &&
        !await confirm(
          context,
          'Check these before saving',
          warnings.map((w) => w.message(_unit)).join('\n\n'),
          yes: 'They are right — save',
        )) {
      return;
    }
    await store.mutate((b) {
      b.sets.add(
        MeasurementSet(
          id: store.newId('m'),
          customerId: widget.customerId,
          takenOn: _takenOn ?? today,
          values: values,
          unit: _unit,
          source: _source,
          takenBy: _takenBy.text.trim(),
          note: _note.text.trim(),
        ),
      );
    });
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final today = BookScope.todayOf(context);
    final last = latestValues(store.book, widget.customerId);
    const gap = SizedBox(height: 12);
    return Scaffold(
      appBar: AppBar(
        title: Text('Measure ${store.book.nameOf(widget.customerId)}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _garment.key,
            decoration: const InputDecoration(labelText: 'Garment'),
            items: [
              for (final g in garmentTypes)
                DropdownMenuItem(value: g.key, child: Text(g.label)),
            ],
            onChanged: (k) => setState(() => _garment = garmentByKey(k)),
          ),
          gap,
          Row(
            children: [
              Expanded(
                child: SegmentedButton<LengthUnit>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: LengthUnit.inch,
                      label: Text('inches'),
                    ),
                    ButtonSegment(value: LengthUnit.cm, label: Text('cm')),
                  ],
                  selected: {_unit},
                  onSelectionChanged: (s) => setState(() => _unit = s.first),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                icon: const Icon(Icons.event),
                label: Text(formatDate(_takenOn ?? today)),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _takenOn ?? today,
                    firstDate: DateTime(2000),
                    lastDate: today,
                  );
                  if (d != null) setState(() => _takenOn = d);
                },
              ),
            ],
          ),
          gap,
          DropdownButtonFormField<MeasureSource>(
            isExpanded: true,
            initialValue: _source,
            decoration: const InputDecoration(labelText: 'How it was taken'),
            items: [
              for (final s in MeasureSource.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (s) => setState(() => _source = s ?? _source),
          ),
          gap,
          TextField(
            controller: _takenBy,
            decoration: const InputDecoration(
              labelText: 'Taken by (optional)',
              hintText: 'e.g. Meena, or "her sister, by video call"',
            ),
          ),
          const SizedBox(height: 20),
          for (final p in _garment.points) ...[
            TextField(
              key: ValueKey('m-${p.key}'),
              controller: _field(p.key),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: p.label,
                suffixText: _unit.symbol,
                helperText: last[p.key] == null
                    ? null
                    : 'last: ${last[p.key]!.format(_unit, withUnit: true)}',
                errorText: _errors[p.key],
              ),
            ),
            gap,
          ],
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => _save(today),
            child: const Text('Save measurements'),
          ),
        ],
      ),
    );
  }
}
