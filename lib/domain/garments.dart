/// The measurement points a tailor takes, and which ones each garment needs.
///
/// Points are shared across garments: a customer's bust measured for a blouse
/// is recalled for a dress. The plausible range on each point exists only to
/// catch slips of the pen (43 typed for 34, centimetres typed into an inch
/// field); it is deliberately wide and covers children as well as adults.
library;

import 'length.dart';

class MeasurePoint {
  const MeasurePoint(this.key, this.label, this.minCm, this.maxCm);

  final String key;
  final String label;
  final int minCm;
  final int maxCm;

  bool isPlausible(Length value) {
    final mm = value.roundedMm;
    return mm >= minCm * 10 && mm <= maxCm * 10;
  }
}

const List<MeasurePoint> measurePoints = [
  MeasurePoint('neck', 'Neck', 20, 60),
  MeasurePoint('shoulder', 'Shoulder width', 20, 65),
  MeasurePoint('bust', 'Bust / chest', 45, 170),
  MeasurePoint('underbust', 'Under-bust', 40, 160),
  MeasurePoint('waist', 'Waist', 35, 170),
  MeasurePoint('hip', 'Hip / seat', 45, 180),
  MeasurePoint('apex', 'Shoulder to apex', 10, 45),
  MeasurePoint('apexToApex', 'Apex to apex', 8, 35),
  MeasurePoint('frontNeck', 'Front neck depth', 3, 40),
  MeasurePoint('backNeck', 'Back neck depth', 2, 40),
  MeasurePoint('armhole', 'Armhole', 20, 70),
  MeasurePoint('sleeveLength', 'Sleeve length', 3, 80),
  MeasurePoint('sleeveRound', 'Sleeve round (bicep)', 12, 60),
  MeasurePoint('sleeveOpening', 'Sleeve opening / cuff', 8, 50),
  MeasurePoint('blouseLength', 'Blouse length', 20, 65),
  MeasurePoint('topLength', 'Top / kameez / shirt length', 30, 150),
  MeasurePoint('fullLength', 'Full length (shoulder to hem)', 50, 180),
  MeasurePoint('skirtLength', 'Skirt / lehenga length', 30, 130),
  MeasurePoint('thigh', 'Thigh', 25, 95),
  MeasurePoint('knee', 'Knee', 20, 65),
  MeasurePoint('bottomOpening', 'Bottom / hem opening', 10, 70),
  MeasurePoint('inseam', 'Inseam', 30, 100),
  MeasurePoint('outseam', 'Trouser / salwar length', 40, 130),
];

final Map<String, MeasurePoint> _pointsByKey = {
  for (final p in measurePoints) p.key: p,
};

MeasurePoint? pointByKey(String key) => _pointsByKey[key];

class GarmentType {
  const GarmentType(this.key, this.label, this.pointKeys);

  final String key;
  final String label;
  final List<String> pointKeys;

  List<MeasurePoint> get points => [
    for (final k in pointKeys) _pointsByKey[k]!,
  ];
}

const List<GarmentType> garmentTypes = [
  GarmentType('blouse', 'Saree blouse', [
    'bust',
    'underbust',
    'waist',
    'shoulder',
    'apex',
    'apexToApex',
    'frontNeck',
    'backNeck',
    'armhole',
    'sleeveLength',
    'sleeveRound',
    'blouseLength',
  ]),
  GarmentType('salwar', 'Salwar kameez / kurti', [
    'bust',
    'waist',
    'hip',
    'shoulder',
    'armhole',
    'sleeveLength',
    'sleeveRound',
    'frontNeck',
    'topLength',
    'outseam',
    'bottomOpening',
  ]),
  GarmentType('kurta', 'Kurta (men)', [
    'neck',
    'bust',
    'waist',
    'hip',
    'shoulder',
    'sleeveLength',
    'sleeveOpening',
    'topLength',
  ]),
  GarmentType('shirt', 'Shirt', [
    'neck',
    'bust',
    'waist',
    'hip',
    'shoulder',
    'sleeveLength',
    'sleeveOpening',
    'topLength',
  ]),
  GarmentType('barong', 'Barong Tagalog', [
    'neck',
    'bust',
    'waist',
    'hip',
    'shoulder',
    'sleeveLength',
    'sleeveOpening',
    'topLength',
  ]),
  GarmentType('trousers', 'Trousers / pantalon', [
    'waist',
    'hip',
    'thigh',
    'knee',
    'bottomOpening',
    'inseam',
    'outseam',
  ]),
  GarmentType('skirt', 'Skirt / lehenga / saya', [
    'waist',
    'hip',
    'skirtLength',
  ]),
  GarmentType('dress', 'Dress / gown / Filipiniana', [
    'bust',
    'underbust',
    'waist',
    'hip',
    'shoulder',
    'apex',
    'armhole',
    'sleeveLength',
    'sleeveRound',
    'fullLength',
  ]),
  GarmentType('blazer', 'Blazer / coat', [
    'bust',
    'waist',
    'hip',
    'shoulder',
    'sleeveLength',
    'topLength',
  ]),
];

GarmentType garmentByKey(String? key) =>
    garmentTypes.firstWhere((g) => g.key == key, orElse: () => garmentTypes[0]);
