import 'dart:convert';

import 'package:flutter/services.dart';

/// テキストツール用の「追加フリーフォント」カタログ（オンデマンド
/// ダウンロード方式）。
///
/// Google Fonts配布分（SIL Open Font License / Apache License 2.0 /
/// Ubuntu Font License、いずれも個人・商用問わず無償で利用可能）の
/// 全ファミリーと、日本語の書体の太さ違い（Noto Sans JP・Noto Serif JPの
/// 太さ違いはnotofonts/noto-cjkの配布物）を対象とする（約2100書体）。
/// 初期インストール容量を抑えるため実体（TTF/OTF）はアプリに同梱せず、
/// カタログ情報（フォント名・ダウンロードURL等のテキストデータのみ）を
/// `assets/font_catalog/font_catalog.json`としてアプリに同梱し、
/// 選んだフォントだけをGitHub上の配布元（google/fonts・notofonts/noto-cjk）
/// から取得する。ダウンロード後はFontService.
/// importBundledFont()経由でユーザーフォントと同じ仕組みで端末内に
/// 保存・登録されるため、以降はオフラインでも利用できる
/// （再ダウンロードは不要）。
class DownloadableFontEntry {
  /// FontService内で安定的に使うID（FontAsset.id・フォントファミリー名の
  /// 元になるため、後から変更しないこと）。カタログ生成スクリプト
  /// （scripts/build_font_catalog.py）で"dlfont_<ディレクトリ名>"の
  /// 形式で採番している。
  final String id;
  final String displayName;
  final String fileName;
  final String sourceUrl;

  /// Google Fontsのカテゴリ分類（原文英語）。
  /// SANS_SERIF / SERIF / DISPLAY / HANDWRITING / MONOSPACE。
  final String category;
  final String license;

  /// 収録している日本語・韓国語・中国語の文字（配布元のsubsetsのうち
  /// `japanese`・`korean`・`chinese-simplified`・`chinese-traditional`・
  /// `chinese-hongkong`）。ラテン文字だけの書体は空。
  final List<String> subsets;

  /// フォントファイルの大きさ（バイト）。分からなければnull。
  final int? sizeBytes;

  /// ライセンス文のURL。nullなら配布元のフォルダのライセンス文
  /// （google/fontsの`ofl/<書体>/OFL.txt`など）。
  final String? licenseUrl;

  const DownloadableFontEntry({
    required this.id,
    required this.displayName,
    required this.fileName,
    required this.sourceUrl,
    required this.category,
    required this.license,
    this.subsets = const [],
    this.sizeBytes,
    this.licenseUrl,
  });

  factory DownloadableFontEntry.fromJson(Map<String, dynamic> j) =>
      DownloadableFontEntry(
        id: j['id'] as String,
        displayName: j['displayName'] as String,
        fileName: j['fileName'] as String,
        sourceUrl: j['sourceUrl'] as String,
        category: j['category'] as String? ?? 'SANS_SERIF',
        license: j['license'] as String? ?? 'SIL Open Font License 1.1',
        subsets: [
          for (final subset in j['subsets'] as List<dynamic>? ?? const [])
            if (subset is String) subset,
        ],
        sizeBytes: (j['sizeBytes'] as num?)?.toInt(),
        licenseUrl: j['licenseUrl'] as String?,
      );

  /// [script]の文字を収録しているか（[FontScript.chinese]は簡体字・
  /// 繁体字・香港のどれか）。
  bool covers(FontScript script) => switch (script) {
    FontScript.japanese => subsets.contains('japanese'),
    FontScript.korean => subsets.contains('korean'),
    FontScript.chinese => subsets.any((s) => s.startsWith('chinese-')),
  };
}

/// 書体を絞り込む文字（日本語・韓国語・中国語）。
enum FontScript { japanese, korean, chinese }

/// 絞り込みのチップに並べるカテゴリ（配布元の英語の名前）。表示名は
/// 画面側でARBから引く（fontCategoryLabel）。
const kFontCategories = [
  'SANS_SERIF',
  'SERIF',
  'DISPLAY',
  'HANDWRITING',
  'MONOSPACE',
];

/// `assets/font_catalog/font_catalog.json`を読み込み、
/// [DownloadableFontEntry]のリストとして返す。
///
/// 文字列へ直すのはここで行う（`rootBundle.loadString`は50KBを超える
/// アセットを別のisolateで直すので、widgetのtestの偽の時計の下では
/// 終わらない）。読むのは一覧を初めて開いたときだけ
/// （[FontService.loadCatalog]）で、起動では読まない。
Future<List<DownloadableFontEntry>> loadDownloadableFontCatalog() async {
  try {
    final data = await rootBundle.load('assets/font_catalog/font_catalog.json');
    final raw = utf8.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => DownloadableFontEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  } catch (_) {
    return const [];
  }
}
