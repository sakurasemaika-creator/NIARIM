import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_work_description.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/settings_service.dart';

void main() {
  testWidgets('スマホ縦画面の作品詳細は概要欄・3ボタン・コメント・フラグ系2項目の順', (tester) async {
    SharedPreferences.setMockInitialValues({});
    const description = '静かな海辺の朝を、コマずつ手描きしました。';
    CommunityWorkDescription.debugDescriptionBuilder = (_) => description;
    addTearDown(() => CommunityWorkDescription.debugDescriptionBuilder = null);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final service = CommunityService();
    addTearDown(service.dispose);
    // フラグ系2項目（公開状態・AI画像・AI動画使用）は自分の作品にだけ
    // 出るので、自分の作品で並びを見る。
    final work = service.works.firstWhere(
      (w) =>
          w.authorId == kDummySelfAuthorId &&
          w.tags.isNotEmpty &&
          w.projectFrameCount > 0,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => GoogleAuthService()),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityWorkDetailScreen(workId: work.id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    double topOf(Finder finder) => tester.getTopLeft(finder.first).dy;
    final titleTop = topOf(find.text(work.title));
    final authorTop = topOf(find.text(work.authorName));
    final metadataTop = topOf(find.text('${work.projectFrameCount}f'));
    final tagTop = topOf(find.text(work.tags.first));
    final descriptionTop = topOf(find.text(description));

    expect(authorTop, greaterThan(titleTop));
    expect(metadataTop, greaterThan(authorTop));
    expect(tagTop, greaterThan(metadataTop));
    expect(descriptionTop, greaterThan(tagTop));

    // コメントはブックマーク／おすすめ／「YouTubeでみる」の3ボタンより
    // 下、フラグ系2項目はコメントよりさらに下の一番下。
    final bookmarkTop = topOf(find.text('ブックマーク'));
    final youtubeTop = topOf(find.text('YouTubeでみる'));
    final commentsTop = topOf(find.text('YouTubeのコメントを見る'));
    final visibilityTop = topOf(find.text('作品広場での公開状態'));
    final aiSwitchTop = topOf(
      find.byKey(const ValueKey('communityDetailAiImageVideoSwitch')),
    );
    expect(bookmarkTop, greaterThan(descriptionTop));
    expect(youtubeTop, greaterThan(bookmarkTop));
    expect(commentsTop, greaterThan(youtubeTop));
    expect(visibilityTop, greaterThan(commentsTop));
    expect(aiSwitchTop, greaterThan(visibilityTop));
    expect(tester.takeException(), isNull);
  });
}
