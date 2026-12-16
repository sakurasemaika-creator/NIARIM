import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/l10n/community_plaza_labels.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/models/community_orientation.dart';
import 'package:niarim/screens/community/community_screen.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'community_header_quality_test.dart' as quality;
import 'helpers/load_app_fonts.dart';
import 'package:niarim/widgets/spaced_segmented_button.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  final output = Platform.environment['NIARIM_AUDIT_CAPTURE'];
  final smoke = Platform.environment['NIARIM_AUDIT_SMOKE'] == '1';
  final onlyCase = Platform.environment['NIARIM_AUDIT_CASE'];
  const widths = [
    320,
    360,
    375,
    390,
    430,
    480,
    520,
    559,
    560,
    600,
    640,
    641,
    700,
    759,
    760,
    834,
    900,
    1024,
    1180,
    1280,
    1366,
    1440,
    1600,
    1920,
  ];
  const states = [
    'new',
    'ranking',
    'following',
    'portrait',
    'search',
    'tag-search',
  ];
  for (final state in states) {
    testWidgets(
      'plaza header matrix: $state',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final themes = ThemeService();
        await themes.init();
        final community = CommunityService();
        final preview = CommunityPreviewService();
        await tester.runAsync(() => community.contentFiltersReady);
        // Only the header is under this matrix; synthetic hidden data keeps
        // unrelated cards out of its layout/pixel assertions.
        await tester.runAsync(
          () => community.setMutedWords(
            community.discoverableWorks.map((w) => w.title),
          ),
        );
        addTearDown(themes.dispose);
        addTearDown(community.dispose);
        addTearDown(preview.dispose);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.view.devicePixelRatio = 1;
        await loadAppFonts(tester);
        final boundary = GlobalKey();
        final manifest = <Map<String, Object?>>[];
        final locales = smoke
            ? [const Locale('en'), const Locale('fr')]
            : AppLocalizations.supportedLocales;
        for (final locale in locales) {
          if (onlyCase != null &&
              !onlyCase.startsWith('${locale.toLanguageTag()}/')) {
            continue;
          }
          final cases =
              <({int width, int height, bool pc, double scale, String theme})>[
                for (final pc in [false, true])
                  for (final width in smoke ? [320, 390, 640, 1440] : widths)
                    (
                      width: width,
                      height: pc ? 900 : 844,
                      pc: pc,
                      scale: 1,
                      theme: 'light',
                    ),
                (width: 320, height: 844, pc: false, scale: 2, theme: 'dark'),
                (
                  width: 390,
                  height: 844,
                  pc: false,
                  scale: 1.3,
                  theme: 'white',
                ),
                (width: 640, height: 360, pc: false, scale: 2, theme: 'dark'),
                (width: 1440, height: 900, pc: true, scale: 2, theme: 'dark'),
                (width: 320, height: 900, pc: true, scale: 2, theme: 'white'),
                (width: 390, height: 900, pc: true, scale: 1.3, theme: 'dark'),
                (width: 640, height: 360, pc: true, scale: 2, theme: 'white'),
              ];
          await tester.pumpWidget(const SizedBox.shrink());
          for (final c in cases) {
            final caseId =
                '${locale.toLanguageTag()}/${c.pc ? 'pc' : 'sp'}/${c.width}/${c.theme}/${c.scale}';
            if (onlyCase != null && onlyCase != caseId) continue;
            tester.view.physicalSize = Size(
              c.width.toDouble(),
              c.height.toDouble(),
            );
            themes.previewCurrent(
              c.theme == 'dark'
                  ? AppThemePreset.defaultDark
                  : c.theme == 'white'
                  ? AppThemePreset.defaultLight.copyWith(
                      accentColor: Colors.white,
                      selectionColor: Colors.black,
                    )
                  : AppThemePreset.defaultLight,
            );
            await tester.pumpWidget(
              RepaintBoundary(
                key: boundary,
                child: quality.host(
                  themes,
                  community,
                  preview,
                  locale: locale,
                  scale: c.scale,
                ),
              ),
            );
            await tester.pumpAndSettle();
            final screen = tester.element(find.byType(CommunityScreen));
            await tester.runAsync(
              () => screen.read<SettingsService>().setForcePcMode(c.pc),
            );
            await tester.pumpAndSettle();
            final l10n = AppLocalizations.of(screen)!;
            expect(
              l10n.localeName.replaceAll('_', '-').toLowerCase(),
              locale.toLanguageTag().toLowerCase(),
            );
            if (state == 'search' || state == 'tag-search') {
              tester
                  .widget<TabBar>(find.byType(TabBar))
                  .controller!
                  .animateTo(3);
              await tester.pumpAndSettle();
              expect(
                find.byKey(const Key('communitySearchInput')),
                findsOneWidget,
              );
              if (state == 'tag-search') {
                final toggle = find.byKey(
                  const Key('communitySearchModeToggle'),
                );
                // A low landscape screen scrolls the controls row into view.
                await tester.ensureVisible(toggle);
                await tester.pumpAndSettle();
                await tester.tap(toggle);
                await tester.pumpAndSettle();
              }
            } else if (state == 'portrait') {
              // 横画面・縦画面の切り替えはタブのすぐ下にあり、縦画面の側を
              // 選ぶとそちらが選ばれた状態になる。
              await tester.tap(
                find.byKey(const Key('communityOrientation-portrait')),
              );
              await tester.pumpAndSettle();
              // 縦画面モードは作品を押して開く（メニューに別の項目は無い）。
              await tester.tap(find.byKey(const Key('communitySortButton')));
              await tester.pumpAndSettle();
              expect(
                find.byWidgetPredicate(
                  (w) => w is PopupMenuItem<String> && w.value == 'shorts',
                ),
                findsNothing,
              );
              await tester.tapAt(const Offset(4, 4));
              await tester.pumpAndSettle();
              expect(
                tester
                    .widget<SpacedSegmentedButton<CommunityOrientation>>(
                      find.byKey(const Key('communityOrientationSwitch')),
                    )
                    .selected,
                {CommunityOrientation.portrait},
              );
            } else if (state != 'new') {
              final tab = find.byKey(
                Key('communityTab${state == 'ranking' ? 1 : 2}'),
              );
              await tester.ensureVisible(tab);
              await tester.tap(tab);
              await tester.pumpAndSettle();
            }
            final failures = <String>[];
            expect(
              tester.widget<TabBar>(find.byType(TabBar)).controller!.index,
              state == 'ranking'
                  ? 1
                  : state == 'following'
                  ? 2
                  : state == 'search' || state == 'tag-search'
                  ? 3
                  : 0,
            );
            if (state == 'search' || state == 'tag-search') {
              final toggle = find.byKey(const Key('communitySearchModeToggle'));
              expect(toggle, findsOneWidget);
              expect(find.byType(SpacedSegmentedButton<bool>), findsNothing);
              // 幅540px未満では今の探し方の印だけ（吹き出しと同じく今の
              // 探し方を言う）、それ以上は2つの探し方の名前を並べる。画面の
              // 状態はケースの間で続くので、どちらの探し方の印かは問わない。
              if (c.width < 540) {
                expect(
                  find.descendant(
                    of: toggle,
                    matching: find.byWidgetPredicate(
                      (w) =>
                          w is Icon &&
                          (w.icon == Icons.search ||
                              w.icon == Icons.sell_outlined),
                    ),
                  ),
                  findsOneWidget,
                  reason: '$state/$caseId',
                );
              }
            }
            final bar = find.byType(AppBar);
            final searchRowRect = state == 'ranking'
                ? null
                : tester.getRect(find.byKey(const Key('communitySearchRow')));
            final tabsRect = tester.getRect(find.byType(TabBar));
            if (searchRowRect != null &&
                tabsRect.bottom > searchRowRect.top + .01) {
              failures.add(
                'Page search overlaps fixed tabs: $searchRowRect / $tabsRect',
              );
            }
            if (state != 'search' &&
                state != 'tag-search' &&
                state != 'ranking') {
              expect(searchRowRect, isNotNull);
              final pageSearchRect = searchRowRect!;
              final titleRect = tester.getRect(
                find.descendant(
                  of: bar,
                  matching: find.text(l10n.communityScreenTitle),
                ),
              );
              final notificationRect = tester.getRect(
                find.byTooltip(l10n.communityFollowNotificationsTooltip),
              );
              final filterRect = tester.getRect(
                find.byKey(const Key('communityContentFilterButton')),
              );
              if (titleRect.bottom > tabsRect.top ||
                  notificationRect.bottom > tabsRect.top ||
                  filterRect.top < pageSearchRect.top ||
                  filterRect.bottom > pageSearchRect.bottom) {
                failures.add(
                  'Header rows regressed: $titleRect / '
                  '$notificationRect / $searchRowRect / $filterRect',
                );
              }
            }
            final theme = Theme.of(tester.element(bar));
            final labels = [
              l10n.communityTabNew,
              l10n.communityTabRanking,
              l10n.communityTabFavoriteAuthors,
              CommunityPlazaLabels.of(screen).searchTab,
              l10n.homeTabBookmarked,
            ];
            for (var index = 0; index < labels.length; index++) {
              final tab = find.byKey(Key('communityTab$index'));
              expect(tab, findsOneWidget);
              final tooltip = tester.widget<Tooltip>(
                find.descendant(of: tab, matching: find.byType(Tooltip)),
              );
              expect(tooltip.message, labels[index]);
              expect(tester.getRect(tab).width, greaterThanOrEqualTo(48));
            }
            final title = find.descendant(
              of: bar,
              matching: find.text(l10n.communityScreenTitle),
            );
            final paragraph = tester.renderObject<RenderParagraph>(title);
            expect(paragraph.didExceedMaxLines, isFalse);
            expect(
              paragraph.text.style?.color,
              theme.appBarTheme.foregroundColor,
            );
            // 検索の切り替え（吹き出しは今の探し方）は下でキーで確かめる。
            final tips = state == 'search' || state == 'tag-search'
                ? const <String>[]
                : state == 'ranking'
                ? [
                    l10n.communityFollowNotificationsTooltip,
                    l10n.layerPanelHelpTooltip,
                  ]
                : [
                    l10n.communityFollowNotificationsTooltip,
                    l10n.communitySortLabel,
                    l10n.communityTileSize,
                    l10n.communityContentFilterTitle,
                    l10n.layerPanelHelpTooltip,
                  ];
            for (final tip in tips) {
              final f = find.byTooltip(tip);
              expect(f, findsOneWidget);
              final rect = tester.getRect(f);
              if (rect.width < 47.99 ||
                  rect.height < 47.99 ||
                  rect.left < -.01 ||
                  rect.right > c.width + .01 ||
                  rect.bottom > c.height) {
                failures.add('$tip target $rect');
              }
            }
            if (state == 'search' || state == 'tag-search') {
              // The search-mode switch sits in the controls row under the
              // search field: a 48px target inside the screen that never
              // covers the field. No full-width segmented button.
              final toggle = find.byKey(const Key('communitySearchModeToggle'));
              final bounds = tester.getRect(toggle);
              final textField = tester.getRect(find.byType(TextField).first);
              if (bounds.width < 47.99 ||
                  bounds.height < 47.99 ||
                  bounds.overlaps(textField) ||
                  bounds.left < 0 ||
                  bounds.right > c.width + .01) {
                failures.add(
                  'Compact search switch overflow: $bounds / $textField',
                );
              }
            }
            final selected = tester
                .widget<TabBar>(find.byType(TabBar))
                .controller!
                .index;
            final selectedRect = tester.getRect(
              find.byKey(Key('communityTab$selected')),
            );
            if (selectedRect.left < -.01 ||
                selectedRect.right > c.width + .01) {
              failures.add('selected tab outside viewport $selectedRect');
            }
            expect(tester.takeException(), isNull, reason: '$state/$locale/$c');
            final file =
                '$state-${locale.toLanguageTag()}-${c.pc ? 'pc' : 'sp'}-${c.width}x${c.height}-${c.theme}-${c.scale}.png';
            if (failures.isNotEmpty) {
              await tester.runAsync(() async {
                final image =
                    await (boundary.currentContext!.findRenderObject()!
                            as RenderRepaintBoundary)
                        .toImage(pixelRatio: 1);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                image.dispose();
                final dir = Directory('$output/failures')
                  ..createSync(recursive: true);
                File(
                  '${dir.path}/$file',
                ).writeAsBytesSync(bytes!.buffer.asUint8List());
                File('${dir.path}/$file.json').writeAsStringSync(
                  jsonEncode({'case': caseId, 'failures': failures}),
                );
              });
            }
            expect(failures, isEmpty, reason: '$state/$locale/$c');
            await tester.runAsync(() async {
              final image =
                  await (boundary.currentContext!.findRenderObject()!
                          as RenderRepaintBoundary)
                      .toImage(pixelRatio: 1);
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              image.dispose();
              final directory = Directory('$output/$state')
                ..createSync(recursive: true);
              File(
                '${directory.path}/$file',
              ).writeAsBytesSync(data!.buffer.asUint8List());
              manifest.add({
                'file': file,
                'locale': locale.toLanguageTag(),
                'mode': c.pc ? 'pc' : 'sp',
                'width': c.width,
                'height': c.height,
                'theme': c.theme,
                'scale': c.scale,
                'header_assertions': 'pass',
                'scope': 'header only; hidden synthetic data',
                'color_policy':
                    'configured roles; no automatic contrast correction',
                'readability_assessment':
                    'separate original-image review; user-chosen low contrast permitted',
              });
              File(
                '${directory.path}/manifest.json',
              ).writeAsStringSync(jsonEncode(manifest));
            });
          }
        }
        expect(
          manifest.length,
          onlyCase != null ? 1 : (smoke ? 2 : 7) * ((smoke ? 4 : 24) * 2 + 7),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
      skip: output == null,
      timeout: const Timeout(Duration(minutes: 20)),
    );
  }
}
