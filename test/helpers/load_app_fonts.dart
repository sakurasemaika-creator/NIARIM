import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// スクリーンショットを撮るテストで、同梱フォント（ツールバーの印の書体
/// NiarimToolGlyphsを含む）・Materialアイコン・Roboto（サンセリフの見出し・
/// ボタンの書体。Android のシステムフォントで同梱はしていないが、幅の測定に
/// 実物が必要なため SDK のキャッシュから読む）をまとめて読み込む。
///
/// `flutter test`は既定でフォントを一切読み込まないため、撮ったPNGは
/// 文字もアイコンも豆腐（□）になり、**文字が読めない＝目視監査にならない**。
/// 画像を焼くテストからは必ずこれを呼ぶこと。
///
/// 同梱フォントの一覧は**`pubspec.yaml`から読む**。テスト側へ手で写すと、
/// フォントを足したときに更新し忘れてその字だけ豆腐で焼かれ、しかも
/// 「テストは緑」なので誰も気付かない（実際にDelaGothicOneと
/// ハングル・簡体字のサブセット4つが読み込まれていなかった）。
///
/// 実際のフォント読み込みは本物の非同期I/Oなので`tester.runAsync`の中で
/// 行う必要がある（FakeAsyncの下では完了しない）。
Future<void> loadAppFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets();

    Future<void> loadFamily(String family, Iterable<String> paths) async {
      final loader = FontLoader(family);
      var added = 0;
      for (final path in paths) {
        if (!assets.contains(path)) continue;
        loader.addFont(rootBundle.load(path));
        added++;
      }
      if (added == 0) return;
      await loader.load();
    }

    // pubspec.yamlのfonts:から「ファミリー名→アセット」を読む。
    // yamlパッケージは直接の依存に入っていないため、この節の決まった
    // 書き方（`- family: X` の下に `- asset: path` が並ぶ）だけを拾う。
    final familyOf = <String, List<String>>{};
    String? currentFamily;
    for (final line in File('pubspec.yaml').readAsLinesSync()) {
      final family = RegExp(r'^\s*- family:\s*(\S+)').firstMatch(line);
      if (family != null) {
        currentFamily = family.group(1);
        familyOf[currentFamily!] = <String>[];
        continue;
      }
      final asset = RegExp(r'^\s*- asset:\s*(\S+)').firstMatch(line);
      if (asset != null && currentFamily != null) {
        familyOf[currentFamily]!.add(asset.group(1)!);
      }
    }
    final futures = <Future<void>>[
      for (final entry in familyOf.entries) loadFamily(entry.key, entry.value),
    ];

    // ツールバーの消しゴム・バケツ塗り・図形の印（NiarimToolGlyphs）も
    // pubspec.yamlの同梱フォントなので、上で読まれる（以前はパッケージの
    // Font Awesomeで、`packages/<パッケージ名>/<ファミリー名>`の名前でも
    // 登録しないと豆腐で焼かれた）。

    // Materialアイコンは同梱フォントではなくSDKのキャッシュから読む。
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    if (flutterRoot != null) {
      final file = File(
        '$flutterRoot/bin/cache/artifacts/material_fonts/'
        'MaterialIcons-Regular.otf',
      );
      if (file.existsSync()) {
        final data = ByteData.sublistView(file.readAsBytesSync());
        final loader = FontLoader('MaterialIcons')
          ..addFont(Future<ByteData>.value(data));
        futures.add(loader.load());
      }

      // Roboto はアプリのサンセリフの見出し・ボタンの書体（Android の
      // システムフォントで、同梱フォントではない）。`flutter test` は既定で
      // フォントを一切読み込まないため、Roboto を読まないと Latin の字は
      // テスト用の Ahem（1字＝1em）で測られ、実際の Roboto（小文字は約
      // 0.5em）の2倍近い幅になる。幅の見張り（タイムラインの行の名前など）
      // が実機と違う幅で壊れるので、MaterialIcons と同じく SDK の
      // キャッシュから読む。ファイルが無い環境では従来どおり Ahem になる。
      const robotoFiles = <String>[
        'Roboto-Regular.ttf',
        'Roboto-Medium.ttf',
        'Roboto-Bold.ttf',
      ];
      final robotoLoader = FontLoader('Roboto');
      var robotoAdded = 0;
      for (final name in robotoFiles) {
        final robotoFile = File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/$name',
        );
        if (!robotoFile.existsSync()) continue;
        robotoLoader.addFont(
          Future<ByteData>.value(
            ByteData.sublistView(robotoFile.readAsBytesSync()),
          ),
        );
        robotoAdded++;
      }
      if (robotoAdded > 0) futures.add(robotoLoader.load());
    }

    await Future.wait(futures);
  });
}
