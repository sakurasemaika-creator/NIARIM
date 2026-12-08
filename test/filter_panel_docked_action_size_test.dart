import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/widgets/docked_panel_scope.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() {
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          pathProviderChannel,
          (_) async =>
              '${Directory.systemTemp.path}/niarim_filter_panel_docked_actions',
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
  });

  testWidgets('PC filter cards use 36px favorite and custom export targets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: DockedPanelScope(
              child: FilterPanel(
                projectId: '',
                sceneId: '',
                layerId: null,
                frameIndex: 0,
                onClose: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final panelContext = tester.element(find.byType(FilterPanel));
    final service = panelContext.read<FilterService>();
    final gaussianCard = find.byKey(
      const ValueKey('filter-card-Filter0001'),
    );
    await tester.scrollUntilVisible(
      gaussianCard,
      120,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('filter-tile-grid')),
        matching: find.byType(Scrollable),
      ),
    );
    final favorite = find.byKey(
      const ValueKey('filter-favorite-Filter0001'),
    );
    await tester.ensureVisible(favorite);
    expect(tester.getSize(favorite), const Size(36, 36));

    service.duplicateFilter('Filter0001');
    await tester.pumpAndSettle();
    final custom = service.filters.singleWhere(
      (filter) => !service.isBuiltIn(filter.id),
    );

    final customCard = find.byKey(ValueKey('filter-card-${custom.id}'));
    await tester.scrollUntilVisible(
      customCard,
      120,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('filter-tile-grid')),
        matching: find.byType(Scrollable),
      ),
    );
    final export = find.byKey(ValueKey('filter-export-${custom.id}'));
    await tester.ensureVisible(export);
    expect(tester.getSize(export), const Size(36, 36));
    expect(tester.takeException(), isNull);
  });
}
