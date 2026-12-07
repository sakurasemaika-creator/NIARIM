// 同梱フォント（SIL Open Font License 1.1）の著作権表示・ライセンス本文が
// アプリのライセンス一覧へ登録されていることを確認する。
//
// OFL第2条は再配布時に著作権表示とライセンス本文を同梱することを求めており、
// assets/fonts/へ直接置いたフォントはLicenseRegistryの自動収集対象外のため、
// main.dartで明示的に登録している。その登録が将来壊れないよう固定する。
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/settings/license_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'font credits describe the uses and show the actual catalog path in each language',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final locale in AppLocalizations.supportedLocales) {
        final l10n = lookupAppLocalizations(locale);
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(locale),
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: const LicenseScreen(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(l10n.legalLastUpdated), findsOneWidget);
        Future<void> show(String text) async {
          final label = find.text(text);
          await tester.scrollUntilVisible(label, 300, maxScrolls: 150);
          expect(label, findsOneWidget, reason: locale.toLanguageTag());
        }

        await show(l10n.licenseCreditHeading);
        await show(l10n.licenseCreditCjkBody);
        final path = [
          l10n.settingsScreenTitle,
          l10n.settingsFontTitle,
          l10n.fontSettingsTabSearch,
        ].join(' → ');
        await show(l10n.licenseCreditCatalog(path));
        expect(
          find.textContaining(l10n.licenseCreditCatalogAuthor),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  test('同梱フォントのライセンス本文がアセットとして読み込める', () async {
    final text = await rootBundle.loadString(
      'assets/licenses/FONT_LICENSES.txt',
    );
    // 同梱フォントの著作権表示が含まれていること。源ノ明朝（Noto Serif JP）
    // は同梱をやめ、オンデマンドダウンロードへ移した（2026-12-07）。その
    // ライセンス文はダウンロード時に取得して端末へ保存する
    // （FontService.downloadCatalogFont）。
    expect(text, contains('HakkouMincho'));
    expect(text, contains('Kuramubon.otf'));
    expect(text, contains('DelaGothicOne-Regular.ttf'));
    expect(text, contains('NotoSerifKRSubset.ttf'));
    expect(text, contains('NotoSansKRBlackSubset.ttf'));
    // ツールバーの印の書体（Font Awesome Freeの3字の改変版）と、その
    // 著作権表示・印の絵のライセンス（CC BY 4.0）が含まれていること。
    expect(text, contains('NiarimToolGlyphs.otf'));
    expect(text, contains('Copyright (c) Font Awesome'));
    expect(text, contains('CC BY 4.0'));
    expect(text, contains('tool/build_tool_glyphs_font.py'));
    // OFL第3条（改変版はReserved Font Nameを使えない）への言及があること
    expect(text, contains("Reserved Font Name 'Source'"));
    expect(text, contains('The Dela Gothic Project Authors'));
    // くらむぼんは字形のデータを詰め直した改変版で、その作り方が書いてあること
    expect(text, contains('tool/build_kuramubon_font.py'));
    expect(text, contains('Adobe'));
    // OFL本文（全文）が含まれていること。
    expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
    expect(text, contains('PERMISSION & CONDITIONS'));
    expect(text, contains('TERMINATION'));
  });

  test('LicenseRegistryへ同梱フォントのライセンスが登録されている', () async {
    LicenseRegistry.reset();
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle.loadString(
        'assets/licenses/FONT_LICENSES.txt',
      );
      yield LicenseEntryWithLineBreaks(const [
        'HakkouMincho',
        'Kuramubon',
        'Dela Gothic One',
        'Noto Serif KR / SC',
        'Noto Sans KR / SC',
        'Font Awesome Free (NiarimToolGlyphs)',
      ], text);
    });
    final entries = await LicenseRegistry.licenses.toList();
    final packages = entries.expand((e) => e.packages).toSet();
    expect(
      packages,
      containsAll([
        'HakkouMincho',
        'Kuramubon',
        'Dela Gothic One',
        'Noto Serif KR / SC',
        'Noto Sans KR / SC',
        'Font Awesome Free (NiarimToolGlyphs)',
      ]),
    );
  });
}
