import 'plant.dart';

/// Ids of user-added plants start with this, so they never collide with a
/// `plants.json` id.
const customPlantIdPrefix = 'custom-';

bool isCustomPlantId(String plantId) => plantId.startsWith(customPlantIdPrefix);

/// What the user tells us about a plant that is not in the catalog.
class CustomPlantInput {
  const CustomPlantInput({
    required this.commonName,
    required this.category,
    required this.maturityKind,
    required this.startMethod,
    required this.daysMin,
    required this.daysMax,
    required this.waterEveryDays,
  });

  final String commonName;
  final PlantCategory category;
  final MaturityKind maturityKind;
  final StartMethod startMethod;

  /// Days from planting to harvest, bloom, or settling in. Ignored for
  /// [MaturityKind.foliage].
  final int daysMin;
  final int daysMax;
  final int waterEveryDays;

  /// Null when the input can be saved, otherwise the first problem.
  String? get error {
    if (commonName.trim().isEmpty) return 'Give your plant a name.';
    if (waterEveryDays < 1) return 'Water it at least every 1 day.';
    if (maturityKind != MaturityKind.foliage) {
      if (daysMin < 1) return 'Days to grow must be at least 1.';
      if (daysMax < daysMin) {
        return 'The longest time is shorter than the shortest.';
      }
    }
    return null;
  }
}

/// A [Plant] for a user-added record. It carries what My Garden and Care
/// need (start, maturity, water) and leaves the scoring inputs out, so it is
/// never [Plant.scorable] and stays out of recommendations.
Plant customPlant({
  required String id,
  required String commonName,
  required PlantCategory category,
  required MaturityKind maturityKind,
  required StartMethod startMethod,
  required int daysMin,
  required int daysMax,
  required int waterEveryDays,
}) {
  final foliage = maturityKind == MaturityKind.foliage;
  return Plant(
    id: id,
    commonName: commonName,
    scientificName: '',
    category: category,
    purposes: [
      switch (category) {
        PlantCategory.vegetable ||
        PlantCategory.herb ||
        PlantCategory.fruit => PlantPurpose.food,
        _ => PlantPurpose.design,
      },
    ],
    lifecycle: Lifecycle.annual,
    seasonTags: const [],
    difficulty: 2,
    sun: null,
    zones: null,
    plantTempF: null,
    growTempF: null,
    // Unknown, so frost alerts err on the side of warning.
    frostTolerance: FrostTolerance.none,
    humidity: Humidity.any,
    starts: [
      PlantStart(
        method: startMethod,
        daysMin: foliage ? 0 : daysMin,
        daysMax: foliage ? 0 : daysMax,
      ),
    ],
    productiveDays: 0,
    maturityKind: maturityKind,
    space: null,
    water: PlantWater(
      need: waterEveryDays <= 2
          ? WaterNeed.high
          : waterEveryDays <= 5
          ? WaterNeed.medium
          : WaterNeed.low,
      everyDaysOutdoor: waterEveryDays,
      everyDaysIndoor: waterEveryDays,
    ),
    care: const PlantCare(dailyMinutes: 0, weeklyMinutes: 0, tasks: []),
    tips: const [],
    image: const PlantImage(
      asset: '',
      credit: '',
      license: '',
      sourceUrl: null,
    ),
    source: 'user',
  );
}
