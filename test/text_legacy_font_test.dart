import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/text_render.dart';
import 'package:niarim/models/bundled_fonts.dart';
import 'package:niarim/models/downloadable_font.dart';
import 'package:niarim/models/text_object.dart';

import 'helpers/load_app_fonts.dart';

/// 源ノ明朝（Noto Serif JP）の同梱をやめた（2026-12-07、オンデマンド化）
/// 後のふるまいを固定する。
///
/// - 同梱の一覧に源ノ明朝は無い。
/// - テキストツールではカタログから同じ太さ（ExtraLight）をダウンロードして
///   選べる。
/// - 以前の作品で源ノ明朝を選んだ文字は、白光明朝で描く（収録文字が完全に
///   一致するため、同じ字が出る。太さだけ白光明朝の600になる）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Noto Serif JP is no longer bundled', () {
    expect(
      kBundledFonts.map((font) => font.family),
      isNot(contains('NotoSerifJP')),
    );
  });

  test('the catalog offers Noto Serif JP ExtraLight for download', () async {
    final catalog = await loadDownloadableFontCatalog();
    final entry = catalog.firstWhere(
      (entry) => entry.id == 'dlfont_notoserifjp_otf_extralight',
    );
    expect(entry.displayName, 'Noto Serif JP ExtraLight');
    expect(entry.license, 'SIL Open Font License 1.1');
    expect(entry.licenseUrl, isNotNull);
    expect(entry.sourceUrl, isNotNull);
  });

  testWidgets('text in the legacy NotoSerifJP family renders as HakkouMincho', (
    tester,
  ) async {
    await loadAppFonts(tester);
    TextObject text(String family) => TextObject(
      id: 'legacy-font',
      text: '源ノ明朝あA',
      fontFamily: family,
      fontSize: 64,
      color: const ui.Color(0xFF000000),
      lineHeight: 1.2,
      position: const ui.Offset(8, 8),
    );
    final legacy = await tester.runAsync(
      () => rasterizeTextObject(text('NotoSerifJP'), 320, 120),
    );
    final current = await tester.runAsync(
      () => rasterizeTextObject(text('HakkouMincho'), 320, 120),
    );
    expect(legacy, isNotNull);
    expect(current, isNotNull);
    expect(legacy, current);
  });
}
