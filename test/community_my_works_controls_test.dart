import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_author_works_screen.dart';
import 'package:niarim/screens/community/community_my_works_screen.dart';
import 'package:niarim/screens/community/community_work_settings_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(CommunityService, GoogleAuthService)> setup(
    WidgetTester tester,
  ) async {
    // Give scrolling settings and tag-edit sheets a realistic vertical
    // viewport. Flutter test defaults to 800x600, which places the delete
    // and add-tag controls just outside the root hit-test bounds.
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final auth = GoogleAuthService();
    await auth.init();
    addTearDown(service.dispose);
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: service),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => PremiumService()),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CommunityMyWorksScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (service, auth);
  }

  testWidgets('long press, select all, bulk hide/show, and clear selection', (
    tester,
  ) async {
    final (service, _) = await setup(tester);
    final works = service.worksByAuthor(
      kDummySelfAuthorId,
      includeHidden: true,
    );
    expect(works, isNotEmpty);
    final firstId = works.first.id;
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.byKey(const Key('communityMyWorksBulkActions')), findsNothing);

    await tester.longPress(
      find.byKey(ValueKey('communityMyWorksRow-$firstId')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('communityMyWorksBulkActions')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Material>(
            find.byKey(const Key('communityMyWorksBulkActions')),
          )
          .elevation,
      0,
    );
    expect(
      find.byKey(ValueKey('communityMyWorksSelect-$firstId')),
      findsOneWidget,
    );
    expect(
      find.byKey(ValueKey('communityMyWorksSettings-$firstId')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('communityMyWorksBulkPublish')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('communityMyWorksBulkHide')), findsOneWidget);
    final hideFinder = find.byKey(const Key('communityMyWorksBulkHide'));
    final hideButton = tester.widget<FilledButton>(hideFinder);
    final scheme = Theme.of(tester.element(hideFinder)).colorScheme;
    expect(
      hideButton.style!.foregroundColor!.resolve(<WidgetState>{}),
      scheme.onPrimaryContainer,
    );
    expect(hideButton.style!.side!.resolve(<WidgetState>{}), BorderSide.none);

    await tester.tap(find.byKey(const Key('communityMyWorksSelectAll')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('communityMyWorksBulkHide')));
    await tester.pumpAndSettle();
    expect(
      service
          .worksByAuthor(kDummySelfAuthorId, includeHidden: true)
          .every((work) => !work.isNiarimPublished),
      isTrue,
    );
    expect(find.byKey(const Key('communityMyWorksBulkActions')), findsNothing);

    await tester.tap(find.byKey(const Key('communityMyWorksSelectAll')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('communityMyWorksBulkPublish')));
    await tester.pumpAndSettle();
    expect(
      service
          .worksByAuthor(kDummySelfAuthorId, includeHidden: true)
          .every((work) => work.isNiarimPublished),
      isTrue,
    );

    await tester.tap(find.byKey(const Key('communityMyWorksSelectAll')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('communityMyWorksClearSelection')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('communityMyWorksBulkActions')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fr 320px, text x2: bulk buttons become icons and stay one row', (
    tester,
  ) async {
    // DISC159：名前が3〜4行に折れて一括のボタンが高くなり、作品の一覧が約20px
    // の帯になった。入らない幅ではアイコンだけ（名前は吹き出しと読み上げ）。
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final auth = GoogleAuthService();
    await auth.init();
    addTearDown(service.dispose);
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: service),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => PremiumService()),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CommunityMyWorksScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = lookupAppLocalizations(const Locale('fr'));
    final firstId = service
        .worksByAuthor(kDummySelfAuthorId, includeHidden: true)
        .first
        .id;
    final row = find.byKey(ValueKey('communityMyWorksRow-$firstId'));
    // 320px・文字2倍では見出しが高く、最初の行はまだ作られていない。
    await tester.scrollUntilVisible(
      row,
      120,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.longPress(row);
    await tester.pumpAndSettle();
    final bar = find.byKey(const Key('communityMyWorksBulkActions'));
    expect(bar, findsOneWidget);
    expect(
      find.descendant(
        of: bar,
        matching: find.text(l10n.communityMyWorksBulkPublish),
      ),
      findsNothing,
    );
    expect(find.byTooltip(l10n.communityMyWorksBulkPublish), findsOneWidget);
    expect(find.byTooltip(l10n.communityMyWorksBulkHide), findsOneWidget);
    // 一列のボタン（48pxのボタン＋上下の余白）に収まる。
    expect(tester.getSize(bar).height, lessThanOrEqualTo(80));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'wrench opens per-work settings; AI is individual and there is no delete',
    (tester) async {
      final (service, _) = await setup(tester);
      final work = service
          .worksByAuthor(kDummySelfAuthorId, includeHidden: true)
          .first;
      await tester.tap(
        find.byKey(ValueKey('communityMyWorksSettings-${work.id}')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CommunityWorkSettingsScreen), findsOneWidget);
      expect(
        find.byKey(const Key('communityWorkSettingsVisibility')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('communityWorkSettingsAiFlag')),
        findsOneWidget,
      );
      // 投稿の画面と同じ操作の形・同じ名前（以前は作品ごとの設定だけ、
      // 生成AIがチェックボックス、公開が「NIARIM内で公開する」だった）。
      expect(
        tester.widget(find.byKey(const Key('communityWorkSettingsAiFlag'))),
        isA<SwitchListTile>(),
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('communityWorkSettingsVisibility')),
          matching: find.text('作品広場で公開'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('NIARIM内で公開'), findsNothing);
      expect(find.byKey(const Key('communityWorkTagAdd')), findsOneWidget);
      expect(
        find.byKey(const Key('communityMyWorksBulkActions')),
        findsNothing,
      );

      final before = work.containsGenerativeAiImageOrVideo;
      await tester.tap(find.byKey(const Key('communityWorkSettingsAiFlag')));
      await tester.pumpAndSettle();
      expect(service.byId(work.id)!.containsGenerativeAiImageOrVideo, !before);

      // A posted work cannot be deleted in NIARIM (owner decision
      // 2026-12-04); turning off its visibility takes it off the plaza.
      expect(
        find.byKey(const Key('communityWorkSettingsDelete')),
        findsNothing,
      );
      expect(find.textContaining('削除しますか'), findsNothing);
      final help = find.textContaining('「作品広場で公開」をオフ');
      await tester.scrollUntilVisible(
        help,
        120,
        scrollable: find
            .descendant(
              of: find.byType(CommunityWorkSettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(help, findsOneWidget);
      expect(service.byId(work.id), isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the YouTube Studio button opens that video in Studio', (
    tester,
  ) async {
    final launched = <String>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'launch') {
        launched.add((call.arguments as Map)['url'] as String);
        return true;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    // The button needs the server (Studio manages the owner's real video).
    final requests = <http.Request>[];
    final community = CommunityService(
      api: CommunityApi(
        NiarimApiClient(
          baseUrl: 'https://example.invalid',
          tokenProvider: () async => 'owner',
          maxGetRetries: 0,
          httpClient: MockClient((request) async {
            requests.add(request);
            return http.Response(
              jsonEncode({
                'authorId': 'owner',
                'works': [
                  {
                    'workId': 'studioVideo',
                    'authorId': 'owner',
                    'title': 'Studio fixture',
                    'postedAt': '2026-10-21T00:00:00Z',
                    'isNiarimPublished': true,
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }),
        ),
      ),
    );
    await community.loadOwnWorks();
    addTearDown(community.dispose);
    expect(community.byId('studioVideo'), isNotNull);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: community),
          ChangeNotifierProvider(create: (_) => SettingsService()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: const CommunityWorkSettingsScreen(workId: 'studioVideo'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final studio = find.byKey(const Key('communityWorkSettingsYoutubeStudio'));
    await tester.ensureVisible(studio);
    await tester.pumpAndSettle();
    await tester.tap(studio);
    await tester.pumpAndSettle();
    expect(launched, [
      'https://studio.youtube.com/video/${Uri.encodeComponent('studioVideo')}/edit',
    ]);
    // Opening Studio leaves the work and the settings screen as they were,
    // and sends nothing but reads to the server.
    expect(find.byType(CommunityWorkSettingsScreen), findsOneWidget);
    expect(community.byId('studioVideo'), isNotNull);
    expect(requests.where((r) => r.method != 'GET'), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('owner can add, edit, lock, unlock and remove work tags', (
    tester,
  ) async {
    final (service, _) = await setup(tester);
    final work = service
        .worksByAuthor(kDummySelfAuthorId, includeHidden: true)
        .first;
    await tester.tap(
      find.byKey(ValueKey('communityMyWorksSettings-${work.id}')),
    );
    await tester.pumpAndSettle();
    final add = find.byKey(const Key('communityWorkTagAdd'));
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('communityWorkTagInput')),
      '追加テスト',
    );
    await tester.tap(find.byKey(const Key('communityWorkTagSave')));
    await tester.pumpAndSettle();
    expect(service.byId(work.id)!.tags, contains('追加テスト'));

    await tester.tap(find.byKey(const Key('communityWorkTagText-追加テスト')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('communityWorkTagInput')),
      '編集済み',
    );
    await tester.tap(find.byKey(const Key('communityWorkTagSave')));
    await tester.pumpAndSettle();
    expect(service.byId(work.id)!.tags, contains('編集済み'));
    expect(service.byId(work.id)!.tags, isNot(contains('追加テスト')));

    await tester.tap(find.byKey(const Key('communityWorkTagLock-編集済み')));
    await tester.pumpAndSettle();
    expect(service.byId(work.id)!.lockedTags, contains('編集済み'));
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const Key('communityWorkTagDelete-編集済み')),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const Key('communityWorkTagLock-編集済み')));
    await tester.pumpAndSettle();
    expect(service.byId(work.id)!.lockedTags, isNot(contains('編集済み')));
    final ja = lookupAppLocalizations(const Locale('ja'));
    await tester.tap(find.byKey(const Key('communityWorkTagDelete-編集済み')));
    await tester.pumpAndSettle();
    // 削除前に確認が出て、取り消すとタグは残る。
    expect(find.text(ja.communityTagDeleteConfirm), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, ja.commonCancel),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.byId(work.id)!.tags, contains('編集済み'));
    await tester.tap(find.byKey(const Key('communityWorkTagDelete-編集済み')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.byId(work.id)!.tags, isNot(contains('編集済み')));
  });

  testWidgets('my public works page button appears directly under Post', (
    tester,
  ) async {
    await setup(tester);
    final post = find.byKey(const Key('communityMyWorksPostButton'));
    final page = find.byKey(const Key('communityMyWorksViewAuthorPage'));
    expect(tester.getRect(post).bottom, lessThan(tester.getRect(page).top));
    await tester.tap(page);
    await tester.pumpAndSettle();
    expect(find.byType(CommunityAuthorWorksScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the work grid is full width on PC, the account card is not', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    final auth = GoogleAuthService();
    await auth.init();
    addTearDown(service.dispose);
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: service),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(create: (_) => CommunityPreviewService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => PremiumService()),
        ],
        child: const MaterialApp(
          locale: Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityMyWorksScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 一覧（CustomScrollView）は画面の幅いっぱい。
    expect(tester.getSize(find.byType(CustomScrollView)).width, 1600);
    // アカウントカードの「投稿する」は本文カラムの幅（1600px幅では
    // 960px以下。2026-12-21に段階的に広げた）に収まる。
    final post = tester.getRect(
      find.byKey(const Key('communityMyWorksPostButton')),
    );
    expect(post.width, lessThanOrEqualTo(960));
    expect(tester.takeException(), isNull);
  });
}
