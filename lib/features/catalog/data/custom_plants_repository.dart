import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/ids.dart';
import '../../recommendations/application/clock_provider.dart';
import '../domain/custom_plant.dart';
import '../domain/plant.dart';
import 'catalog_provider.dart';

/// Stores the plants the user adds themselves (Drift `custom_plants`).
class CustomPlantsRepository {
  CustomPlantsRepository(this._db, {required this.now, Random? random})
    : _random = random ?? Random.secure();

  final AppDatabase _db;
  final DateTime Function() now;
  final Random _random;

  /// Saves [input] and returns it as a [Plant]. Throws [ArgumentError]
  /// when [CustomPlantInput.error] is set.
  Future<Plant> add(CustomPlantInput input) async {
    final error = input.error;
    if (error != null) throw ArgumentError(error);
    final foliage = input.maturityKind == MaturityKind.foliage;
    final row = CustomPlantRow(
      id: '$customPlantIdPrefix${uuidV4(_random)}',
      commonName: input.commonName.trim(),
      category: input.category,
      maturityKind: input.maturityKind,
      startMethod: input.startMethod,
      daysMin: foliage ? 0 : input.daysMin,
      daysMax: foliage ? 0 : input.daysMax,
      waterEveryDays: input.waterEveryDays,
      createdAt: now(),
    );
    await _db.into(_db.customPlantsTable).insert(row);
    return plantFromCustomRow(row);
  }
}

Plant plantFromCustomRow(CustomPlantRow r) => customPlant(
  id: r.id,
  commonName: r.commonName,
  category: r.category,
  maturityKind: r.maturityKind,
  startMethod: r.startMethod,
  daysMin: r.daysMin,
  daysMax: r.daysMax,
  waterEveryDays: r.waterEveryDays,
);

final customPlantsRepositoryProvider = Provider<CustomPlantsRepository>(
  (ref) => CustomPlantsRepository(
    ref.watch(appDatabaseProvider),
    now: ref.watch(clockProvider),
  ),
);

/// Every user-added plant, oldest first.
final customPlantsProvider = StreamProvider<List<Plant>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final query = db.select(db.customPlantsTable)
    ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
  return query.watch().map((rows) => rows.map(plantFromCustomRow).toList());
});

/// The curated catalog plus the user's own plants. My Garden, Care, and
/// garden alerts read this; recommendations and community guides keep to
/// [catalogProvider], since a custom plant has no scoring data and other
/// users can't see it.
final allPlantsProvider = FutureProvider<List<Plant>>((ref) async {
  final catalog = await ref.watch(catalogProvider.future);
  final custom = await ref.watch(customPlantsProvider.future);
  return [...catalog, ...custom];
});
