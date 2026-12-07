// フィルターの一覧が「お気に入りのみ表示」・検索で全部隠れたときは、
// 「フィルターがありません」と言わず、絞り込みを外す道を出す。
//
// 利用者の動きで見つかった（2026-12-01）：スマホのフィルターの窓のメニューで
// 「お気に入りのみ表示」を入れると、お気に入りが無ければ一覧が空になり
// 「フィルターがありません」と出た（フィルターが消えたように読めた）。
// メニューの項目にも入っている印が無かった。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/layer.dart' as model;
import 'package:niarim/screens/canvas/widgets/filter_panel.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';

void main() {
  testWidgets('favourites only that hides every filter offers to show all', (
    tester,
  ) async {
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    final dir = Directory.systemTemp.createTempSync('niarim_filter_hidden_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (_) async => dir.path);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, null),
    );
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final providers = await tester.runAsync(buildAppProviders);
    Widget app(Widget home) => MultiProvider(
      providers: providers!,
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: home),
      ),
    );
    await tester.pumpWidget(app(const SizedBox()));
    final projects = tester
        .element(find.byType(SizedBox).first)
        .read<ProjectService>();
    final project = (await tester.runAsync(
      () => projects.createProject(
        name: 'filters-hidden',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        exportWidth: 96,
        exportHeight: 60,
      ),
    ))!;
    final sceneId = projects.scenesOf(project.id).first.id;
    final layerId = projects
        .layersOf(project.id, sceneId, 0)
        .firstWhere((layer) => layer.type == model.LayerType.normal)
        .id;
    await tester.pumpWidget(
      app(
        FilterPanel(
          projectId: project.id,
          sceneId: sceneId,
          layerId: layerId,
          frameIndex: 0,
          onClose: () {},
        ),
      ),
    );
    await tester.pump();
    final context = tester.element(find.byType(FilterPanel));
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<FilterService>();
    expect(service.galleryFilters, isNotEmpty);
    expect(service.galleryFilters.where((f) => f.isFavorite), isEmpty);
    final showAll = find.byKey(const ValueKey('filter-list-show-all'));
    expect(showAll, findsNothing);

    // お気に入りのみ：お気に入りが無いので全部隠れる。
    await tester.tap(find.byTooltip(l10n.creativePanelFavoritesOnlyTooltip));
    await tester.pump();
    expect(find.text(l10n.filterEmpty), findsNothing);
    expect(find.text(l10n.filterNoMatch), findsOneWidget);
    expect(showAll, findsOneWidget);

    await tester.tap(showAll);
    await tester.pump();
    expect(find.text(l10n.filterNoMatch), findsNothing);
    expect(showAll, findsNothing);
    expect(find.byIcon(Icons.star_outline), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
