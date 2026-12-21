import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'community work detail resize affordance: real Flutter captures',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await loadAppFonts(tester);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final output = Directory('build/community-work-detail-captures')
        ..createSync(recursive: true);

      final cases = [
        (
          locale: const Locale('ja'),
          size: const Size(390, 844),
          scale: 1.0,
          name: 'ja-mobile-default',
        ),
        (
          locale: const Locale('fr'),
          size: const Size(390, 844),
          scale: 2.0,
          name: 'fr-mobile-text-2x',
        ),
        (
          locale: const Locale('zh'),
          size: const Size(320, 844),
          scale: 1.3,
          name: 'zh-narrow-mobile-text-1-3x',
        ),
        (
          locale: const Locale('ja'),
          size: const Size(1280, 900),
          scale: 1.0,
          name: 'ja-desktop',
        ),
      ];

      for (final item in cases) {
        tester.view.physicalSize = item.size;
        final community = CommunityService();
        final work = community.works.first;
        final root = GlobalKey();

        await tester.pumpWidget(
          RepaintBoundary(
            key: root,
            child: MultiProvider(
              providers: [
                ChangeNotifierProvider<CommunityService>.value(
                  value: community,
                ),
                ChangeNotifierProvider(create: (_) => SettingsService()),
                ChangeNotifierProvider(create: (_) => GoogleAuthService()),
              ],
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                locale: item.locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                theme: ThemeService().themeDataFor(item.locale),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(item.scale)),
                  child: child!,
                ),
                home: CommunityWorkDetailScreen(workId: work.id),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final leftColumn = find.byKey(
          const Key('communityWorkDetailLeftColumn'),
        );
        final primaryColumn = find.byKey(
          const Key('communityWorkDetailPrimaryColumn'),
        );
        final secondaryColumn = find.byKey(
          const Key('communityWorkDetailSecondaryColumn'),
        );
        expect(primaryColumn, findsOneWidget, reason: item.name);
        expect(secondaryColumn, findsOneWidget, reason: item.name);
        final primaryRect = tester.getRect(primaryColumn);
        final secondaryRect = tester.getRect(secondaryColumn);
        if (item.size.width >= 1024) {
          // PC: 3カラム。左に作者・ボタン類・設定・通報等、中央に
          // タイトル・動画・制作情報・タグ・概要欄（概要欄が一番下）、
          // 右にコメント欄を置く。中央の動画欄が最も広く、左は細く、
          // 右のコメントは動画を大きくするため少し細めに取る
          // （2026-12-09）。
          expect(leftColumn, findsOneWidget, reason: item.name);
          final leftRect = tester.getRect(leftColumn);
          // 2026-12-21に左160/170px・右300/360pxへ詰めた。
          expect(leftRect.width, inInclusiveRange(160, 180), reason: item.name);
          expect(
            secondaryRect.width,
            inInclusiveRange(300, 370),
            reason: item.name,
          );
          // 左カラムのボタンはブックマーク→リポスト→YouTubeでみるの
          // 順に縦に積む（横並びではない）。
          final l10nJa = lookupAppLocalizations(item.locale);
          final bookmarkIcon = find.descendant(
            of: leftColumn,
            matching: find.byIcon(Icons.bookmark_border),
          );
          final repostIcon = find.descendant(
            of: leftColumn,
            matching: find.byIcon(Icons.repeat),
          );
          // The YouTube button label shortens with the narrow left column;
          // locate it by its always-full-name tooltip instead.
          final youtubeLabel = find.descendant(
            of: leftColumn,
            matching: find.byTooltip(l10nJa.communityWorkDetailViewOnYoutube),
          );
          expect(bookmarkIcon, findsOneWidget, reason: item.name);
          expect(repostIcon, findsOneWidget, reason: item.name);
          expect(youtubeLabel, findsOneWidget, reason: item.name);
          expect(
            tester.getTopLeft(bookmarkIcon).dy,
            lessThan(tester.getTopLeft(repostIcon).dy),
            reason: item.name,
          );
          expect(
            tester.getTopLeft(repostIcon).dy,
            lessThan(tester.getTopLeft(youtubeLabel).dy),
            reason: item.name,
          );
          // 中央カラムの動画の下は制作情報→タグ→概要欄の順。
          final credits = find.descendant(
            of: primaryColumn,
            matching: find.text('${work.projectFrameCount}f'),
          );
          final firstTag = find.descendant(
            of: primaryColumn,
            matching: find.byKey(
              ValueKey('communityDetailTag-${work.tags.first}'),
            ),
          );
          final description = find.descendant(
            of: primaryColumn,
            matching: find.byKey(
              ValueKey('communityWorkDescription-${work.id}'),
            ),
          );
          expect(credits, findsOneWidget, reason: item.name);
          expect(firstTag, findsOneWidget, reason: item.name);
          expect(description, findsOneWidget, reason: item.name);
          expect(
            tester.getTopLeft(credits).dy,
            lessThan(tester.getTopLeft(firstTag).dy),
            reason: item.name,
          );
          expect(
            tester.getTopLeft(firstTag).dy,
            lessThan(tester.getTopLeft(description).dy),
            reason: item.name,
          );
          expect(
            primaryRect.width,
            greaterThan(leftRect.width),
            reason: item.name,
          );
          expect(
            primaryRect.width,
            greaterThan(secondaryRect.width),
            reason: item.name,
          );
          // 1280px幅では中央（動画欄）が650px以上あり、画面幅の
          // 半分近くを動画が占める（2026-12-09に拡大）。
          expect(primaryRect.width, greaterThan(650), reason: item.name);
          expect(leftRect.right, lessThan(primaryRect.left), reason: item.name);
          expect(
            primaryRect.right,
            lessThan(secondaryRect.left),
            reason: item.name,
          );
        } else {
          // スマホ: 左カラムはなく、今までどおり動画・作者・情報欄が
          // 縦に続く。
          expect(leftColumn, findsNothing, reason: item.name);
          expect(
            secondaryRect.top,
            greaterThanOrEqualTo(primaryRect.bottom),
            reason: item.name,
          );
        }

        final l10n = lookupAppLocalizations(item.locale);
        final handle = find.byKey(
          const Key('communityWorkDetailPreviewResizeHandle'),
        );
        expect(handle, findsOneWidget, reason: item.name);
        final target = tester.getSize(handle);
        expect(target.width, greaterThanOrEqualTo(48), reason: item.name);
        expect(target.height, greaterThanOrEqualTo(48), reason: item.name);
        expect(
          find.byTooltip(l10n.communityFloatingPreviewResizeTooltip),
          findsOneWidget,
          reason: item.name,
        );
        expect(handle.hitTestable(), findsOneWidget, reason: item.name);
        expect(tester.takeException(), isNull, reason: item.name);

        await tester.runAsync(() async {
          final render =
              root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await render.toImage(pixelRatio: 1);
          try {
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            await File(
              '${output.path}/${item.name}.png',
            ).writeAsBytes(data!.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        community.dispose();
      }
    },
  );
}
