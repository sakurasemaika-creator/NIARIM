import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/filter_def.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/widgets/filter_preset_actions.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'saving over a same-name preset replaces its settings in place',
    () async {
      SharedPreferences.setMockInitialValues({});
      final service = FilterService();
      await service.init();
      addTearDown(service.dispose);
      const first = FilterDef(
        id: 'x',
        name: '色調調整',
        kind: FilterKind.colorAdjust,
        caSaturation: 10,
      );
      await service.saveSettingsPreset(first, '夕焼け');
      final saved = service.settingsPresetNamed(FilterKind.colorAdjust, '夕焼け')!;
      expect(saved.caSaturation, 10);

      // Without overwrite a numbered copy is added, as before.
      await service.saveSettingsPreset(first.copyWith(caSaturation: 20), '夕焼け');
      expect(service.savedSettingsFor(FilterKind.colorAdjust), hasLength(2));

      await service.saveSettingsPreset(
        first.copyWith(caSaturation: 30, caBrightness: -5),
        '夕焼け',
        overwrite: true,
      );
      final after = service.settingsPresetNamed(FilterKind.colorAdjust, '夕焼け')!;
      expect(after.id, saved.id);
      expect(after.caSaturation, 30);
      expect(after.caBrightness, -5);
      expect(service.savedSettingsFor(FilterKind.colorAdjust), hasLength(2));

      // A tone-curve preset keeps its points through an overwrite too.
      const curve = FilterDef(
        id: 'y',
        name: 'トーンカーブ',
        kind: FilterKind.toneCurve,
        toneCurvePoints: [0, 0, 0.5, 0.7, 1, 1],
      );
      await service.saveSettingsPreset(curve, '柔らか');
      await service.saveSettingsPreset(
        curve.copyWith(toneCurvePoints: [0, 0.1, 1, 0.9]),
        '柔らか',
        overwrite: true,
      );
      expect(
        service
            .settingsPresetNamed(FilterKind.toneCurve, '柔らか')!
            .toneCurvePoints,
        [0, 0.1, 1, 0.9],
      );
      expect(service.savedSettingsFor(FilterKind.toneCurve), hasLength(1));
    },
  );

  testWidgets('the saved-settings list offers a share card per preset', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = FilterService();
    await tester.runAsync(() async {
      await service.init();
      await service.saveSettingsPreset(
        const FilterDef(
          id: 'x',
          name: '色調調整',
          kind: FilterKind.colorAdjust,
          caContrast: 25,
        ),
        '夕焼け',
      );
    });
    addTearDown(service.dispose);
    final preset = service.settingsPresetNamed(FilterKind.colorAdjust, '夕焼け')!;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSavedFilterPresets(
                context,
                service,
                FilterKind.colorAdjust,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('夕焼け'), findsOneWidget);
    expect(
      find.byKey(ValueKey('filter-saved-settings-share-${preset.id}')),
      findsOneWidget,
    );
    expect(
      find.byKey(ValueKey('filter-saved-settings-delete-${preset.id}')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
