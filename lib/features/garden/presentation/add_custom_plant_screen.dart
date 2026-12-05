import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/theme.dart';
import '../../../app/widgets/widgets.dart';
import '../../care/application/care_schedule_provider.dart';
import '../../catalog/data/custom_plants_repository.dart';
import '../../catalog/domain/custom_plant.dart';
import '../../catalog/domain/plant.dart';
import '../../catalog/presentation/plant_art.dart';
import '../../onboarding/data/profile_providers.dart';
import '../../recommendations/application/clock_provider.dart';
import '../../recommendations/application/recommendations_provider.dart';
import '../data/garden_repository.dart';
import '../domain/planting.dart';
import '../domain/planting_copy.dart';
import 'grow_this_sheet.dart';
import 'planting_added_screen.dart';

/// Opens the add-your-own-plant form. When the user adds a plant, shows
/// PD-03 Added, then My Garden.
Future<void> addCustomPlant(BuildContext context) async {
  final name = await Navigator.of(context, rootNavigator: true).push<String>(
    MaterialPageRoute(builder: (_) => const AddCustomPlantScreen()),
  );
  if (name == null || !context.mounted) return;
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(builder: (_) => PlantingAddedScreen(name: name)),
  );
  if (context.mounted) context.go('/garden');
}

String plantCategoryLabel(PlantCategory c) => switch (c) {
  PlantCategory.vegetable => 'Vegetable',
  PlantCategory.herb => 'Herb',
  PlantCategory.fruit => 'Fruit',
  PlantCategory.flower => 'Flower',
  PlantCategory.shrub => 'Shrub',
  PlantCategory.houseplant => 'Houseplant',
};

String maturityKindLabel(MaturityKind k) => switch (k) {
  MaturityKind.harvest => 'Harvest',
  MaturityKind.bloom => 'Blooms',
  MaturityKind.establish => 'Settles in',
  MaturityKind.foliage => 'Leaves',
};

/// A form for a plant that is not in the catalog: what it is, how long it
/// takes, how often to water it, and where it grows. Saving stores the
/// plant and adds it to My Garden, then pops with its name.
class AddCustomPlantScreen extends ConsumerStatefulWidget {
  const AddCustomPlantScreen({super.key});

  @override
  ConsumerState<AddCustomPlantScreen> createState() =>
      _AddCustomPlantScreenState();
}

class _AddCustomPlantScreenState extends ConsumerState<AddCustomPlantScreen> {
  final _name = TextEditingController();
  final _daysMin = TextEditingController(text: '60');
  final _daysMax = TextEditingController(text: '90');

  PlantCategory _category = PlantCategory.vegetable;
  MaturityKind _maturity = MaturityKind.harvest;
  StartMethod _start = StartMethod.seed;
  int _waterEvery = 3;
  GrowSetup? _setup;
  bool _inContainer = false;
  DateTime? _plantedOn;
  bool _saving = false;
  bool _showError = false;

  @override
  void dispose() {
    _name.dispose();
    _daysMin.dispose();
    _daysMax.dispose();
    super.dispose();
  }

  CustomPlantInput get _input => CustomPlantInput(
    commonName: _name.text,
    category: _category,
    maturityKind: _maturity,
    startMethod: _start,
    daysMin: int.tryParse(_daysMin.text) ?? 0,
    daysMax: int.tryParse(_daysMax.text) ?? 0,
    waterEveryDays: _waterEvery,
  );

  Future<void> _pickDate(DateTime current, DateTime today) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(today.year, today.month, today.day - 365),
      lastDate: today,
    );
    if (picked != null && mounted) setState(() => _plantedOn = picked);
  }

  Future<void> _add({
    required String spaceId,
    required GrowSetup setup,
    required DateTime plantedOn,
  }) async {
    final input = _input;
    if (input.error != null) {
      setState(() => _showError = true);
      return;
    }
    setState(() => _saving = true);
    try {
      final plant = await ref.read(customPlantsRepositoryProvider).add(input);
      await ref
          .read(gardenRepositoryProvider)
          .addPlanting(
            plant: plant,
            spaceId: spaceId,
            nickname: '',
            setup: setup,
            inContainer: _inContainer,
            startMethod: _start,
            plantedOn: plantedOn,
          );
      ref.invalidate(careScheduleProvider);
      if (mounted) Navigator.of(context).pop(plant.commonName);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't add it. Try again.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final space = ref.watch(primarySpaceProvider).value;
    final today = ref.watch(todayProvider);
    final setup =
        _setup ?? (space == null ? null : defaultGrowSetup(space.type));
    final plantedOn = _plantedOn ?? today;
    final error = _showError ? _input.error : null;
    final foliage = _maturity == MaturityKind.foliage;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                AppSpacing.sm,
                AppSpacing.screenPadding,
                AppSpacing.md,
              ),
              child: GeauxTopBar(
                title: 'Add your own plant',
                leading: GeauxCircleButton(
                  icon: Symbols.arrow_back_rounded,
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  0,
                  AppSpacing.screenPadding,
                  AppSpacing.xl,
                ),
                children: [
                  Text(
                    "Can't find it in our list? Tell us a little about it "
                    "and we'll plan its care.",
                    style: AppText.bodySm.copyWith(color: AppColors.soil600),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const _Heading('Plant name'),
                  GeauxTextField(
                    key: const ValueKey('custom-plant-name'),
                    controller: _name,
                    hintText: 'e.g. Okra',
                    prefixIcon: Symbols.eco_rounded,
                    maxLength: 40,
                    textCapitalization: TextCapitalization.words,
                    hasError: error != null && _name.text.trim().isEmpty,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const _Heading('What kind of plant is it?'),
                  _CategoryGrid(
                    selected: _category,
                    onSelected: (c) => setState(() => _category = c),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  const _Heading('What does it grow toward?'),
                  GeauxSegmentedChoice<MaturityKind>(
                    options: [
                      for (final k in MaturityKind.values)
                        (k, maturityKindLabel(k)),
                    ],
                    selected: _maturity,
                    onSelected: (k) => setState(() => _maturity = k),
                  ),
                  if (!foliage) ...[
                    const SizedBox(height: AppSpacing.lg),
                    _Heading(
                      'Days until it ${switch (_maturity) {
                        MaturityKind.harvest => 'is ready to harvest',
                        MaturityKind.bloom => 'blooms',
                        _ => 'settles in',
                      }}',
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _DaysField(
                            key: const ValueKey('custom-plant-days-min'),
                            controller: _daysMin,
                            hint: 'From',
                            onChanged: () => setState(() {}),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                          ),
                          child: Text(
                            '–',
                            style: AppText.body.copyWith(
                              color: AppColors.soil600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _DaysField(
                            key: const ValueKey('custom-plant-days-max'),
                            controller: _daysMax,
                            hint: 'To',
                            onChanged: () => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  const _Heading('How are you starting it?'),
                  GeauxSegmentedChoice<StartMethod>(
                    options: [
                      for (final m in StartMethod.values)
                        (m, startMethodLabel(m)),
                    ],
                    selected: _start,
                    onSelected: (m) => setState(() => _start = m),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  const _Heading('How often does it need water?'),
                  _WaterStepper(
                    days: _waterEvery,
                    onChanged: (d) => setState(() => _waterEvery = d),
                  ),
                  if (setup != null) ...[
                    const SizedBox(height: AppSpacing.xl),
                    const _Heading('Where will it grow?'),
                    GeauxSegmentedChoice<GrowSetup>(
                      options: [
                        for (final s in GrowSetup.values)
                          (s, growSetupLabel(s)),
                      ],
                      selected: setup,
                      onSelected: (s) => setState(() => _setup = s),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    GeauxCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'In a pot or container',
                              style: AppText.body.copyWith(
                                color: AppColors.soil900,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Switch(
                            value: _inContainer,
                            activeTrackColor: AppColors.leaf500,
                            onChanged: (v) => setState(() => _inContainer = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const _Heading('Planted'),
                    GeauxCard(
                      onTap: () => _pickDate(plantedOn, today),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        children: [
                          const Icon(
                            Symbols.calendar_today_rounded,
                            size: AppIconSize.md,
                            color: AppColors.soil600,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            plantedDateLabel(plantedOn, today),
                            style: AppText.body.copyWith(
                              color: AppColors.soil900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    GeauxAlertBanner(
                      message: error,
                      icon: Symbols.error_rounded,
                      accent: AppColors.possible,
                      tint: AppColors.gold100,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  GeauxButton(
                    label: 'Add to my garden',
                    onPressed: _saving || space == null || setup == null
                        ? null
                        : () => _add(
                            spaceId: space.id,
                            setup: setup,
                            plantedOn: plantedOn,
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(
        text,
        style: AppText.body.copyWith(
          color: AppColors.soil900,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// The six catalog categories as tappable tiles, three to a row.
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.selected, required this.onSelected});

  final PlantCategory selected;
  final ValueChanged<PlantCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    const values = PlantCategory.values;
    return Column(
      children: [
        for (var row = 0; row < values.length; row += 3) ...[
          if (row > 0) const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (var i = row; i < row + 3; i++) ...[
                if (i > row) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _CategoryChoice(
                    category: values[i],
                    selected: values[i] == selected,
                    onTap: () => onSelected(values[i]),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _CategoryChoice extends StatelessWidget {
  const _CategoryChoice({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final PlantCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: GeauxCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.sm,
        ),
        color: selected ? AppColors.leaf100 : AppColors.white,
        borderColor: selected ? AppColors.leaf500 : AppColors.stone200,
        ledgeColor: selected ? AppColors.leaf500 : AppColors.stone200,
        child: Column(
          children: [
            PlantTile(category: category, size: 36),
            const SizedBox(height: AppSpacing.xs),
            Text(
              plantCategoryLabel(category),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(
                color: selected ? AppColors.leaf700 : AppColors.soil900,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DaysField extends StatelessWidget {
  const _DaysField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return GeauxTextField(
      controller: controller,
      hintText: hint,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
      onChanged: (_) => onChanged(),
    );
  }
}

/// "Every 3 days" with − and + buttons, 1 to 30 days.
class _WaterStepper extends StatelessWidget {
  const _WaterStepper({required this.days, required this.onChanged});

  final int days;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return GeauxCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          const Icon(
            Symbols.water_drop_rounded,
            size: AppIconSize.lg,
            color: AppColors.leaf500,
            fill: 1,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              days == 1 ? 'Every day' : 'Every $days days',
              style: AppText.body.copyWith(
                color: AppColors.soil900,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          GeauxCircleButton(
            icon: Symbols.remove_rounded,
            tooltip: 'Water more often',
            onPressed: days > 1 ? () => onChanged(days - 1) : null,
          ),
          const SizedBox(width: AppSpacing.sm),
          GeauxCircleButton(
            icon: Symbols.add_rounded,
            tooltip: 'Water less often',
            onPressed: days < 30 ? () => onChanged(days + 1) : null,
          ),
        ],
      ),
    );
  }
}
