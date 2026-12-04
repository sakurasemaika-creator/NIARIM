// 横画面の作品の詳細で、再生欄を上から下へ送ると、浮かぶプレビュー（作品の
// 一覧で作品を1回押すと開く小さなウィンドウ）へ小さくなり、詳細の画面は閉じる
// （所有者の指定、2026-12-01）。プレーヤーの上には何も重ねない（縦の送りだけを
// 受ける見えない受け口で包む）。縦画面の作品は縦画面モードから開くので対象外。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<CommunityPreviewService> openDetail(
    WidgetTester tester,
    CommunityService service,
    CommunityWork work,
  ) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final preview = CommunityPreviewService();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider<CommunityPreviewService>.value(value: preview),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => GoogleAuthService()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CommunityWorkDetailScreen(workId: work.id),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return preview;
  }

  testWidgets(
    'swiping the landscape preview down hands it to the mini player',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final service = CommunityService();
      final work = service.works.firstWhere((w) => !w.isShort);
      final preview = await openDetail(tester, service, work);
      final area = find.byKey(const Key('communityDetailSwipeToMini'));
      expect(area, findsOneWidget);

      // Upward and short drags leave the detail open.
      await tester.drag(area, const Offset(0, -160));
      await tester.pumpAndSettle();
      await tester.drag(area, const Offset(0, 30));
      await tester.pumpAndSettle();
      expect(preview.work, isNull);
      expect(find.byType(CommunityWorkDetailScreen), findsOneWidget);

      await tester.drag(area, const Offset(0, 160));
      await tester.pumpAndSettle();
      expect(preview.work?.id, work.id);
      // No player answered (a test surface), so it starts at the beginning
      // and plays, as a mini player opened from the list does.
      expect(preview.startSeconds, isNull);
      expect(preview.startPlaying, isTrue);
      expect(find.byType(CommunityWorkDetailScreen), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a portrait work has no swipe to the mini player', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final work = service.works.firstWhere((w) => w.isShort);
    await openDetail(tester, service, work);
    expect(find.byKey(const Key('communityDetailPlayer')), findsOneWidget);
    expect(find.byKey(const Key('communityDetailSwipeToMini')), findsNothing);
  });

  testWidgets('a made-for-kids work has no swipe to the mini player', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final work = service.works.firstWhere((w) => !w.isShort);
    // 開くときの更新でキッズ向けと分かった作品（サーバーが取り直した値）。
    service.applyRefreshedMadeForKids(work.id, true);
    final preview = await openDetail(tester, service, work);
    // 詳細画面のまま通常再生はできるが、スワイプの受け口は無い。
    expect(find.byKey(const Key('communityDetailPlayer')), findsOneWidget);
    expect(find.byKey(const Key('communityDetailSwipeToMini')), findsNothing);

    // 下へ送ってもミニプレイヤーへは行かず、詳細が開いたまま。
    await tester.drag(
      find.byKey(const Key('communityDetailPlayer')),
      const Offset(0, 160),
    );
    await tester.pumpAndSettle();
    expect(preview.work, isNull);
    expect(find.byType(CommunityWorkDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('show() keeps the start position and play state it was given', () {
    final preview = CommunityPreviewService();
    final work = CommunityService().works.first;
    preview.show(work, startSeconds: 12.5, playing: false);
    expect(preview.startSeconds, 12.5);
    expect(preview.startPlaying, isFalse);
    // Opening from a list starts over and plays.
    preview.show(work);
    expect(preview.startSeconds, isNull);
    expect(preview.startPlaying, isTrue);
  });
}
