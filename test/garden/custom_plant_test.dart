import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geaux_farm/features/care/application/care_schedule_provider.dart';
import 'package:geaux_farm/features/catalog/data/catalog_provider.dart';
import 'package:geaux_farm/features/catalog/data/custom_plants_repository.dart';
import 'package:geaux_farm/features/catalog/domain/custom_plant.dart';
import 'package:geaux_farm/features/catalog/domain/plant.dart';
import 'package:geaux_farm/features/garden/application/garden_provider.dart';
import 'package:geaux_farm/features/garden/domain/planting.dart';

import '../helpers/persisted_app_harness.dart' show settleDrift;
import 'garden_harness.dart';

CustomPlantInput input({
  String name = 'Okra',
  MaturityKind maturity = MaturityKind.harvest,
  int daysMin = 50,
  int daysMax = 65,
  int water = 2,
}) => CustomPlantInput(
  commonName: name,
  category: PlantCategory.vegetable,
  maturityKind: maturity,
  startMethod: StartMethod.seed,
  daysMin: daysMin,
  daysMax: daysMax,
  waterEveryDays: water,
);

void main() {
  group('CustomPlantInput.error', () {
    test('is null for a complete input', () {
      expect(input().error, isNull);
    });

    test('needs a name', () {
      expect(input(name: '   ').error, 'Give your plant a name.');
    });

    test('needs a day range that runs forward', () {
      expect(input(daysMin: 0).error, isNotNull);
      expect(input(daysMin: 70, daysMax: 60).error, isNotNull);
    });

    test('ignores days for a foliage plant', () {
      expect(
        input(maturity: MaturityKind.foliage, daysMin: 0, daysMax: 0).error,
        isNull,
      );
    });
  });

  test('a custom plant has care data but is never scorable', () {
    final p = customPlant(
      id: 'custom-1',
      commonName: 'Okra',
      category: PlantCategory.vegetable,
      maturityKind: MaturityKind.harvest,
      startMethod: StartMethod.seed,
      daysMin: 50,
      daysMax: 65,
      waterEveryDays: 2,
    );
    expect(p.scorable, isFalse);
    expect(p.water!.everyDaysOutdoor, 2);
    expect(p.starts!.single.daysMax, 65);
    expect(p.timeToGrowLabel, 'Harvest in 50–65 days');
    expect(isCustomPlantId(p.id), isTrue);
  });

  test(
    'an added plant joins allPlantsProvider but not the catalog, and its '
    'planting shows in the garden and gets watering in the care list',
    () async {
      final db = openGardenDb();
      await seedSpace(db);
      await seedProfile(db);
      final container = ProviderContainer(overrides: gardenOverrides(db));
      addTearDown(container.dispose);
      // Drift streams only start once something listens to the provider.
      container.listen(allPlantsProvider, (_, _) {});
      container.listen(gardenProvider, (_, _) {});
      container.listen(careScheduleProvider, (_, _) {});

      final plant = await container
          .read(customPlantsRepositoryProvider)
          .add(input());
      expect(plant.id, startsWith(customPlantIdPrefix));
      await seedPlanting(
        db,
        plantId: plant.id,
        nickname: 'Okra',
        setup: GrowSetup.outdoor,
        startMethod: 'seed',
        plantedOn: DateTime(2026, 10, 1),
      );
      await pumpEventQueue();

      final all = await container.read(allPlantsProvider.future);
      final catalog = await container.read(catalogProvider.future);
      expect(all.map((p) => p.id), contains(plant.id));
      expect(catalog.map((p) => p.id), isNot(contains(plant.id)));

      final garden = await container.read(gardenProvider.future);
      expect(garden.single.plant.commonName, 'Okra');

      final care = await container.read(careScheduleProvider.future);
      expect(care.where((t) => t.plantingId == 'p1'), isNotEmpty);
    },
  );

  testWidgets('the empty garden opens the form, and saving adds the plant', (
    tester,
  ) async {
    final db = openGardenDb();
    await seedSpace(db);
    await seedProfile(db, permissionAsked: true);
    await pumpGarden(tester, db, height: 2400);

    await tester.tap(find.text('ADD YOUR OWN PLANT'));
    await settleDrift(tester);
    expect(find.text('Plant name'), findsOneWidget);

    // Saving without a name shows the problem instead.
    await tester.tap(find.text('ADD TO MY GARDEN'));
    await settleDrift(tester);
    expect(find.text('Give your plant a name.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('custom-plant-name')),
      'Okra',
    );
    await tester.tap(find.text('Herb'));
    await tester.tap(find.text('ADD TO MY GARDEN'));
    await settleDrift(tester);

    final custom = await db.select(db.customPlantsTable).get();
    expect(custom.single.commonName, 'Okra');
    expect(custom.single.category, PlantCategory.herb);
    final plantings = await db.select(db.plantingsTable).get();
    expect(plantings.single.plantId, custom.single.id);
    expect(plantings.single.nickname, 'Okra');
  });
}
