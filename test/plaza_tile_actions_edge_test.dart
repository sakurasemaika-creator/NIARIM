import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/collection_action_controls.dart';
import 'package:niarim/widgets/collection_tile_layout.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

/// 作品広場のタイル下部の丸ボタン（ブックマーク・おすすめ・三点メニュー）が
/// タイルの端で切れないこと。小表示の狭いタイル（幅360pxの3列で約109px）
/// では、以前はボタン列がタイル幅いっぱいに広がり、両端の丸が端に張り付いて
/// 外側の輪がカードの切り取りで欠けた（2026-12-12実機スクショ）。
/// 小・中・大 × 横画面作品/縦画面作品 × SP縦・SP横・PC幅で、丸が端から
/// 4px以上離れ、押せる所がカードの中に収まることを確かめ、キャプチャも残す。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('plaza tile action circles never touch the tile edge', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeService();
    await theme.init();
    addTearDown(theme.dispose);
    final community = CommunityService();
    await community.contentFiltersReady;
    addTearDown(community.dispose);
    await loadAppFonts(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    CommunityWork work(int i, {required bool isShort}) => CommunityWork(
      id: 'w$i',
      title: 'NIARIM OAuth demo $i',
      authorId: 'artist',
      authorName: 'NIARIM テスト',
      likeCount: 0,
      bookmarkCount: 1,
      postedAt: DateTime.utc(2026, 12, 11, 23, 24),
      durationSeconds: 12,
      thumbnailColorIndex: i,
      isShort: isShort,
    );

    final boundaryKey = GlobalKey();
    Future<void> capture(String name) async {
      final boundary =
          boundaryKey.currentContext!.findRenderObject()
              as RenderRepaintBoundary;
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return data!.buffer.asUint8List();
      });
      final directory = Directory('build/plaza-tile-actions-edge')
        ..createSync(recursive: true);
      await tester.runAsync(
        () => File('${directory.path}/$name.png').writeAsBytes(bytes!),
      );
    }

    final problems = <String>[];
    for (final (label, size) in const [
      ('sp_portrait_360', Size(360, 740)),
      ('sp_portrait_412', Size(412, 860)),
      ('sp_landscape_844', Size(844, 390)),
      ('pc_1280', Size(1280, 800)),
    ]) {
      tester.view.physicalSize = size;
      for (final viewSize in CollectionViewSize.values) {
        for (final isShort in [false, true]) {
          await tester.pumpWidget(
            RepaintBoundary(
              key: boundaryKey,
              child: MaterialApp(
                theme: theme.themeData,
                locale: const Locale('ja'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: ChangeNotifierProvider<CommunityService>.value(
                  value: community,
                  child: Scaffold(
                    body: SingleChildScrollView(
                      child: CommunityWorkGrid(
                        works: [
                          for (var i = 0; i < 6; i++) work(i, isShort: isShort),
                        ],
                        bookmarkedIds: const {},
                        onTapWork: (_) {},
                        onToggleBookmark: (_) {},
                        onTapAuthor: (_) {},
                        viewSize: viewSize,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final cell =
              '$label ${viewSize.name} ${isShort ? 'portrait' : 'landscape'}';
          final cards = find.byType(Card).evaluate().toList();
          expect(cards, isNotEmpty, reason: cell);
          for (final card in cards) {
            final cardRect = tester.getRect(find.byWidget(card.widget));
            final frames = find.descendant(
              of: find.byWidget(card.widget),
              matching: find.byType(CollectionActionFrame),
            );
            final rects = [
              for (final e in frames.evaluate())
                tester.getRect(find.byWidget(e.widget)),
            ]..sort((a, b) => a.left.compareTo(b.left));
            if (rects.length != 3) {
              problems.add('$cell: ${rects.length} action circles');
              continue;
            }
            // 丸（外側の輪1pxを含む）は端から4px以上離れる。
            if (rects.first.left - cardRect.left < 4 - 0.01) {
              problems.add(
                '$cell: left circle ${rects.first} touches $cardRect',
              );
            }
            if (cardRect.right - rects.last.right < 4 - 0.01) {
              problems.add(
                '$cell: right circle ${rects.last} touches $cardRect',
              );
            }
            for (var i = 1; i < rects.length; i++) {
              if (rects[i].left - rects[i - 1].right < 4 - 0.01) {
                problems.add('$cell: circles $i too close: $rects');
              }
            }
            // 押せる所は丸の外側の端まで届く（端の1px内側を押して、その丸に
            // 届く）。上下はスマホ4px・PC密度の帯（丸36px・帯40px）2pxまで。
            final verticalReach = label == 'pc_1280' ? 1.0 : 3.0;
            for (final rect in rects) {
              for (final point in [
                Offset(rect.left - 1, rect.center.dy),
                Offset(rect.right + 1, rect.center.dy),
                Offset(rect.center.dx, rect.top - verticalReach),
                Offset(rect.center.dx, rect.bottom + verticalReach),
              ]) {
                if (!cardRect.contains(point)) continue;
                // 画面の外（スクロールで半分隠れた行）は押せないので除く。
                if (!(Offset.zero & size).contains(point)) continue;
                final hit = tester
                    .hitTestOnBinding(point)
                    .path
                    .any(
                      (entry) =>
                          entry.target is RenderObject &&
                          _under(
                            entry.target as RenderObject,
                            frames
                                .evaluate()
                                .firstWhere(
                                  (e) =>
                                      tester.getRect(find.byWidget(e.widget)) ==
                                      rect,
                                )
                                .renderObject!,
                          ),
                    );
                if (!hit) {
                  problems.add('$cell: tap at $point misses circle $rect');
                }
              }
            }
          }
          await capture(
            '${label}_${viewSize.name}_${isShort ? 'portrait' : 'landscape'}',
          );
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}

bool _under(RenderObject target, RenderObject box) {
  RenderObject? node = target;
  while (node != null) {
    if (identical(node, box)) return true;
    node = node.parent;
  }
  return false;
}
