import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/tile_manager.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/smart_autofill.dart';
import 'package:niarim/screens/timeline/widgets/smart_autofill_dialog.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePathProvider extends PathProviderPlatform {
  final String path;
  _FakePathProvider(this.path);
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

void main() {
  testWidgets(
    'smart autofill dialog shows the division and returns the guide',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      PathProviderPlatform.instance = _FakePathProvider(
        '/tmp/niarim_smart_capture',
      );
      final ps = ProjectService();
      final presets = AutofillPresetService();
      late String projectId;
      late String sceneId;
      await tester.runAsync(() async {
        await presets.init();
        await presets.addPreset(
          const AutofillPreset(
            id: 'capture-preset',
            name: 'キャラクター',
            parts: [
              AutofillPart(id: 'cap-hair', name: '髪', color: 0xFF7A4FA3),
              AutofillPart(id: 'cap-skin', name: '肌', color: 0xFFFFD9B0),
              AutofillPart(id: 'cap-cloth', name: '服', color: 0xFF3E7CB1),
            ],
          ),
        );
        final project = await ps.createProject(
          name: 'capture',
          fps: 12,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: 240,
          exportHeight: 240,
        );
        projectId = project.id;
        sceneId = ps.scenesOf(projectId).single.id;
        final layer = ps.addLayer(
          projectId: projectId,
          sceneId: sceneId,
          frameIndex: 0,
          type: LayerType.normal,
          name: '線画',
        );
        final pixels = Uint8List(240 * 240 * 4);
        void black(double x, double y) {
          for (var dy = -1; dy <= 1; dy++) {
            for (var dx = -1; dx <= 1; dx++) {
              final px = x.round() + dx;
              final py = y.round() + dy;
              if (px < 0 || px >= 240 || py < 0 || py >= 240) continue;
              pixels[(py * 240 + px) * 4 + 3] = 255;
            }
          }
        }

        // Hair outline, face outline, fringe once, shoulders/clothes.
        for (var a = math.pi; a < math.pi * 2; a += 0.005) {
          black(120 + math.cos(a) * 78, 104 + math.sin(a) * 78);
        }
        for (var y = 104; y <= 168; y++) {
          black(42, y.toDouble());
          black(198, y.toDouble());
        }
        for (var x = 42; x <= 198; x++) {
          black(x.toDouble(), 168);
        }
        for (var a = 0.0; a < math.pi; a += 0.005) {
          black(120 + math.cos(a) * 52, 118 + math.sin(a) * 52);
        }
        for (var y = 92; y <= 118; y++) {
          black(68, y.toDouble());
          black(172, y.toDouble());
        }
        for (var x = 68; x <= 104; x++) {
          black(x.toDouble(), 92 + (x - 68) * 0.35);
        }
        for (var x = 104; x <= 140; x++) {
          black(x.toDouble(), 104.6 - (x - 104) * 0.35);
        }
        for (var x = 140; x <= 172; x++) {
          black(x.toDouble(), 92 + (x - 140) * 0.35);
        }
        for (var a = 0.0; a < math.pi; a += 0.005) {
          black(120 + math.cos(a) * 86, 168 + math.sin(a) * 58);
        }
        ps
            .tileManagerOf(projectId)
            .replaceLayerPixels(frameLayerKey(sceneId, 0, layer.id), pixels);
        ps.setSmartAutofillGuide(
          projectId,
          SmartAutofillGuide(
            referenceLayerIds: [layer.id],
            partIds: const ['cap-hair', 'cap-skin', 'cap-cloth'],
            anchors: [
              SmartAutofillAnchor(
                sceneId: sceneId,
                frameIndex: 0,
                strokes: const [
                  SmartAutofillStroke(
                    partId: 'cap-hair',
                    points: [0.42, 0.24, 0.5, 0.24],
                  ),
                  SmartAutofillStroke(
                    partId: 'cap-skin',
                    points: [0.46, 0.56, 0.54, 0.56],
                  ),
                  SmartAutofillStroke(
                    partId: 'cap-cloth',
                    points: [0.46, 0.86, 0.54, 0.86],
                  ),
                ],
              ),
            ],
          ),
        );
      });

      Future<SmartAutofillGuide? Function()> openDialog(Size size) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        SmartAutofillGuide? guide;
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ProjectService>.value(value: ps),
              ChangeNotifierProvider<AutofillPresetService>.value(
                value: presets,
              ),
            ],
            child: MaterialApp(
              locale: const Locale('ja'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Center(
                  child: Builder(
                    builder: (context) => TextButton(
                      onPressed: () async {
                        guide = await showDialog<SmartAutofillGuide>(
                          context: context,
                          builder: (_) => SmartAutofillDialog(
                            projectId: projectId,
                            sceneId: sceneId,
                            frameIndex: 0,
                          ),
                        );
                      },
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        // Let the boundary composite and preview isolate finish.
        for (var i = 0; i < 30; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump();
        }
        expect(
          find.byKey(const ValueKey('smartAutofillCanvas')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('smartAutofillPart-cap-hair')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        return () => guide;
      }

      // Phone layout opens without overflow, then cancels.
      await openDialog(const Size(390, 844));
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();

      // PC layout returns the guide with the seeded parts.
      final guideOf = await openDialog(const Size(1280, 900));
      await tester.tap(find.byKey(const ValueKey('smartAutofillRun')));
      await tester.pumpAndSettle();
      final guide = guideOf();
      expect(guide, isNotNull);
      expect(guide!.partIds, ['cap-hair', 'cap-skin', 'cap-cloth']);
      expect(guide.anchors.single.strokes.length, 3);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    },
  );
}
