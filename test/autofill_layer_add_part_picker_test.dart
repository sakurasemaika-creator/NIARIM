// 自動塗り用線画レイヤー・自動塗りレイヤーは、追加するときに塗るパーツを選ぶ
// （所有者の依頼、2026-12-06「自動塗り用レイヤーを追加する時は、塗りでも線画でも
// どの自動塗り設定のどのパーツにするか選択できるようにしてください。現在どれを
// 使うか選べない状態になっています。そのため自動塗りが0件実行になってしまいます。」）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/l10n/autofill_names.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/models/layer.dart' as model;
import 'package:niarim/screens/canvas/widgets/layer_panel.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';

void main() {
  useTemporaryProjectStorage();

  late ProjectService ps;
  late AutofillPresetService presets;
  late AppLocalizations l10n;
  late String projectId;
  late String sceneId;

  Future<void> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'language': 'ja',
    });
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    Widget app(Widget home) => MultiProvider(
      providers: providers,
      child: Builder(
        builder: (context) => MaterialApp(
          theme: context.watch<ThemeService>().themeData,
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
    await tester.pumpWidget(app(const Scaffold(body: SizedBox.shrink())));
    final context = tester.element(find.byType(Scaffold));
    ps = context.read<ProjectService>();
    presets = context.read<AutofillPresetService>();
    l10n = AppLocalizations.of(context)!;
    final project = (await tester.runAsync(
      () => ps.createProject(
        name: 'parts',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 64,
        exportHeight: 64,
      ),
    ))!;
    projectId = project.id;
    sceneId = ps.scenesOf(projectId).first.id;
    await tester.pumpWidget(
      app(
        Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 320,
              height: 640,
              child: LayerPanel(
                onClose: () {},
                projectId: projectId,
                sceneId: sceneId,
                frameIndex: 0,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<model.Layer> layers() => ps.layersOf(projectId, sceneId, 0);

  Future<void> openAddSheet(WidgetTester tester, String item) async {
    await tester.tap(
      find.descendant(
        of: find.byType(LayerPanel),
        matching: find.byIcon(Icons.library_add),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, AutofillPart part) async {
    final tile = find.byKey(ValueKey('autofillPartPick-${part.id}'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    await tester.tap(tile);
    await tester.pumpAndSettle();
  }

  testWidgets('adding a line-art or fill layer asks for its part', (
    tester,
  ) async {
    await open(tester);
    final all = presets.presets.where((p) => p.parts.isNotEmpty).toList();
    expect(all.length, greaterThan(1), reason: 'built-in settings to pick');
    final linePart = all.first.parts.first;
    final fillPart = all.last.parts.last;

    await openAddSheet(tester, l10n.layerPanelMenuLineartLayer);
    expect(find.text(l10n.layerPanelAutofillPickPartTitle), findsOneWidget);
    // 設定ごとにパーツが並ぶ。
    expect(
      find.byKey(ValueKey('autofillPartPickPreset-${all.first.id}')),
      findsOneWidget,
    );
    await pick(tester, linePart);
    final line = layers().singleWhere(
      (l) => l.type == model.LayerType.autoFillLineart,
    );
    expect(line.partId, linePart.id);
    expect(
      line.name,
      l10n.layerPanelAutofillLineartLayerName(linePart.displayName(l10n)),
    );

    await openAddSheet(tester, l10n.layerPanelMenuAutofillLayer);
    await pick(tester, fillPart);
    final fill = layers().singleWhere(
      (l) => l.type == model.LayerType.autoFill,
    );
    expect(fill.partId, fillPart.id);
    expect(
      fill.name,
      l10n.layerPanelAutofillFillLayerName(fillPart.displayName(l10n)),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing the picker adds nothing', (tester) async {
    await open(tester);
    final before = layers().length;
    await openAddSheet(tester, l10n.layerPanelMenuLineartLayer);
    expect(find.text(l10n.layerPanelAutofillPickPartTitle), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(layers().length, before);
  });

  testWidgets(
    'the project\'s chosen settings are listed; none left lists all',
    (tester) async {
      await open(tester);
      final all = presets.presets.where((p) => p.parts.isNotEmpty).toList();
      await ps.setEnabledAutofillPresetIds(projectId, [all.last.id]);
      await openAddSheet(tester, l10n.layerPanelMenuLineartLayer);
      expect(
        find.byKey(ValueKey('autofillPartPick-${all.first.parts.first.id}')),
        findsNothing,
      );
      expect(
        find.byKey(ValueKey('autofillPartPick-${all.last.parts.first.id}')),
        findsOneWidget,
      );
      Navigator.of(tester.element(find.byType(BottomSheet))).pop();
      await tester.pumpAndSettle();

      await ps.setEnabledAutofillPresetIds(projectId, const []);
      await openAddSheet(tester, l10n.layerPanelMenuLineartLayer);
      expect(
        find.byKey(ValueKey('autofillPartPick-${all.first.parts.first.id}')),
        findsOneWidget,
      );
    },
  );

  testWidgets('with no settings at all, the layer can still be added', (
    tester,
  ) async {
    await open(tester);
    for (final preset in presets.presets.toList()) {
      await tester.runAsync(() => presets.removePreset(preset.id));
    }
    await tester.pump();
    await openAddSheet(tester, l10n.layerPanelMenuLineartLayer);
    expect(
      find.byKey(const ValueKey('autofillPartPickerEmpty')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('autofillPartPickerOpenPresets')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('autofillPartPickerNoPart')));
    await tester.pumpAndSettle();
    final line = layers().singleWhere(
      (l) => l.type == model.LayerType.autoFillLineart,
    );
    expect(line.partId, isNull);
  });

  testWidgets('a fill layer without line art above can change its part', (
    tester,
  ) async {
    await open(tester);
    final all = presets.presets.where((p) => p.parts.isNotEmpty).toList();
    final first = all.first.parts.first;
    final second = all.last.parts.last;
    await openAddSheet(tester, l10n.layerPanelMenuAutofillLayer);
    await pick(tester, first);
    final fill = layers().singleWhere(
      (l) => l.type == model.LayerType.autoFill,
    );
    await tester.tap(find.byKey(ValueKey('canvasLayerMenu_${fill.id}')));
    await tester.pumpAndSettle();
    final assign = find.byKey(const ValueKey('layerOptionsPartAssign'));
    await tester.scrollUntilVisible(
      assign,
      200,
      scrollable: find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    await tester.tap(assign);
    await tester.pumpAndSettle();
    await pick(tester, second);
    final changed = layers().singleWhere((l) => l.id == fill.id);
    expect(changed.partId, second.id);
    expect(
      changed.name,
      l10n.layerPanelAutofillFillLayerName(second.displayName(l10n)),
    );
  });
}
