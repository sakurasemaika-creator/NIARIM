// カスタム散らし改良（2026-12-14）：移動などのON/OFF、共有カード往復で
// 全く同じ状態（名前・色・画像・全パラメータ）、保存して一覧に並ぶ流れ。
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/filter_engine.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/custom_scatter_settings.dart';
import 'package:niarim/models/effect_filter_instance.dart';
import 'package:niarim/screens/timeline/widgets/custom_scatter_params.dart';
import 'package:niarim/services/custom_scatter_preset_service.dart';
import 'package:niarim/services/shared_asset_card_codec.dart';
import 'package:niarim/services/shared_asset_card_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List _blank(int w, int h) {
  final data = Uint8List(w * h * 4);
  for (var i = 0; i < data.length; i += 4) {
    data[i] = 40;
    data[i + 1] = 60;
    data[i + 2] = 90;
    data[i + 3] = 255;
  }
  return data;
}

Uint8List _apply(CustomScatterSettings s, int frame) =>
    FilterEngine().applyEffectFilters(_blank(320, 240), 320, 240, [
      EffectFilterInstance(
        id: 'scatter-1',
        type: EffectFilterType.customScatter,
        startFrame: 0,
        endFrame: 99,
        fadeColor: Color(s.colorArgb),
        scatter: s,
      ),
    ], frame);

/// Every parameter set away from its default, every toggle off.
const _full = CustomScatterSettings(
  density: 37,
  speed: 73,
  randomness: 61,
  twinkle: 44,
  twinkleSpeed: 82,
  sway: 57,
  direction: -123,
  size: 19,
  sizeVariation: 33,
  rotation: 71,
  rotationSpeed: -48,
  opacity: 86,
  areaWidth: 140,
  areaHeight: 65,
  areaCenterX: 31,
  areaCenterY: 78,
  lifetime: 123,
  gravity: -35,
  wind: 52,
  hueShift: 67,
  colorVariation: 29,
  flipRandom: 1,
  blendAdd: 1,
  seed: 9,
  imageBase64: 'aGVsbG8=',
  colorArgb: 0xFF3366CC,
  moveEnabled: 0,
  randomnessEnabled: 0,
  swayEnabled: 0,
  twinkleEnabled: 0,
  rotationEnabled: 0,
  sizeVariationEnabled: 0,
  areaEnabled: 0,
  lifetimeEnabled: 0,
  gravityEnabled: 0,
  windEnabled: 0,
  hueEnabled: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every value survives a JSON round trip exactly', () {
    final restored = CustomScatterSettings.fromJson(
      jsonDecode(jsonEncode(_full.toJson())) as Map<String, dynamic>,
    );
    expect(restored, _full);
    expect(restored.toJson(), _full.toJson());
  });

  test('settings saved before the toggles read as all on', () {
    final old = CustomScatterSettings.fromJson({
      'density': 10,
      'speed': 40,
      'direction': -90,
    });
    expect(old.moveOn, isTrue);
    expect(old.twinkleOn, isTrue);
    expect(old.colorArgb, 0xFFFFC94A);
  });

  test('move off stays in place; sway and twinkle still work', () {
    const still = CustomScatterSettings(
      speed: 100,
      direction: 0,
      randomness: 0,
      sway: 0,
      twinkle: 0,
      rotationSpeed: 0,
      sizeVariation: 0,
      moveEnabled: 0,
      gravity: 100,
      wind: 100,
    );
    // No travel, no gravity/wind drag: frame 0 and frame 40 identical.
    expect(_apply(still, 40), _apply(still, 0));
    // The same settings with move on do travel.
    expect(_apply(still.copyWith(moveEnabled: 1), 40), isNot(_apply(still, 0)));
    // Sway in place changes the picture between frames.
    expect(_apply(still.copyWith(sway: 100), 13), isNot(_apply(still, 13)));
    // Twinkle in place changes it too.
    expect(
      _apply(still.copyWith(twinkle: 100, twinkleSpeed: 100), 13),
      isNot(_apply(still, 13)),
    );
  });

  test('each toggle off draws as if its value were neutral', () {
    const base = CustomScatterSettings();
    expect(
      _apply(base.copyWith(twinkleEnabled: 0), 17),
      _apply(base.copyWith(twinkle: 0), 17),
    );
    expect(
      _apply(base.copyWith(swayEnabled: 0), 17),
      _apply(base.copyWith(sway: 0), 17),
    );
    expect(
      _apply(base.copyWith(randomnessEnabled: 0), 17),
      _apply(base.copyWith(randomness: 0), 17),
    );
    expect(
      _apply(base.copyWith(rotationEnabled: 0), 17),
      _apply(base.copyWith(rotationSpeed: 0), 17),
    );
    expect(
      _apply(base.copyWith(sizeVariationEnabled: 0), 17),
      _apply(base.copyWith(sizeVariation: 0), 17),
    );
    expect(
      _apply(base.copyWith(gravity: 90, gravityEnabled: 0), 17),
      _apply(base, 17),
    );
    expect(
      _apply(base.copyWith(wind: 90, windEnabled: 0), 17),
      _apply(base, 17),
    );
    expect(
      _apply(base.copyWith(hueShift: 90, hueEnabled: 0), 17),
      _apply(base, 17),
    );
    expect(
      _apply(base.copyWith(lifetime: 30, lifetimeEnabled: 0), 17),
      _apply(base, 17),
    );
    expect(
      _apply(base.copyWith(areaWidth: 20, areaHeight: 20, areaEnabled: 0), 17),
      _apply(base, 17),
    );
    // The slider values themselves are kept while off.
    expect(base.copyWith(twinkleEnabled: 0).twinkle, base.twinkle);
  });

  test('a share card round trip restores name and every value', () {
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
    );
    final payload = utf8.encode(
      jsonEncode({'name': '赤丸テスト', 'settings': _full.toJson()}),
    );
    final archive = Archive()
      ..addFile(ArchiveFile('data.json', payload.length, payload));
    final card = SharedAssetCardCodec.embed(
      png: png,
      kind: CustomScatterPresetService.shareCardKind,
      name: '赤丸テスト',
      data: Uint8List.fromList(ZipEncoder().encode(archive)!),
    );
    final (raw, _) = SharedAssetCardService.decodeSettingsCard(
      card,
      kind: CustomScatterPresetService.shareCardKind,
    );
    final preset = CustomScatterPreset.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    expect(preset.name, '赤丸テスト');
    expect(preset.settings, _full);
  });

  test('saved entries rename, duplicate by save, and delete', () async {
    SharedPreferences.setMockInitialValues({});
    await CustomScatterPresetService.save('一つ目', _full);
    await CustomScatterPresetService.save('二つ目', const CustomScatterSettings());
    await CustomScatterPresetService.rename('一つ目', '改名後');
    var loaded = await CustomScatterPresetService.load();
    expect(loaded.map((p) => p.name), ['改名後', '二つ目']);
    expect(loaded.first.settings, _full);
    await CustomScatterPresetService.delete('二つ目');
    loaded = await CustomScatterPresetService.load();
    expect(loaded.map((p) => p.name), ['改名後']);
  });

  testWidgets('params show the move switch and report toggling it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    CustomScatterSettings? changed;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: CustomScatterParams(
              settings: const CustomScatterSettings(),
              onChanged: (s) => changed = s,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('移動する'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('scatterMoveSwitch')));
    await tester.pump();
    expect(changed?.moveEnabled, 0);
    expect(changed?.speed, const CustomScatterSettings().speed);
  });

  testWidgets('applying asks to save, a name is required, then applies', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    String? appliedName;
    CustomScatterSettings? applied;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => CustomScatterEditorDialog(
                  initialSettings: const CustomScatterSettings(density: 5),
                  onApply: (name, settings) async {
                    appliedName = name;
                    applied = settings;
                  },
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scatterEditorApply')));
    await tester.pumpAndSettle();
    expect(find.text('このカスタム内容を保存しますか？'), findsOneWidget);
    // Empty name cannot be confirmed.
    final confirm = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '保存して適用'),
    );
    expect(confirm.onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, '私の散らし');
    await tester.pump();
    await tester.tap(find.text('保存して適用'));
    await tester.pumpAndSettle();
    expect(appliedName, '私の散らし');
    expect(applied?.density, 5);
    // Persisting the saved entry is covered by the service test above
    // and by operating the real app; here the apply contract is checked.
  });
}
