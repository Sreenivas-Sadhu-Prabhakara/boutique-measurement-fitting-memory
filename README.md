# Sukat — boutique measurement and fitting memory

Tailors and boutiques re-measure repeat customers because slips get lost, and nobody remembers
that the armhole needed letting out last time. **Sukat** (Tagalog for "measurement") keeps each
customer's measurements, body notes, style and fit preferences, fitting corrections and order
history on the shop phone, and recalls them instantly for the next order — or for a relative's
order placed from another city.

Explainer site: **https://sreenivas-sadhu-prabhakara.github.io/boutique-measurement-fitting-memory/** ·
part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/), open-source tools for
micro and small businesses in India and the Philippines.

## What it does

- **Point-by-point recall.** Pick a garment (saree blouse, salwar kameez, kurta, shirt, Barong
  Tagalog, trousers, skirt/lehenga, dress/Filipiniana, blazer) and every point it needs is listed
  with the number to cut to, taken from the newest set that has that point, with its age and
  source. Points older than the re-measure interval (12 months by default) are flagged.
- **Fitting memory.** After a trial, record what changed ("armhole +1/2", "waist −1/4"). Closing
  the fitting folds each change marked *remember* into a standing correction for that customer
  and garment; the next order is cut to body + correction, and the slip shows both.
- **Exact inches and centimetres.** Type `34 1/2`, `34.5`, `34½` or `87.6 cm`. Lengths are stored
  as integer ticks (1 mm = 160, 1 inch = 4064) so both a millimetre and a sixteenth of an inch are
  whole numbers, and switching units never drifts.
- **Typo guard.** A value outside a wide plausible range (centimetres typed into an inch field) or
  more than 8% away from last time (34 typed as 43) is queried before saving. Both limits are
  settings.
- **Households.** Link relatives. An order can be placed and paid for by one member and cut for
  another; numbers a relative sends are kept and marked as sent, not taken in shop.
- **Orders that freeze their numbers.** Each order keeps a copy of the measurements it was cut
  to. Trial and delivery dates feed a "coming up / overdue" list on the home screen.
- **Bill worksheet.** Priced lines, advances and payments, balance due; GST (CGST + SGST or IGST)
  or Philippine VAT, inclusive or exclusive, in integer paise/centavos; missing GSTIN/TIN, rate,
  SAC/HSN or place of supply are listed before copying.
- **Privacy tools.** Consent recorded per customer (customers without it are flagged), a full copy
  of everything held on one customer, and erasure.
- **Offline, no account.** One JSON document on the phone. No server, no sync, no analytics, no
  network calls. Slips and bills go to the clipboard for you to send from your own chat app.

## Who it's for

Boutique tailors, bespoke dressmakers (modista) and alteration shops in India and the
Philippines who keep measurements on slips, in notebooks or in their heads today.

## The named rules it implements

| Rule | Where | What the app does |
| --- | --- | --- |
| Digital Personal Data Protection Act, 2023 (India) | `lib/domain/privacy.dart`, customer form | Consent date and purpose per customer; copy of all data held on a customer; erasure of personal data |
| Data Privacy Act of 2012, Republic Act No. 10173 (Philippines) | same | Same consent record, access copy and erasure |
| CGST Act, 2017, s.31 and CGST Rules, 2017, rule 46 — tax invoice | `lib/domain/billing.dart`, `documents.dart` | Worksheet carries supplier name/address/GSTIN, serial number, date, recipient, SAC/HSN, taxable value, rate, tax amounts, place of supply; lists what is missing |
| Intra-state CGST + SGST; inter-state IGST (IGST Act, 2017) | `billing.dart` | CGST and SGST each at half the rate, kept equal; IGST at the full rate |
| National Internal Revenue Code (Philippines), s.108 (VAT on sale of services) and s.113 (invoicing by VAT-registered persons) | `billing.dart`, `documents.dart` | VAT line at the shop's rate (12% default, editable — check current rules); TIN on the worksheet |

Rates and codes the app is not certain of are **parameters, not constants**: the GST rate has no
default and must be entered; the SAC/HSN code is the shop's to fill in; the VAT rate defaults to
12% and is editable. Each is labelled "check current rules" in Settings.

## Install and run

Flutter 3.44 or newer with Dart 3.12.

```sh
flutter pub get
flutter run                 # on a connected phone or emulator

flutter test                # measurement, recall, fitting, tax, storage and privacy rules
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release # Android
flutter build ios --release # iOS, on a Mac with Xcode
```

Data is one JSON document under the key `sukat.book.v1` in `shared_preferences`. A corrupt
document is never overwritten: it is kept under `sukat.book.v1.corrupt` and the app opens empty.

### Code layout

```
lib/domain/   pure Dart, no Flutter imports (a test enforces this)
  length.dart      exact inch/cm lengths, parsing and formatting
  garments.dart    measurement points, plausible ranges, garment point lists
  book.dart        customers, measurement sets, orders, settings, households, JSON
  recall.dart      recall, staleness, typo checks, set diffs, fitting memory, upcoming list
  billing.dart     totals and GST/VAT split in minor units, bill gaps
  documents.dart   measurement slip, workshop slip, bill worksheet text
  privacy.dart     per-customer export and erasure
  money.dart, dates.dart
lib/data/     shared_preferences repository and the ChangeNotifier store
lib/ui/       screens
test/         unit tests per domain rule, a purity test, and a widget test of the main flow
docs/         the explainer site published with GitHub Pages
```

One runtime dependency besides Flutter: `shared_preferences`, the smallest local store that works
on Android and iOS.

## Scope and accuracy — what it does NOT do

- **No cloud sync and no backup.** The book lives on one phone; lose or reset the phone and it is
  gone. Two phones cannot share a book. There is no export file; per-customer data copies, slips
  and bills go to the clipboard.
- **Not a tax invoice system.** The bill is a worksheet. A BIR invoice must come from the shop's
  registered invoice booklet or accredited system, and a GST tax invoice must follow the shop's
  own consecutive numbering per financial year. Order numbers here are a simple running count.
  The app does not decide whether tax applies, at what rate or under which code, and does not
  file returns.
- **Erasure keeps the money trail.** Erasing a customer who has orders deletes their measurements,
  notes, preferences, corrections, contact details and the measurements frozen on their orders,
  but keeps the order lines and payments under "Erased customer", because a billed order may be a
  record the shop has to keep. How long to keep it is the shop's decision — check current rules.
  A customer with no orders is removed entirely.
- **No pattern drafting or ease calculation.** Fit preference is a note for the tailor; it does not
  change any number. The plausible ranges that trigger the typo query are deliberately wide and
  are not sizing advice.
- **Decimal inches display to the nearest 1/16.** `34.3` is stored to within 0.01 mm but shown as
  `34 5/16`; centimetres show one decimal.
- **Fixed garment and point lists**, English interface, no photos of garments or customers.

MIT licensed.
