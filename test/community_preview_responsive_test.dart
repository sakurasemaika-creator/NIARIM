import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/widgets/community_floating_preview.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/models/app_theme_preset.dart';

import 'helpers/icon_button_color.dart';
import 'helpers/load_app_fonts.dart';

Widget previewHost(
  ThemeService theme,
  CommunityService community,
  CommunityPreviewService preview, {
  Locale locale = const Locale('fr'),
  double scale = 2,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: community),
      ChangeNotifierProvider.value(value: preview),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.themeData,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: Stack(children: [child!, const CommunityFloatingPreview()]),
      ),
      home: const Scaffold(),
    ),
  );
}

void main() {
  testWidgets(
    'narrow preview remains inside viewport with reachable controls',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final theme = ThemeService();
      await theme.init();
      final community = CommunityService();
      final preview = CommunityPreviewService();
      addTearDown(theme.dispose);
      addTearDown(community.dispose);
      addTearDown(preview.dispose);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      preview.show(community.discoverableWorks.first);
      await tester.pumpWidget(previewHost(theme, community, preview));
      await tester.pumpAndSettle();
      final panel = find.byKey(const Key('communityPreviewSurface'));
      final rect = tester.getRect(panel);
      expect(rect.right, lessThanOrEqualTo(320));
      // Just above the plaza's floating buttons (16 + 56 + 16).
      expect(rect.bottom, 844 - 88);
      expect(find.byKey(const Key('communityPreviewPlay')), findsNothing);
      for (final button
          in find
              .descendant(of: panel, matching: find.byType(IconButton))
              .evaluate()) {
        final target = tester.getRect(find.byWidget(button.widget));
        expect(target.width, greaterThanOrEqualTo(48));
        expect(target.height, greaterThanOrEqualTo(48));
        expect(rect.contains(target.center), isTrue);
        expect(target.right, lessThanOrEqualTo(320));
      }
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'preview geometry covers all languages, widths and preset roles',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final theme = ThemeService();
      await theme.init();
      final community = CommunityService();
      final preview = CommunityPreviewService();
      addTearDown(theme.dispose);
      addTearDown(community.dispose);
      addTearDown(preview.dispose);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      await loadAppFonts(tester);
      CommunityYoutubePlayer.debugPlayerBuilder = (_, _, _) =>
          const SizedBox.expand();
      addTearDown(() => CommunityYoutubePlayer.debugPlayerBuilder = null);
      CommunityWork shaped(String id, int width, int height) {
        final work = CommunityWork(
          id: id,
          title: 'Preview $id',
          authorId: 'preview-author',
          authorName: 'Creator',
          viewCount: 0,
          likeCount: 0,
          bookmarkCount: 0,
          postedAt: DateTime.utc(2026),
          durationSeconds: 30,
          thumbnailColorIndex: 0,
          projectCanvasWidth: width,
          projectCanvasHeight: height,
        );
        community.applyServerWork(work);
        return work;
      }

      final landscape = shaped('landscape01', 1920, 1080);
      final portrait = shaped('portrait001', 1080, 1920);
      final square = shaped('square00001', 1080, 1080);
      final boundary = GlobalKey();
      final captureDir = Platform.environment['NIARIM_PREVIEW_CAPTURE_DIR'];
      final failures = <String>[];
      final manifest = <Map<String, Object>>[];
      var cases = 0;
      const widths = <double>[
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
      Future<void> inspect(
        Locale locale,
        Size size,
        double scale,
        double desiredScale,
        AppThemePreset preset, {
        bool capture = false,
        CommunityWork? work,
      }) async {
        tester.view.physicalSize = size;
        theme.previewCurrent(preset);
        final shown = work ?? landscape;
        preview.show(shown);
        preview.updateScale(desiredScale);
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: previewHost(
              theme,
              community,
              preview,
              locale: locale,
              scale: scale,
            ),
          ),
        );
        await tester.pumpAndSettle();
        cases++;
        final tag =
            '${locale.toLanguageTag()}/${size.width}x${size.height}/'
            '$scale/$desiredScale/${shown.projectCanvasWidth}x'
            '${shown.projectCanvasHeight}/${preset.id}';
        final panel = find.byKey(const Key('communityPreviewSurface'));
        final rect = tester.getRect(panel);
        if (rect.left < 0 ||
            rect.right > size.width + .01 ||
            rect.top < 74 ||
            rect.bottom > size.height + .01) {
          failures.add('$tag panel $rect');
        }
        final player = find.byKey(const Key('communityPreviewPlayer'));
        if (player.evaluate().isNotEmpty) {
          final media = tester.getRect(player);
          if (media.width < 200 || media.height < 200) {
            failures.add('$tag small player');
          }
          // The player takes the video's shape wherever the smallest window
          // of that shape fits on the screen.
          final aspect = CommunityPreviewService.aspectOf(shown);
          final smallest = CommunityPreviewService.smallestPlayerFor(aspect);
          if (smallest.width <= size.width &&
              smallest.height + 120 <= size.height &&
              (media.width / media.height - aspect).abs() > .02) {
            failures.add('$tag shape ${media.size} vs $aspect');
          }
          final controls = tester.getRect(
            find.byKey(const Key('communityPreviewControls')),
          );
          // All the controls are on one row above the player, never over it.
          if (controls.bottom > media.top + .01) {
            failures.add('$tag controls overlap player');
          }
        }
        final targets = <Finder>[
          if (find
              .byKey(const Key('communityPreviewPlay'))
              .evaluate()
              .isNotEmpty)
            find.byKey(const Key('communityPreviewPlay')),
          find.byKey(const Key('communityPreviewClose')),
          find.byKey(const Key('communityPreviewDetails')),
          if (player.evaluate().isNotEmpty)
            find.byKey(const Key('communityPreviewResize')),
        ];
        for (final target in targets) {
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          final hit = tester.getRect(target);
          if (hit.width < 48 ||
              hit.height < 48 ||
              hit.left < -.01 ||
              hit.right > size.width + .01 ||
              hit.top < 74 - .01 ||
              hit.bottom > size.height + .01) {
            failures.add('$tag target $hit');
          }
        }
        // Details is words where they fit left of close, else an icon (the
        // words in its tooltip and screen-reader label).
        final detailsText = find.descendant(
          of: find.byKey(const Key('communityPreviewDetails')),
          matching: find.bySubtype<Text>(),
        );
        if (detailsText.evaluate().isNotEmpty) {
          final label = tester.renderObject<RenderParagraph>(detailsText);
          if (label.didExceedMaxLines ||
              label.size.width + .01 <
                  label.getMaxIntrinsicWidth(double.infinity)) {
            failures.add('$tag clipped Details');
          }
        }
        // One row: every control has the same top.
        final rowTop = tester.getRect(
          find.byKey(const Key('communityPreviewControls')),
        );
        for (final target in targets) {
          final hit = tester.getRect(target);
          if (hit.top < rowTop.top - .01 || hit.bottom > rowTop.bottom + .01) {
            failures.add('$tag control off the row');
          }
        }
        // The drag handle keeps room on both sides between resize (or the
        // left edge) and Details.
        final handle = tester.getRect(
          find.byKey(const Key('communityPreviewGripBar')),
        );
        final detailsHit = tester.getRect(
          find.byKey(const Key('communityPreviewDetails')),
        );
        final handleStart = player.evaluate().isNotEmpty
            ? tester
                  .getRect(find.byKey(const Key('communityPreviewResize')))
                  .right
            : rowTop.left;
        if (handle.width < 24 - .01 ||
            handle.left - handleStart < 8 - .01 ||
            detailsHit.left - handle.right < 8 - .01) {
          failures.add('$tag handle crowded $handle $detailsHit');
        }
        // 所有者の依頼（2026-12-04）：「ドラッグハンドルの位置は変えず左右中央の
        // ままにしてください」。The handle is in the middle of the window
        // wherever a 24px handle fits there with 8px on both sides.
        // Details and close never touch (a small-screen mis-tap guard).
        final closeHit = tester.getRect(
          find.byKey(const Key('communityPreviewClose')),
        );
        if (closeHit.left - detailsHit.right < 8 - .01) {
          failures.add('$tag details touches close $detailsHit $closeHit');
        }
        final half = rowTop.width / 2;
        final fitsCentred =
            half - (handleStart - rowTop.left) - 8 >= 12 - .01 &&
            half - (rowTop.right - detailsHit.left) - 8 >= 12 - .01;
        // Every control keeps its own 48 × 48 without overlapping another.
        for (final (i, a) in targets.indexed) {
          for (final b in targets.skip(i + 1)) {
            final ra = tester.getRect(a);
            final rb = tester.getRect(b);
            if (ra.intersect(rb).width > .01 && ra.intersect(rb).height > .01) {
              failures.add('$tag targets overlap $ra $rb');
            }
          }
        }
        if (fitsCentred && (handle.center.dx - rowTop.center.dx).abs() > .5) {
          failures.add('$tag handle off centre $handle $rowTop');
        }
        final bar = tester.widget<Container>(
          find.byKey(const Key('communityPreviewControls')),
        );
        if (bar.color != preset.menuBgColor) {
          failures.add('$tag wrong menu background');
        }
        for (final button in tester.widgetList<IconButton>(
          find.descendant(of: panel, matching: find.byType(IconButton)),
        )) {
          if (iconButtonColor(button) != preset.menuTextColor) {
            failures.add('$tag wrong menu foreground');
          }
        }
        final exception = tester.takeException();
        if (exception != null) failures.add('$tag $exception');
        if (capture && captureDir != null) {
          final name =
              '${locale.toLanguageTag()}-${size.width.toInt()}x'
              '${size.height.toInt()}-$scale-$desiredScale-${preset.id}.png';
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage(pixelRatio: 1);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final file = File('$captureDir/$name');
            await file.parent.create(recursive: true);
            await file.writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
          manifest.add({
            'file': name,
            'condition': tag,
            'player': player.evaluate().isNotEmpty,
          });
        }
      }

      for (final locale in AppLocalizations.supportedLocales) {
        for (final preset in [
          AppThemePreset.defaultLight,
          AppThemePreset.defaultDark,
        ]) {
          for (final width in widths) {
            for (final scale in [1.0, 2.0]) {
              for (final desired in [1.0, 1.4, 3.2]) {
                await inspect(
                  locale,
                  Size(width, 844),
                  scale,
                  desired,
                  preset,
                  capture:
                      preset == AppThemePreset.defaultDark &&
                      scale == 2 &&
                      ((width == 320 && desired == 1) ||
                          (locale.languageCode == 'fr' && desired == 3.2)),
                );
              }
            }
          }
        }
        for (final size in [
          const Size(640, 220),
          const Size(640, 360),
          const Size(320, 280),
          const Size(180, 844),
          const Size(400, 160),
        ]) {
          await inspect(
            locale,
            size,
            2,
            1,
            AppThemePreset.defaultDark,
            capture: true,
          );
        }
        for (final preset in theme.presets) {
          await inspect(locale, const Size(320, 844), 2, 1, preset);
        }
        // A vertical and a square video take their own shape.
        for (final shaped in [portrait, square]) {
          for (final width in widths) {
            for (final desired in [1.0, 1.4, 3.2]) {
              await inspect(
                locale,
                Size(width, 844),
                1,
                desired,
                AppThemePreset.defaultLight,
                work: shaped,
              );
            }
          }
        }
      }
      if (captureDir != null) {
        await tester.runAsync(
          () => File('$captureDir/manifest.json').writeAsString(
            jsonEncode({
              'cases': cases,
              'captures': manifest,
              'failures': failures,
            }),
          ),
        );
      }
      // ignore: avoid_print
      print(
        'Preview matrix: $cases cases, ${manifest.length} captures, '
        '${failures.length} failures',
      );
      expect(failures, isEmpty);
    },
  );

  // 所有者の依頼（2026-12-02）：「フローティングプレビューって位置動かすドラッグ
  // ハンドルないんですか？それ付けることで今のまま重なってても動かせるように」。
  // 上辺のつまみ（プレーヤーの外）をつかんで動かすと、プレビューが動く。
  // 所有者の依頼（2026-12-04）：「詳細へ、という文字ではなくまん丸のボタンで
  // インフォメーションアイコンみたいなのつけたほうが操作しやすくないですか？
  // x1なら文字のほうがわかりやすくていいんですけどx2になると窮屈」。Words at
  // the ordinary text size; with large text Details is a round "i" button and
  // the row stays 48px.
  testWidgets('large text turns Details into a round info button', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeService();
    await theme.init();
    final community = CommunityService();
    final preview = CommunityPreviewService();
    addTearDown(theme.dispose);
    addTearDown(community.dispose);
    addTearDown(preview.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    preview.show(community.discoverableWorks.first);
    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(
        previewHost(
          theme,
          community,
          preview,
          locale: const Locale('ja'),
          scale: scale,
        ),
      );
      await tester.pumpAndSettle();
      final details = find.byKey(const Key('communityPreviewDetails'));
      final row = tester.getRect(
        find.byKey(const Key('communityPreviewControls')),
      );
      expect(row.height, 48, reason: 'x$scale');
      final words = find.descendant(of: details, matching: find.text('詳細へ'));
      final outline = tester.getRect(
        find.descendant(of: details, matching: find.byType(Material)).first,
      );
      final hit = tester.getRect(details);
      expect(hit.width, greaterThanOrEqualTo(48));
      expect(hit.height, greaterThanOrEqualTo(48));
      if (scale == 1) {
        expect(words, findsOneWidget);
      } else {
        expect(words, findsNothing);
        expect(
          tester
              .widget<Material>(
                find
                    .descendant(of: details, matching: find.byType(Material))
                    .first,
              )
              .shape,
          isA<CircleBorder>(),
        );
        expect(outline.width, closeTo(outline.height, .01));
        expect(outline.width, lessThan(48));
        expect(find.bySemanticsLabel('詳細へ'), findsWidgets);
        expect(
          find.ancestor(of: details, matching: find.byType(Tooltip)),
          findsOneWidget,
        );
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the grip along the top edge moves the preview', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeService();
    await theme.init();
    final community = CommunityService();
    final preview = CommunityPreviewService();
    addTearDown(theme.dispose);
    addTearDown(community.dispose);
    addTearDown(preview.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    preview.show(community.discoverableWorks.first);
    await tester.pumpWidget(
      previewHost(
        theme,
        community,
        preview,
        locale: const Locale('ja'),
        scale: 1,
      ),
    );
    await tester.pumpAndSettle();
    final panel = find.byKey(const Key('communityPreviewSurface'));
    final grip = find.byKey(const Key('communityPreviewGrip'));
    expect(grip, findsOneWidget);
    final before = tester.getRect(panel);
    final gripRect = tester.getRect(grip);
    // The grip is the row along the top of the preview, above the player,
    // holding close, Details and resize on one line.
    expect(gripRect.top, before.top);
    expect(gripRect.width, before.width);
    for (final key in [
      'communityPreviewClose',
      'communityPreviewDetails',
      'communityPreviewResize',
    ]) {
      final control = tester.getRect(find.byKey(Key(key)));
      expect(control.top, greaterThanOrEqualTo(gripRect.top));
      expect(control.bottom, lessThanOrEqualTo(gripRect.bottom));
    }
    // 所有者の依頼（2026-12-02）：「閉じると大きさを入れ替えて…」
    // （集中モードの窓と同じ並び）。大きさは左端、閉じるは右端で、行は
    // 1行（48px）のまま。所有者の依頼（2026-12-04）：「スマホだと画面が小さく
    // 操作難しいと思うので、詳細へボタンをリサイズの右か閉じるの左に移動
    // しましょう。…集中モードとかだとボタンって右か左どっちにおいてます？
    // それに合わせてほしい」。集中モードの窓は窓の操作（大きさ・たたむ）を
    // 左、中身の操作（メニュー）を閉じるの左に置くので、「詳細へ」は閉じるの
    // 左。所有者の依頼（2026-12-04）：「ドラッグハンドルの位置は変えず左右
    // 中央のままにしてください」。つまみは窓の左右の真ん中。
    expect(gripRect.height, 48);
    final resizeRect = tester.getRect(
      find.byKey(const Key('communityPreviewResize')),
    );
    final closeRect = tester.getRect(
      find.byKey(const Key('communityPreviewClose')),
    );
    expect(resizeRect.left, before.left);
    expect(closeRect.right, before.right);
    final bar = tester.getRect(
      find.byKey(const Key('communityPreviewGripBar')),
    );
    final details = find.byKey(const Key('communityPreviewDetails'));
    final hit = tester.getRect(details);
    // 所有者の依頼（2026-12-04）：「小さな画面でも誤操作が極力なくなるつくりを
    // 心がけてください」。「詳細へ」と閉じるの間に8px空ける。
    expect(hit.right, closeTo(closeRect.left - 8, .5));
    expect(hit.height, greaterThanOrEqualTo(48));
    expect(hit.width, greaterThanOrEqualTo(48));
    expect(bar.center.dx, closeTo(before.center.dx, .5));
    expect(bar.left - resizeRect.right, greaterThanOrEqualTo(8));
    expect(hit.left - bar.right, greaterThanOrEqualTo(8));
    expect(bar.center.dy, closeTo(gripRect.center.dy, .5));
    final detailsWords = tester.getRect(
      find.descendant(of: details, matching: find.text('詳細へ')),
    );
    // 所有者の依頼（2026-12-04）：「「詳細へ」がボタンに見えないのでこの
    // まわりを楕円か角丸の四角で囲んでボタンらしくしましょう」。Details is
    // outlined (the theme's rounded button shape), level with resize and
    // close; pressing still has 48 × 48.
    final detailsButton = tester.widget<OutlinedButton>(details);
    final side = detailsButton.style!.side!.resolve(<WidgetState>{})!;
    expect(side.width, greaterThan(0));
    expect(side.color.a, 1);
    final outlineMaterial = find
        .descendant(of: details, matching: find.byType(Material))
        .first;
    final outline = tester.getRect(outlineMaterial);
    expect(outline.height, lessThan(48));
    expect(outline.contains(detailsWords.center), isTrue);
    expect(outline.center.dy, closeTo(closeRect.center.dy, .5));
    expect(outline.center.dy, closeTo(resizeRect.center.dy, .5));
    final shape = tester.widget<Material>(outlineMaterial).shape;
    expect(shape, isA<OutlinedBorder>());
    expect(
      shape,
      isNot(
        isA<RoundedRectangleBorder>().having(
          (border) => border.borderRadius,
          'radius',
          BorderRadius.zero,
        ),
      ),
    );
    // Pressing the handle without moving does not open Details.
    await tester.tapAt(bar.center);
    await tester.pumpAndSettle();
    expect(preview.work, isNotNull);
    // Bookmarks and reposts are not shown in the preview.
    expect(
      find.descendant(of: panel, matching: find.byIcon(Icons.repeat)),
      findsNothing,
    );
    final player = find.byKey(const Key('communityPreviewPlayer'));
    if (player.evaluate().isNotEmpty) {
      expect(gripRect.bottom, lessThanOrEqualTo(tester.getRect(player).top));
    }
    // 所有者の依頼（2026-12-02）：「フローティングプレビューは画面内右下に…
    // 一番下ではなく投稿ボタンに被らない程度に少しだけ上にずらして」。
    // 右下で、作品広場の浮かぶボタン（下から16px＋56px）の16px上。
    expect(before.right, 412 - 16);
    expect(before.bottom, 915 - 88);
    // 「再生停止ボタンって要るんですか？YouTubeから動画埋め込んでたらそこで
    // できるんじゃないんですか？」：再生と一時停止はYouTubeのプレーヤーの
    // 操作で行い、上の行には置かない。
    expect(find.byKey(const Key('communityPreviewPlay')), findsNothing);
    await tester.drag(grip, const Offset(-30, -300));
    await tester.pumpAndSettle();
    final after = tester.getRect(panel);
    expect(after.top, lessThan(before.top - 200));
    expect(after.left, lessThan(before.left));
    expect(after.right, lessThanOrEqualTo(412));
    expect(tester.takeException(), isNull);
  });

  testWidgets('preview keyboard, resize and drag use current visible bounds', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeService();
    await theme.init();
    final community = CommunityService();
    final preview = CommunityPreviewService();
    final video = CommunityWork(
      id: 'abcdefghijk',
      title: 'Preview video',
      authorId: 'preview-author',
      authorName: 'Creator',
      viewCount: 0,
      likeCount: 0,
      bookmarkCount: 0,
      postedAt: DateTime.utc(2026),
      durationSeconds: 30,
      thumbnailColorIndex: 0,
      projectCanvasWidth: 1080,
      projectCanvasHeight: 1920,
    );
    community.applyServerWork(video);
    CommunityYoutubePlayer.debugPlayerBuilder = (_, _, _) =>
        const SizedBox.expand();
    addTearDown(() => CommunityYoutubePlayer.debugPlayerBuilder = null);
    addTearDown(theme.dispose);
    addTearDown(community.dispose);
    addTearDown(preview.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    preview.updateScale(1.8);
    preview.updatePosition(const Offset(1100, 600));
    await tester.pumpWidget(previewHost(theme, community, preview, scale: 1));
    await tester.pumpAndSettle();
    // Open from an already mounted route, as the card action does in the app.
    preview.show(video);
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Community preview details',
      reason: 'opening must focus the preview',
    );
    tester.view.physicalSize = const Size(320, 844);
    await tester.pumpAndSettle();
    expect(
      preview.scale,
      1.8,
      reason: 'temporary resize must retain the desired size',
    );
    final resize = find.byKey(const Key('communityPreviewResize'));
    final surface = find.byKey(const Key('communityPreviewSurface'));
    final beforeResize = tester.getRect(surface);
    // The resize control is at the top-left, as in the focus window: drag
    // right (or down) to shrink, left (or up) to grow; the bottom-right
    // corner stays.
    await tester.drag(resize, const Offset(60, 0));
    await tester.pumpAndSettle();
    final afterResize = tester.getRect(surface);
    expect(afterResize.width, lessThan(320));
    expect(afterResize.width, greaterThanOrEqualTo(200));
    // The vertical video keeps its 9:16 shape.
    final shrunk = tester.getRect(
      find.byKey(const Key('communityPreviewPlayer')),
    );
    expect(shrunk.width / shrunk.height, closeTo(9 / 16, .01));
    expect(afterResize.right, closeTo(beforeResize.right, .01));
    expect(afterResize.bottom, closeTo(beforeResize.bottom, .01));
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Community preview resize',
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(tester.getRect(surface).width, 200);
    expect(preview.scale, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(tester.getRect(surface).width, 320);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    final panel = find.byKey(const Key('communityPreviewSurface'));
    final before = tester.getRect(panel);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(tester.getRect(panel).left, before.left - 16);
    for (final size in [
      const Size(320, 280),
      const Size(320, 844),
      const Size(320, 280),
      const Size(320, 844),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'Community preview details',
      );
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(preview.work, isNull);
    preview.show(video);
    await tester.pumpAndSettle();
    // Play and pause are the YouTube player's own controls.
    expect(find.byKey(const Key('communityPreviewPlay')), findsNothing);
    final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(
      tester.getCenter(find.byKey(const Key('communityPreviewClose'))),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Fermer'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await mouse.removePointer();
  });
  testWidgets(
    'rapid preview movement and resizing retain every pointer delta',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final theme = ThemeService();
      await theme.init();
      final community = CommunityService();
      final preview = CommunityPreviewService();
      addTearDown(theme.dispose);
      addTearDown(community.dispose);
      addTearDown(preview.dispose);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(640, 900);
      preview.updateScale(1.5);
      preview.updatePosition(const Offset(16, 100));
      await tester.pumpWidget(previewHost(theme, community, preview, scale: 1));
      await tester.pumpAndSettle();
      preview.show(community.discoverableWorks.first);
      await tester.pumpAndSettle();
      final failures = <String>[];
      // Take the preview by its drag handle (the resize control is at the
      // row's left end).
      final drag = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('communityPreviewGripBar'))),
      );
      await drag.moveBy(const Offset(40, 0));
      await tester.pump();
      final position = preview.position!;
      for (var i = 0; i < 20; i++) {
        await drag.moveBy(const Offset(2, 1));
      }
      await drag.up();
      await tester.pumpAndSettle();
      if ((preview.position! - position - const Offset(40, 20)).distance >
          .01) {
        failures.add(
          'lost movement: ${preview.position! - position}, expected40,20',
        );
      }
      final resize = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('communityPreviewResize'))),
      );
      await resize.moveBy(const Offset(40, 0));
      await tester.pump();
      final panel = find.byKey(const Key('communityPreviewSurface'));
      final width = tester.getRect(panel).width;
      for (var i = 0; i < 20; i++) {
        await resize.moveBy(const Offset(2, 0));
      }
      await resize.up();
      await tester.pumpAndSettle();
      // Dragging the top-left resize control to the right shrinks it.
      final shrunk = tester.getRect(panel).width - width;
      if ((shrunk + 40).abs() > .01) {
        failures.add('lost resize: $shrunk, expected-40');
      }
      expect(failures, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
