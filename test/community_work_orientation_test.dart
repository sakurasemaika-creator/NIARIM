// 作品広場の横画面・縦画面は、投稿のときに動画の縦横比から選んだ側が初めから
// 選ばれていて、間違えたときは作品の管理（作品ごとの設定）で選び直せる
// （所有者の判断、2026-12-01「間違って選んでしまった時のために作品管理から
// それぞれの動画のフラグを設定する画面でも画面縦横設定再設定できるように」）。
// サーバーが側を受け取らない（前の版のサーバー）ときは、黙って元に戻さず、
// 変えられなかったと知らせる。
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_orientation.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_error_text.dart';
import 'package:niarim/screens/community/community_my_works_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/widgets/spaced_segmented_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l10n = lookupAppLocalizations(const Locale('ja'));

  testWidgets('the work settings move a work to the other side', (
    tester,
  ) async {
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
    final work = service
        .worksByAuthor(kDummySelfAuthorId, includeHidden: true)
        .firstWhere((w) => !w.isShort);
    await tester.tap(
      find.byKey(ValueKey('communityMyWorksSettings-${work.id}')),
    );
    await tester.pumpAndSettle();

    final sideSwitch = find.byKey(const Key('communityWorkOrientationSwitch'));
    Set<CommunityOrientation> selected() => tester
        .widget<SpacedSegmentedButton<CommunityOrientation>>(sideSwitch)
        .selected;
    await tester.ensureVisible(sideSwitch);
    expect(find.text(l10n.communityOrientationTitle), findsOneWidget);
    expect(selected(), {CommunityOrientation.landscape});

    await tester.tap(
      find.byKey(const Key('communityWorkOrientation-portrait')),
    );
    await tester.pumpAndSettle();
    expect(service.byId(work.id)!.isShort, isTrue);
    expect(selected(), {CommunityOrientation.portrait});

    await tester.tap(
      find.byKey(const Key('communityWorkOrientation-landscape')),
    );
    await tester.pumpAndSettle();
    expect(service.byId(work.id)!.isShort, isFalse);
    expect(tester.takeException(), isNull);
  });

  group('with a server', () {
    late List<Map<String, dynamic>> sent;

    CommunityService serviceAnswering({required bool savesSide}) {
      sent = [];
      return CommunityService(
        api: CommunityApi(
          NiarimApiClient(
            baseUrl: 'https://niarim.invalid',
            maxGetRetries: 0,
            tokenProvider: () async => 'id-token',
            httpClient: MockClient((request) async {
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              sent.add({'call': '${request.method} ${request.url.path}'});
              sent.last.addAll(body);
              final isShort = savesSide ? body['isShort'] == true : false;
              return http.Response(
                jsonEncode({
                  'work': {
                    'workId': 'abcdefghijk',
                    'authorId': 'Nposter',
                    'title': 'My film',
                    'postedAt': '2026-12-01T00:00:00Z',
                    'isShort': isShort,
                    'isNiarimPublished': true,
                  },
                }),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }),
          ),
        ),
      );
    }

    test('sends the side and takes the server’s answer', () async {
      SharedPreferences.setMockInitialValues({});
      final service = serviceAnswering(savesSide: true);
      addTearDown(service.dispose);
      final work = await service.setWorkOrientation('abcdefghijk', true);
      expect(sent, [
        {'call': 'PATCH /works/abcdefghijk', 'isShort': true},
      ]);
      expect(work.isShort, isTrue);
      expect(service.byId('abcdefghijk')!.isShort, isTrue);
    });

    test('a server that keeps the side says it was not changed', () async {
      SharedPreferences.setMockInitialValues({});
      final service = serviceAnswering(savesSide: false);
      addTearDown(service.dispose);
      await expectLater(
        service.setWorkOrientation('abcdefghijk', true),
        throwsA(isA<CommunityOrientationNotSavedException>()),
      );
      // The work shows what the server holds, not the side asked for.
      expect(service.byId('abcdefghijk')!.isShort, isFalse);
      expect(
        communityErrorText(l10n, const CommunityOrientationNotSavedException()),
        l10n.communityErrorOrientationNotSaved,
      );
    });
  });
}
