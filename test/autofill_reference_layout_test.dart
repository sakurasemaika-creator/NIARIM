import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/screens/autofill/autofill_preset_screen.dart';
import 'package:niarim/screens/autofill/reference_image_panel.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';

/// Layout regressions found by capturing the reference-image setup
/// screen: the change/remove buttons ran off narrow and French
/// screens, the fixed-height panel overflowed short landscape
/// screens, many placed parts pushed their labels above the panel,
/// and on a wide monitor the panel stretched across the window.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  late File referenceFile;

  setUpAll(() async {
    referenceFile = File(
      '${Directory.systemTemp.path}/niarim_reference_layout_test.png',
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(25, 25, 50, 50),
      Paint()
        ..color = const Color(0xFF000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    final image = await recorder.endRecording().toImage(100, 100);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await referenceFile.writeAsBytes(png!.buffer.asUint8List());
  });

  List<AutofillPart> parts(int count) => [
    for (var i = 0; i < count; i++)
      AutofillPart(
        id: 'part$i',
        name: 'Part ${i + 1}',
        color: 0xFF336699 + i * 0x010101,
        referenceX: 0.3 + (i % 3) * 0.2,
        referenceY: 0.06 + i * 0.06,
      ),
  ];

  Future<void> openDetail(
    WidgetTester tester, {
    required Size size,
    Locale locale = const Locale('ja'),
    int partCount = 5,
  }) async {
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AutofillPresetScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(AutofillPresetScreen));
    await context.read<AutofillPresetService>().addPreset(
      AutofillPreset(
        id: 'reference-layout-preset',
        name: 'Reference layout',
        referenceImagePath: referenceFile.path,
        parts: parts(partCount),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Reference layout'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reference layout').first);
    await tester.pumpAndSettle();
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump();
    }
  }

  for (final (name, size, locale) in [
    ('narrow ja 320', const Size(320, 740), const Locale('ja')),
    ('fr 360', const Size(360, 760), const Locale('fr')),
    ('landscape ja 844x390', const Size(844, 390), const Locale('ja')),
    ('pc ja 1280', const Size(1280, 900), const Locale('ja')),
  ]) {
    testWidgets('reference setup fits without overflow: $name', (tester) async {
      await openDetail(tester, size: size, locale: locale);
      expect(find.byType(ReferenceImagePanel), findsOneWidget);
      expect(
        find.byKey(const ValueKey('autofill-reference-load')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('autofill-reference-remove')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('many placed parts keep every label inside the panel', (
    tester,
  ) async {
    await openDetail(tester, size: const Size(390, 844), partCount: 14);
    final panel = tester.getRect(find.byType(ReferenceImagePanel));
    for (var i = 0; i < 14; i++) {
      final label = tester.getRect(
        find.byKey(ValueKey('autofill-reference-label-part$i')),
      );
      expect(label.top, greaterThanOrEqualTo(panel.top), reason: 'part$i');
      expect(label.bottom, lessThanOrEqualTo(panel.bottom), reason: 'part$i');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('panel width is capped on a wide monitor', (tester) async {
    await openDetail(tester, size: const Size(1280, 900));
    final panel = tester.getRect(find.byType(ReferenceImagePanel));
    expect(panel.width, lessThanOrEqualTo(640));
    expect(panel.left, lessThan(40));
  });

  testWidgets('colour setting opens near-full-screen with the view controls, '
      'which are not on the settings preview', (tester) async {
    await openDetail(tester, size: const Size(390, 844));
    // The + / − / hand controls moved to the colour-setting page.
    expect(
      find.byKey(const ValueKey('autofill-reference-zoom-in')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('autofill-reference-pan')), findsNothing);
    final openButton = find.byKey(
      const ValueKey('autofill-reference-open-color-screen'),
    );
    expect(openButton, findsOneWidget);
    // A little breathing room between the preview and the button.
    final preview = tester.getRect(find.byType(ReferenceImagePanel));
    expect(
      tester.getRect(openButton).top - preview.bottom,
      greaterThanOrEqualTo(12),
    );
    await tester.ensureVisible(openButton);
    await tester.pumpAndSettle();
    await tester.tap(openButton);
    await tester.pumpAndSettle();
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump();
    }
    final panel = tester.getRect(
      find.byKey(const ValueKey('autofill-reference-color-screen-panel')),
    );
    // Nearly the whole 390x844 screen, below the app bar.
    expect(panel.width, greaterThan(360));
    expect(panel.height, greaterThan(650));
    expect(
      find.byKey(const ValueKey('autofill-reference-zoom-in')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('autofill-reference-zoom-out')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('autofill-reference-pan')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
