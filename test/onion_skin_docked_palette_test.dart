import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/onion_skin_settings.dart';
import 'package:niarim/screens/canvas/widgets/onion_skin_panel.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/docked_panel_scope.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/project_storage.dart';

void main() {
  useTemporaryProjectStorage();

  Future<void> openColorDialog(
    WidgetTester tester, {
    required bool docked,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final providers = (await tester.runAsync(buildAppProviders))!;
    final panel = SizedBox(
      width: 280,
      height: 760,
      child: OnionSkinPanel(
        settings: const OnionSkinSettings(
          enabled: true,
          showPrev: true,
          showNext: true,
        ),
        onChanged: (_) {},
        onClose: () {},
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: docked
                  ? DockedPanelScope(child: panel)
                  : panel,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final panelContext = tester.element(find.byType(OnionSkinPanel));
    final label = AppLocalizations.of(panelContext)!.onionSkinColorLabel;
    final row = find.ancestor(
      of: find.text(label).first,
      matching: find.byType(InkWell),
    );
    expect(row, findsWidgets);
    await tester.tap(row.first);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  }

  testWidgets('PC onion colour presets use compact 36px targets', (tester) async {
    await openColorDialog(tester, docked: true);

    final swatches = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is SizedBox && widget.width == 36 && widget.height == 36,
      ),
    );
    expect(swatches, findsNWidgets(8));
    expect(tester.takeException(), isNull);
  });

  testWidgets('floating onion colour presets keep 48px touch targets', (
    tester,
  ) async {
    await openColorDialog(tester, docked: false);

    final swatches = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is SizedBox && widget.width == 48 && widget.height == 48,
      ),
    );
    expect(swatches, findsNWidgets(8));
    expect(tester.takeException(), isNull);
  });
}
