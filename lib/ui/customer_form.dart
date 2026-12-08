import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/dates.dart';
import 'common.dart';

/// Opens the customer form; returns the customer id when saved.
Future<String?> showCustomerForm(
  BuildContext context, {
  String? customerId,
  String? relativeOf,
}) => Navigator.push<String>(
  context,
  MaterialPageRoute(
    builder: (_) =>
        CustomerForm(customerId: customerId, relativeOf: relativeOf),
  ),
);

class CustomerForm extends StatefulWidget {
  const CustomerForm({this.customerId, this.relativeOf, super.key});

  final String? customerId;

  /// For a new customer: put them in this customer's household.
  final String? relativeOf;

  @override
  State<CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<CustomerForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _relation = TextEditingController();
  final _consentNote = TextEditingController();
  final _body = TextEditingController();
  final _style = TextEditingController();
  FitPreference _fit = FitPreference.regular;
  DateTime? _consentOn;
  bool _loaded = false;
  String? _nameError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final c = widget.customerId == null
        ? null
        : BookScope.of(context).book.customer(widget.customerId!);
    if (c != null) {
      _name.text = c.name;
      _phone.text = c.phone;
      _relation.text = c.relation;
      _consentNote.text = c.consentNote;
      _body.text = c.bodyNotes;
      _style.text = c.styleNotes;
      _fit = c.fit;
      _consentOn = c.consentOn;
    } else {
      _consentNote.text = 'Measurements and preferences kept to make garments';
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _relation, _consentNote, _body, _style]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'A name is needed');
      return;
    }
    final store = BookScope.of(context);
    final id = widget.customerId ?? store.newId('c');
    await store.mutate((book) {
      var c = book.customer(id);
      if (c == null) {
        c = Customer(id: id, name: name);
        book.customers.add(c);
        final rel = widget.relativeOf;
        if (rel != null) book.linkHousehold(rel, id);
      }
      c
        ..name = name
        ..phone = _phone.text.trim()
        ..relation = _relation.text.trim()
        ..consentOn = _consentOn
        ..consentNote = _consentNote.text.trim()
        ..bodyNotes = _body.text.trim()
        ..styleNotes = _style.text.trim()
        ..fit = _fit;
    });
    if (mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final today = BookScope.todayOf(context);
    final relativeName = widget.relativeOf == null
        ? null
        : BookScope.of(context).book.nameOf(widget.relativeOf!);
    const gap = SizedBox(height: 12);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.customerId == null ? 'New customer' : 'Edit customer',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (relativeName != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('Relative of $relativeName'),
            ),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Name',
              errorText: _nameError,
            ),
          ),
          gap,
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone (optional)'),
          ),
          gap,
          TextField(
            controller: _relation,
            decoration: const InputDecoration(
              labelText: 'Relation / note (optional)',
              hintText: 'e.g. daughter, lives in Dubai',
            ),
          ),
          gap,
          DropdownButtonFormField<FitPreference>(
            isExpanded: true,
            initialValue: _fit,
            decoration: const InputDecoration(labelText: 'Usual fit'),
            items: [
              for (final f in FitPreference.values)
                DropdownMenuItem(value: f, child: Text(f.label)),
            ],
            onChanged: (f) => setState(() => _fit = f ?? _fit),
          ),
          gap,
          TextField(
            controller: _body,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Body notes',
              hintText: 'e.g. right shoulder 1/2 in lower; slight stoop',
            ),
          ),
          gap,
          TextField(
            controller: _style,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Style preferences',
              hintText: 'e.g. boat neck, no padding, 3/4 sleeves, piping',
            ),
          ),
          const SizedBox(height: 20),
          Text('Consent', style: Theme.of(context).textTheme.titleMedium),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _consentOn != null,
            title: const Text('Customer agreed to the shop keeping this'),
            subtitle: Text(
              _consentOn == null
                  ? 'Ask before saving measurements'
                  : 'Recorded ${formatDate(_consentOn!)}',
            ),
            onChanged: (v) =>
                setState(() => _consentOn = v == true ? today : null),
          ),
          TextField(
            controller: _consentNote,
            decoration: const InputDecoration(labelText: 'What they agreed to'),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('Save customer')),
        ],
      ),
    );
  }
}
