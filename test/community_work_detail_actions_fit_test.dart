// 作品の詳細のブックマーク・リポスト・「YouTubeでみる」のボタンが、
// 狭い幅・大きな文字でも押しつぶされず、名前を語の途中で折らないことを
// 見張る。
//
// スマホではブックマークとリポストが同じサイズで横並びになり、大きな
// 画面では左カラムに全幅で縦に積まれる。どちらの並びでも、文字の段階は
// 3つで揃える。フル名が全て入らなければ短縮名、それも入らなければ
// 3つとも「…」で切らずアイコンの形にする（仏語の長い名前×文字2.0
// など）。吹き出しはどの段階でもフル名で分かること、段階が混ざらない
// ことも見張る。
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

import 'helpers/load_app_fonts.dart';
import 'helpers/text_fit_problems.dart';

/// 段落[p]が描く行の数（書体の違う字が混ざっても、行の数で数える）。
int _lines(RenderParagraph p) {
  final painter = TextPainter(
    text: p.text,
    textDirection: p.textDirection,
    textScaler: p.textScaler,
    locale: p.locale,
    maxLines: p.maxLines,
    ellipsis: p.overflow == TextOverflow.ellipsis ? '\u2026' : null,
    strutStyle: p.strutStyle,
    textWidthBasis: p.textWidthBasis,
    textHeightBehavior: p.textHeightBehavior,
  )..layout(maxWidth: p.constraints.maxWidth);
  final lines = painter.computeLineMetrics().length;
  painter.dispose();
  return lines;
}

void main() {
  tearDown(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  testWidgets('7言語×320/360/412/1280px×文字1.0/2.0で、3つのボタンの名前を'
      '語の途中で折らず、1行に入らない名前は無い', (tester) async {
    await loadAppFonts(tester);
    SharedPreferences.setMockInitialValues({});
    final problems = <String>[];
    for (final bookmarked in [false, true]) {
      final service = CommunityService();
      final work = service.works.first;
      if (bookmarked) await service.toggleBookmark(work.id);
      for (final locale in AppLocalizations.supportedLocales) {
        final l = lookupAppLocalizations(locale);
        for (final size in const [
          Size(320, 3000),
          Size(360, 3000),
          Size(412, 3000),
          Size(1280, 3000),
        ]) {
          for (final scale in const [1.0, 2.0]) {
            final where =
                '${locale.toLanguageTag()} ${size.width.round()}px ×$scale'
                '${bookmarked ? ' ブックマーク済' : ''}';
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(
              MultiProvider(
                providers: [
                  ChangeNotifierProvider<CommunityService>.value(
                    value: service,
                  ),
                  ChangeNotifierProvider(create: (_) => SettingsService()),
                  ChangeNotifierProvider(create: (_) => GoogleAuthService()),
                ],
                child: MaterialApp(
                  locale: locale,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  theme: ThemeService().themeDataFor(locale),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: CommunityWorkDetailScreen(workId: work.id),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final resizeHandle = find.byKey(
              const Key('communityWorkDetailPreviewResizeHandle'),
            );
            expect(resizeHandle, findsOneWidget, reason: where);
            final resizeTarget = tester.getSize(resizeHandle);
            expect(
              resizeTarget.width,
              greaterThanOrEqualTo(48),
              reason: '$where: preview resize target width',
            );
            expect(
              resizeTarget.height,
              greaterThanOrEqualTo(48),
              reason: '$where: preview resize target height',
            );
            expect(
              find.byTooltip(l.communityFloatingPreviewResizeTooltip),
              findsOneWidget,
              reason: '$where: preview resize tooltip',
            );
            expect(resizeHandle.hitTestable(), findsOneWidget, reason: where);
            // 段階は0: フル名、1: 短縮名、2: アイコン表示。
            final stages = <int>[];
            for (final (label, shortLabel) in [
              (
                l.communityWorkDetailViewOnYoutube,
                l.communityWorkDetailViewOnYoutubeShort,
              ),
              bookmarked
                  ? (
                      l.communityWorkDetailBookmarkRemove,
                      l.communityWorkDetailBookmarkRemoveShort,
                    )
                  : (
                      l.communityWorkDetailBookmarkAdd,
                      l.communityWorkDetailBookmarkAddShort,
                    ),
              (l.communityRepostButton, l.communityRepostButtonShort),
            ]) {
              // 吹き出しはどの段階でもフル名で分かること。
              if (find.byTooltip(label).evaluate().isEmpty) {
                problems.add('$where: «$label»の吹き出しが無い');
              }
              final fullText = find.text(label);
              final shortText = shortLabel == label
                  ? fullText
                  : find.text(shortLabel);
              // 短縮名がフル名と同じ言語では、文字が見えても段階は
              // 特定できない（-1として他の2つの段階に合わせる）。
              final stage = fullText.evaluate().isNotEmpty
                  ? (shortLabel == label ? -1 : 0)
                  : shortText.evaluate().isNotEmpty
                  ? 1
                  : 2;
              stages.add(stage);
              final shown = stage == 2
                  ? null
                  : stage == 1
                  ? shortText
                  : fullText;
              if (shown == null) continue;
              final shownLabel = stage == 1 ? shortLabel : label;
              final p = tester.renderObject<RenderParagraph>(
                find.descendant(
                  of: shown.first,
                  matching: find.byType(RichText),
                ),
              );
              for (final problem in textFitProblems(p)) {
                problems.add('$where: «$shownLabel» $problem');
              }
              final lines = _lines(p);
              if (lines > 1) {
                problems.add('$where: «$shownLabel»が$lines行に折れる');
              }
            }
            if (stages.where((stage) => stage >= 0).toSet().length > 1) {
              problems.add('$where: 段階が混ざっている $stages');
            }
            // 並びはブックマーク・リポスト・「YouTubeでみる」の順
            // （所有者の指定、2026-12-10）。単一カラムではブックマークと
            // リポストが同じ幅で横並びになり（真ん中に8pxの余白）、
            // 「YouTubeでみる」はその下。大きな画面では左カラムに
            // この順で縦に積まれる。
            // 吹き出し（Tooltip）がボタンを包んでいる。ボタンは
            // OutlinedButton.icon / FilledButton.icon の内部の派生型で
            // 作られるため、型の完全一致（byType）では見つからない。
            Rect buttonRect(String label, bool Function(Widget) isButton) =>
                tester.getRect(
                  find.descendant(
                    of: find.byTooltip(label).first,
                    matching: find.byWidgetPredicate(isButton),
                  ),
                );
            final bookmarkRect = buttonRect(
              bookmarked
                  ? l.communityWorkDetailBookmarkRemove
                  : l.communityWorkDetailBookmarkAdd,
              (w) => w is OutlinedButton,
            );
            final repostRect = buttonRect(
              l.communityRepostButton,
              (w) => w is OutlinedButton,
            );
            final youtubeRect = buttonRect(
              l.communityWorkDetailViewOnYoutube,
              (w) => w is FilledButton,
            );
            if (size.width >= 1024) {
              if (!(bookmarkRect.bottom <= repostRect.top + 0.01 &&
                  repostRect.bottom <= youtubeRect.top + 0.01)) {
                problems.add(
                  '$where: 縦並びの順がブックマーク→リポスト→YouTubeでない '
                  '($bookmarkRect / $repostRect / $youtubeRect)',
                );
              }
            } else {
              if ((bookmarkRect.width - repostRect.width).abs() > 0.01) {
                problems.add(
                  '$where: ブックマークとリポストの幅が均等でない '
                  '(${bookmarkRect.width} / ${repostRect.width})',
                );
              }
              if ((repostRect.left - bookmarkRect.right - 8).abs() > 0.01) {
                problems.add(
                  '$where: ブックマークとリポストの間の余白が8pxでない '
                  '(${repostRect.left - bookmarkRect.right})',
                );
              }
              if (youtubeRect.top < bookmarkRect.bottom - 0.01) {
                problems.add(
                  '$where: 「YouTubeでみる」がブックマーク・リポストの'
                  '下にない ($bookmarkRect / $youtubeRect)',
                );
              }
            }
          }
        }
      }
      service.dispose();
    }
    expect(
      problems,
      isEmpty,
      reason: '${problems.length}件\n${problems.join('\n')}',
    );
  });
}
