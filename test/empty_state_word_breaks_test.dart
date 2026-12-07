// 空の表示（EmptyStatePlaceholder と、自分で並べる空の表示）の見出し・案内が、
// 語の途中で行を変えないことを、本物の書体・テーマ・320/360/390pxの幅・
// 文字の大きさ1倍/1.3倍/2倍・7言語で確かめる。
//
// 日本語は字と字の間のどこでも行を変えるので、保存したサイズの空の表示が
// 「…「このサイズを保存す / る」から…」のように語の途中で折れた。日本語の語
// （漢字・カタカナ・英数字の続きと、すぐ後のひらがな）・韓国語の語・欧文の語は
// 途中で折らず、語と語の間で行を変える。欄の1行に入らない語だけは字の間で
// 折ってよい。中国語は字の間で行を変えてよいが、閉じ括弧・句読点で行を
// 始めない。
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/utils/line_break.dart';
import 'package:niarim/widgets/empty_state_placeholder.dart';
import 'package:niarim/widgets/keep_together_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';
import 'helpers/paragraph_lines.dart';
import 'helpers/word_breaks.dart';

/// 空の表示の見出しと案内（[EmptyStatePlaceholder]に渡すもの）。
List<(String, String?)> _placeholderTexts(AppLocalizations l10n) {
  const query = 'sketch';
  return [
    (l10n.materialEmptyTitle, l10n.materialEmptyHint),
    (l10n.widgetNoProjects, l10n.widgetNoProjectsHint),
    (l10n.errorLogEmpty, l10n.errorLogHint),
    (l10n.fontEmptyTitle, l10n.fontEmptyHint),
    (l10n.fontCatalogNoResults, null),
    (l10n.fontImportTitle, l10n.fontImportFormats),
    (
      l10n.fontSettingsTabImport,
      '${l10n.fontImportTitle}\n${l10n.fontImportFormats}',
    ),
    (l10n.watermarkEmptyTitle, l10n.watermarkEmptyHint),
    (l10n.canvasSizePresetEmpty, l10n.canvasSizePresetEmptyHint),
    (l10n.homeSharedEmpty, null),
    (l10n.sharedArchiveEmpty, null),
    (l10n.projectListNoMatchTitle(query), l10n.projectListNoMatchTagHint),
    (l10n.projectListNoMatchTitle(query), l10n.projectListNoMatchNameHint),
    (l10n.projectListNoFavoriteMatchTitle(query), null),
    (l10n.projectListNoFavoritesInFolderTitle, null),
    (l10n.projectListNoFavoritesTitle, l10n.projectListNoFavoritesHint),
    (l10n.projectListNoFavoritesOutsideFoldersTitle, null),
    (l10n.projectListEmptyFolderTitle, null),
    (l10n.projectListEmptyTitle, l10n.projectListEmptyHint),
    (l10n.homeSharedFolderEmpty, null),
    (l10n.homeTrashNoKindTitle, null),
    (l10n.homeTrashNoKindMatchTitle(query), null),
    (l10n.homeTrashNoMatchTitle(query), null),
    (l10n.homeTrashEmpty, null),
    (l10n.homeWorksEmpty, l10n.homeWorksEmptyHint),
    (l10n.homeWorkFolderEmpty, null),
    (l10n.autofillPresetEmptyFavorites, l10n.autofillPresetEmptyHint),
    (l10n.autofillPresetEmpty, l10n.autofillPresetEmptyHint),
    (l10n.projectDetailNotFoundBody, null),
  ];
}

/// 自分で並べる空の表示（保存ツリー・作品広場・特典の受け取り・メイキング）の
/// 見出しと案内。どれも[emptyStateText]で描く（保存ツリーの案内は前に印を
/// 並べるので[emptyStateLineText]）。
List<(String, String?)> _ownLayoutTexts(AppLocalizations l10n) => [
  (l10n.saveTreeEmptyTitle, null),
  (l10n.homeBookmarkedEmptyTitle, l10n.homeBookmarkedEmptyBody),
  (l10n.homeBookmarkedHiddenTitle, l10n.homeBookmarkedHiddenBody),
  (l10n.homeBookmarkedEmptyTitle, l10n.homeBookmarkedSignInBody),
  (
    l10n.communityFavoriteAuthorsEmptyTitle,
    l10n.communityFavoriteAuthorsEmptyBody,
  ),
  (l10n.communityPlazaEmptyTitle, l10n.communityPlazaEmptyBody),
  (l10n.communityPlazaLoadFailedTitle, l10n.communityPlazaLoadFailedBody),
  (l10n.communityFilterNoResults, l10n.communityEmptyState),
  (l10n.communitySearchNoResults('sketch'), null),
  (l10n.communityFollowNotificationsSignInRequired, null),
  (l10n.opalGiftPresentEmpty, l10n.opalGiftPresentEmptyHint),
  (l10n.makingEmpty, l10n.makingEmptyRecordingOn),
];

/// 段落[p]の中で、語の途中で行を変えている所（欄の1行に入る語だけ）と、
/// 行の頭・終わりに来てはいけない字。
List<String> _problems(String language, RenderParagraph p) {
  final lines = ParagraphLines(p);
  final text = lines.visible;
  final limit = p.constraints.maxWidth;
  final out = <String>[];
  double widthOf(int start, int end) => p
      .getBoxesForSelection(lines.sourceSelection(start, end))
      .fold<double>(0, (sum, box) => sum + box.right - box.left);
  void check(int start, int end) {
    if (lines.breaksWithin(start, end).isEmpty) return;
    final width = widthOf(start, end);
    if (width > limit + 0.5) return;
    out.add(
      '語の途中「${text.substring(start, end)}」'
      '（${width.toStringAsFixed(0)}px、入る幅${limit.toStringAsFixed(0)}px）: '
      '${lines.lines.join(' / ')}',
    );
  }

  switch (language) {
    case 'ja':
      var from = 0;
      for (final word in japaneseWordParts(text)) {
        final at = text.indexOf(word, from);
        if (at < 0) continue;
        check(at, at + word.length);
        from = at + word.length;
      }
      // 長音符・小さいかなで行を始めない。
      final shown = lines.lines;
      for (var i = 1; i < shown.length; i++) {
        final head = shown[i].trimLeft();
        if (head.isNotEmpty && isNoLineStartCharacter(head[0])) {
          out.add('行の頭が「${head[0]}」: ${shown.join(' / ')}');
        }
      }
    case 'zh':
      // 中国語は字の間で行を変えてよい。数と単位（「2件」）は離さない。
      var from = 0;
      for (final part in numberUnitParts(text)) {
        final at = text.indexOf(part, from);
        if (at < 0) continue;
        check(at, at + part.length);
        from = at + part.length;
      }
    default:
      for (final entry in brokenWordUnits(p).fits) {
        out.add('語の途中$entry');
      }
  }
  out.addAll(lines.lineEdgeViolations());
  for (final outside in lines.charsOutsideWidth()) {
    out.add('欄の外へ出た字$outside');
  }
  return out;
}

void main() {
  var fontsLoaded = false;
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the Japanese words that must not be split', () {
    expect(japaneseWordParts('「このサイズを保存する」から追加できます'), [
      'この',
      'サイズを',
      '保存する',
      'から',
      '追加できます',
    ]);
    // 「お」「ご」は後ろの語に、連用形の1字と「気に入」は前後の漢字と、
    // 数は後ろの漢字と1つの語。助詞を挟んだ漢字は別の語。
    expect(japaneseWordParts('お気に入りの作品はありません'), ['お気に入りの', '作品はありません']);
    expect(japaneseWordParts('端末に保存済みのフォントを読み込む'), [
      '端末に',
      '保存済みの',
      'フォントを',
      '読み込む',
    ]);
    expect(japaneseWordParts('最大20件表示します'), ['最大', '20件表示します']);
    expect(japaneseWordParts('ここにご利用の作品を保存'), ['ここに', 'ご利用の', '作品を', '保存']);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    final tag = locale.toLanguageTag();
    // 簡体字・繁体字は同じ決まり（字の間で行を変えてよい）。
    final language = locale.languageCode == 'zh' ? 'zh' : locale.languageCode;
    for (final width in const [320.0, 360.0, 390.0]) {
      for (final scale in const [1.0, 1.3, 2.0]) {
        testWidgets('empty states keep their words whole '
            '($tag, ${width.toInt()}px, ×$scale)', (tester) async {
          if (!fontsLoaded) {
            await loadAppFonts(tester);
            fontsLoaded = true;
          }
          final themes = ThemeService();
          await themes.init();
          addTearDown(themes.dispose);
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 900);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final l10n = lookupAppLocalizations(locale);
          final placeholders = _placeholderTexts(l10n);
          final own = _ownLayoutTexts(l10n);
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              theme: themes.themeDataFor(locale),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: ListView(
                  children: [
                    for (final (i, (title, hint)) in placeholders.indexed)
                      KeyedSubtree(
                        key: ValueKey('placeholder$i'),
                        child: EmptyStatePlaceholder(
                          icon: Icons.search_off,
                          title: title,
                          hint: hint,
                          scrollable: false,
                        ),
                      ),
                    // 自分で並べる空の表示と同じ欄（左右24pxの余白）。
                    for (final (i, (title, hint)) in own.indexed)
                      Padding(
                        key: ValueKey('own$i'),
                        padding: const EdgeInsets.all(24),
                        child: Builder(
                          builder: (context) => Column(
                            children: [
                              emptyStateText(
                                context,
                                title,
                                keepLastPhrase: true,
                              ),
                              if (hint != null)
                                emptyStateText(
                                  context,
                                  hint,
                                  keepLastPhrase: true,
                                ),
                            ],
                          ),
                        ),
                      ),
                    // 保存ツリーの案内（前に保存の印を並べる）。
                    Padding(
                      key: const ValueKey('saveTreeHint'),
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          const style = TextStyle(fontSize: 14);
                          return Text.rich(
                            TextSpan(
                              children: [
                                const WidgetSpan(
                                  alignment: PlaceholderAlignment.middle,
                                  child: Icon(Icons.save, size: 16),
                                ),
                                const TextSpan(text: ' '),
                                TextSpan(
                                  text: emptyStateLineText(
                                    context,
                                    l10n.saveTreeEmptyHint,
                                    style: style,
                                    maxWidth: constraints.maxWidth,
                                  ),
                                ),
                              ],
                            ),
                            style: style,
                            textAlign: TextAlign.center,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();
          final problems = <String>[];
          final keys = [
            for (var i = 0; i < placeholders.length; i++)
              ValueKey('placeholder$i'),
            for (var i = 0; i < own.length; i++) ValueKey('own$i'),
            const ValueKey('saveTreeHint'),
          ];
          for (final key in keys) {
            final item = find.byKey(key, skipOffstage: false);
            await tester.scrollUntilVisible(
              item,
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pump();
            for (final element
                in find
                    .descendant(of: item, matching: find.byType(RichText))
                    .evaluate()) {
              final paragraph = element.renderObject;
              if (paragraph is! RenderParagraph) continue;
              if (paragraph.text.style?.fontFamily == 'MaterialIcons') {
                continue;
              }
              problems.addAll(_problems(language, paragraph));
            }
          }
          expect(problems, isEmpty, reason: problems.join('\n'));
        });
      }
    }
  }
}
