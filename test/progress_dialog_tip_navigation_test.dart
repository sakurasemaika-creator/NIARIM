import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/tips/tips_screen.dart' show allTipEntries;
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/widgets/progress_dialog.dart';
import 'package:provider/provider.dart';

class _FreePremiumService extends PremiumService {
  @override
  bool get isPremium => false;
}

void main() {
  testWidgets('処理中Tipsは＜＞で前後へ移動でき、自動切り替えは現在表示中の次へ進む', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider<PremiumService>(
        create: (_) => _FreePremiumService(),
        child: const MaterialApp(
          locale: Locale('ja'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: Center(child: ProgressDialog(title: '処理中', progress: 0.5)),
          ),
        ),
      ),
    );
    await tester.pump();

    final l10n = lookupAppLocalizations(const Locale('ja'));
    final tips = allTipEntries(l10n);
    expect(tips.length, greaterThan(3));

    // 題名・説明には重複があるため、カードのキーで現在位置を特定する。
    // AnimatedSwitcherの切り替え中は旧カードも残るが、新カードが
    // ツリーの後ろに来るので最後のものを現在表示中とする。
    int currentIndex() {
      final cards = find
          .byWidgetPredicate(
            (widget) =>
                widget.key is ValueKey<String> &&
                (widget.key! as ValueKey<String>).value.startsWith(
                  'progress-tip-card-',
                ),
          )
          .evaluate()
          .toList();
      if (cards.isEmpty) fail('表示中のTipsが見つからない');
      final key = cards.last.widget.key! as ValueKey<String>;
      return int.parse(key.value.substring('progress-tip-card-'.length));
    }

    int wrapped(int index) => index % tips.length;

    final previous = find.byKey(const Key('progress-tip-previous'));
    final next = find.byKey(const Key('progress-tip-next'));
    expect(previous, findsOneWidget);
    expect(next, findsOneWidget);
    // タップ領域は48dp以上で、読み上げ用の名前がある。
    expect(tester.getSize(previous).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(previous).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(next).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(next).height, greaterThanOrEqualTo(48));
    expect(find.byTooltip('前のヒント'), findsOneWidget);
    expect(find.byTooltip('次のヒント'), findsOneWidget);

    final start = currentIndex();

    // ＞で自動切り替えと同じ順に進む。
    await tester.tap(next);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(currentIndex(), wrapped(start + 1));

    await tester.tap(next);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(currentIndex(), wrapped(start + 2));

    // ＜で1つ戻る。
    await tester.tap(previous);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(currentIndex(), wrapped(start + 1));

    // 左スワイプで次（＞と同じ）、右スワイプで前（＜と同じ）へ進む。
    final swipeArea = find.byKey(const Key('progress-tip-swipe-area'));
    await tester.drag(swipeArea, const Offset(-160, 0));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(currentIndex(), wrapped(start + 2));

    await tester.drag(swipeArea, const Offset(160, 0));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(currentIndex(), wrapped(start + 1));

    // 手動操作で自動切り替えまでの10秒が数え直されるため、
    // 操作直後（9秒後）にはまだ切り替わらない。
    await tester.pump(const Duration(seconds: 9));
    expect(currentIndex(), wrapped(start + 1));

    // 10秒たつと、ユーザーが表示しているTipsの次へ自動で進む。
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(currentIndex(), wrapped(start + 2));

    // その後も10秒ごとに順に進む。
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(currentIndex(), wrapped(start + 3));

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
