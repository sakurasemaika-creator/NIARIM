import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/home/widgets/folder_thumbnail.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/widgets/collection_tile_layout.dart';

import 'helpers/home_app_harness.dart';
import 'helpers/load_app_fonts.dart';

/// 詳細表示の行も、表示サイズ（大・中・小）で行の高さと表示する情報が
/// 変わる。タイル表示でしか大きさが効かなかったのを、詳細表示でも
/// 大・中・小で分けられるようにした（所有者の依頼、2026-12-07）。
void main() {
  const workName = 'シーン1';
  const folderName = '第1話';
  const childFolderName = '第2話';
  const tag1 = '風景';
  const tag2 = '練習';

  Future<void> seed(ProjectService service) async {
    final folder = await service.createFolder(folderName);
    await service.createFolder(childFolderName, parentFolderId: folder.id);
    final work = await HomeAppHarness.work(
      service,
      workName,
      folderId: folder.id,
    );
    await service.setProjectTags(work.id, [tag1, tag2]);
  }

  // 表示の文（日時を途中で折り返さないための語結合子・改行しない空白を
  // 普通の文に戻したもの）。
  String plain(Text text) =>
      (text.data ?? '').replaceAll('\u2060', '').replaceAll('\u00A0', ' ');

  // 行（ListTile）の中の文を全部つなげたもの。
  String rowText(WidgetTester tester, String name) {
    final row = HomeAppHarness.inProjects(
      find.ancestor(of: find.text(name), matching: find.byType(ListTile)),
    ).first;
    return find
        .descendant(of: row, matching: find.bySubtype<Text>())
        .evaluate()
        .map((e) => plain(e.widget as Text))
        .join('\n');
  }

  double rowHeight(WidgetTester tester, String name) {
    final row = HomeAppHarness.inProjects(
      find.ancestor(of: find.text(name), matching: find.byType(ListTile)),
    ).first;
    return tester.getSize(row).height;
  }

  Future<HomeAppHarness> openAt(
    WidgetTester tester,
    String viewMode, {
    Size size = const Size(390, 844),
  }) async {
    await loadAppFonts(tester);
    final home = HomeAppHarness.prepare(
      tester,
      preferences: {'home.projectViewMode.v1': viewMode},
    );
    await home.open(size: size, seed: seed);
    expect(tester.takeException(), isNull);
    return home;
  }

  // フォルダの行を押して中へ入る。作品と子フォルダはフォルダの中に
  // あるので、一覧の先頭では出ない。
  Future<void> openFolder(WidgetTester tester) async {
    final row = HomeAppHarness.inProjects(
      find.ancestor(of: find.text(folderName), matching: find.byType(ListTile)),
    ).first;
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  testWidgets('detail rows grow taller and show more from small to large', (
    tester,
  ) async {
    final workHeights = <String, double>{};
    final folderHeights = <String, double>{};
    for (final entry in const {
      'detailSmall': 'small',
      'detail': 'medium',
      'detailLarge': 'large',
    }.entries) {
      final home = await openAt(tester, entry.key);
      // フォルダの行は一覧の先頭に出る。作品と子フォルダはフォルダの中に
      // あるので、フォルダを測ってから中へ入って作品を測る。
      folderHeights[entry.value] = rowHeight(tester, folderName);
      await openFolder(tester);
      workHeights[entry.value] = rowHeight(tester, workName);
      await home.close();
    }
    // 大・中・小で行の高さが変わる（スマホの目安：大88以上・中72・小56）。
    final smallWork = workHeights['small']!;
    final mediumWork = workHeights['medium']!;
    final largeWork = workHeights['large']!;
    final smallFolder = folderHeights['small']!;
    final mediumFolder = folderHeights['medium']!;
    final largeFolder = folderHeights['large']!;
    expect(largeWork, greaterThanOrEqualTo(88));
    expect(mediumWork, 72);
    expect(smallWork, 56);
    expect(largeWork, greaterThan(mediumWork));
    expect(mediumWork, greaterThan(smallWork));
    expect(largeFolder, 88);
    expect(mediumFolder, 72);
    expect(smallFolder, 56);
  });

  testWidgets('detail rows show more info when large, less when small', (
    tester,
  ) async {
    // 大：メタ・日時・場所・タグを全部出す。
    final largeHome = await openAt(tester, 'detailLarge');
    await openFolder(tester);
    final largeWork = rowText(tester, workName);
    expect(largeWork, contains('12fps'));
    expect(largeWork, contains('更新'));
    expect(largeWork, contains('フォルダ：$folderName'));
    expect(largeWork, contains('#$tag1'));
    expect(largeWork, contains('#$tag2'));
    // 子フォルダの行も、大では上のフォルダの場所を出す。
    expect(rowText(tester, childFolderName), contains('フォルダ：$folderName'));
    await largeHome.close();

    // 中：今までどおりメタ・日時。探していないので場所・タグは出ない。
    final mediumHome = await openAt(tester, 'detail');
    await openFolder(tester);
    final mediumWork = rowText(tester, workName);
    expect(mediumWork, contains('12fps'));
    expect(mediumWork, contains('更新'));
    expect(mediumWork, isNot(contains('フォルダ：')));
    expect(mediumWork, isNot(contains('#$tag1')));
    await mediumHome.close();

    // 小：日時だけ。メタ・場所・タグは出ない。
    final smallHome = await openAt(tester, 'detailSmall');
    // フォルダの行は一覧の先頭に出るので、中へ入る前に測る。
    final smallFolder = rowText(tester, folderName);
    expect(smallFolder, contains('作成'));
    expect(smallFolder, isNot(contains('フォルダ：')));
    await openFolder(tester);
    final smallWork = rowText(tester, workName);
    expect(smallWork, contains('更新'));
    expect(smallWork, isNot(contains('12fps')));
    expect(smallWork, isNot(contains('フォルダ：')));
    expect(smallWork, isNot(contains('#$tag1')));
    await smallHome.close();
  });

  // PC幅では絵が中72・大120pxまで大きくなる。ListTileは先頭の部品の
  // 高さを制限するので、正方形をそのまま置くと絵が帯状に潰れていた
  // （所有者の指摘、2026-12-17）。行の高さは絵＋上下8pxずつで、絵は
  // その実寸で描かれて行の中に収まる。小も同じ（絵48・行64）。
  testWidgets('detail thumbnails match the row height at PC width', (
    tester,
  ) async {
    for (final entry in const {
      'detailSmall': (48.0, 64.0),
      'detail': (72.0, 88.0),
      'detailLarge': (120.0, 136.0),
    }.entries) {
      final home = await openAt(tester, entry.key, size: const Size(1280, 900));
      final row = HomeAppHarness.inProjects(
        find.ancestor(
          of: find.text(folderName),
          matching: find.byType(ListTile),
        ),
      ).first;
      final thumb = find.descendant(
        of: row,
        matching: find.byType(FolderThumbnail),
      );
      expect(tester.getSize(row).height, entry.value.$2, reason: entry.key);
      expect(
        tester.getSize(thumb),
        Size.square(entry.value.$1),
        reason: entry.key,
      );
      final rowRect = tester.getRect(row);
      final thumbRect = tester.getRect(thumb);
      expect(thumbRect.top, greaterThanOrEqualTo(rowRect.top + 7));
      expect(thumbRect.bottom, lessThanOrEqualTo(rowRect.bottom - 7));
      await home.close();
    }
  });

  // 先頭の絵の枠そのもの：ListTileの高さ制限（denseで48px以下）に
  // 潰されず、決めた一辺で描かれる。
  testWidgets('detail thumb frame is not squashed by ListTile', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListTile(
            dense: true,
            minTileHeight: 136,
            leading: CollectionDetailThumb(
              extent: 120,
              child: ColoredBox(
                key: const Key('detailThumbFrame'),
                color: Colors.red,
              ),
            ),
            title: const Text('作品'),
            subtitle: const Text('12fps'),
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byKey(const Key('detailThumbFrame'))),
      const Size.square(120),
    );
    final tileRect = tester.getRect(find.byType(ListTile));
    final thumbRect = tester.getRect(find.byKey(const Key('detailThumbFrame')));
    expect(thumbRect.top - tileRect.top, 8);
    expect(tileRect.bottom - thumbRect.bottom, 8);
  });
}
