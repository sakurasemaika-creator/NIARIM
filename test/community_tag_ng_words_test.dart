import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/community_error_text.dart';
import 'package:niarim/screens/community/community_work_settings_screen.dart';
import 'package:niarim/services/api/niarim_api_models.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  CommunityWork ownWork(CommunityService service) =>
      service.worksByAuthor(kDummySelfAuthorId, includeHidden: true).first;

  test('NGワード登録で該当タグがロック済みも外れ、追加・改名が弾かれる', () async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    addTearDown(service.dispose);
    final work = ownWork(service);
    await service.addTag(work.id, '作画');
    await service.addTag(work.id, '荒らしタグ');
    await service.toggleTagLock(work.id, '荒らしタグ');
    expect(service.byId(work.id)!.lockedTags, contains('荒らしタグ'));

    expect(await service.addTagNgWord(work.id, ' #荒らし '), isTrue);
    final after = service.byId(work.id)!;
    expect(after.tagNgWords, ['荒らし']);
    expect(after.tags, isNot(contains('荒らしタグ')));
    expect(after.lockedTags, isNot(contains('荒らしタグ')));
    expect(after.tags, contains('作画'));

    // 追加も改名先も弾かれ、理由コードが残る。
    expect(await service.addTag(work.id, 'x荒らしy'), isFalse);
    expect(service.lastError?.code, 'TAG_NG_WORD_BLOCKED');
    expect(await service.renameTag(work.id, '作画', '荒らし作画'), isFalse);
    expect(service.byId(work.id)!.tags, contains('作画'));

    // 重複登録は何もしない。外せばまた付けられる。
    expect(await service.addTagNgWord(work.id, '荒らし'), isNull);
    expect(await service.removeTagNgWord(work.id, '荒らし'), isTrue);
    expect(service.byId(work.id)!.tagNgWords, isEmpty);
    expect(await service.addTag(work.id, '荒らしタグ'), isTrue);
  });

  test('他者の作品にはNGワードを登録できず、照合は大小文字と先頭#を無視する', () async {
    SharedPreferences.setMockInitialValues({});
    final service = CommunityService();
    addTearDown(service.dispose);
    final other = service.works.firstWhere(
      (w) => w.authorId != kDummySelfAuthorId,
    );
    expect(await service.addTagNgWord(other.id, 'foo'), isNull);
    expect(CommunityService.tagContainsNgWord('#xFOOy', ['Foo']), isTrue);
    expect(CommunityService.tagContainsNgWord('clean', ['Foo']), isFalse);
    expect(CommunityService.normalizeTagNgWord(' ＃ Foo '), 'Foo');
    expect(CommunityService.normalizeTagNgWord(' # '), '');
  });

  test('ApiWorkはNGワード一覧の有無を区別し、エラー文言が7言語そろう', () {
    Map<String, dynamic> json(Object? ng) => {
      'workId': 'vid00000001',
      'authorId': 'Nauthor',
      'title': 't',
      'postedAt': '2026-08-01T12:00:00Z',
      'tags': <String>[],
      'lockedTags': <String>[],
      'tagNgWords': ?ng,
    };
    expect(ApiWork.fromJson(json(null)).tagNgWords, isNull);
    expect(
      ApiWork.fromJson(json(null)).toCommunityWork().tagNgWordsKnown,
      isFalse,
    );
    final owner = ApiWork.fromJson(json(['荒らし']));
    expect(owner.tagNgWords, ['荒らし']);
    expect(owner.toCommunityWork().tagNgWordsKnown, isTrue);
    expect(ApiWork.fromJson(json(<String>[])).tagNgWords, isEmpty);

    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = lookupAppLocalizations(locale);
      expect(l10n.communityWorkTagNgWordsTitle, isNotEmpty);
      expect(
        l10n.communityWorkTagNgWordsHint(CommunityService.maxTagNgWordsPerWork),
        contains('${CommunityService.maxTagNgWordsPerWork}'),
      );
      expect(
        communityApiErrorCodeText(l10n, 'TAG_NG_WORD_BLOCKED'),
        l10n.communityErrorTagNgWordBlocked,
      );
      // 運営共通NGは作者NGと別コード・別文言（7言語とも空でない）。
      expect(l10n.communityErrorOperatorNgBlocked, isNotEmpty);
      expect(
        communityApiErrorCodeText(l10n, 'OPERATOR_NG_BLOCKED'),
        l10n.communityErrorOperatorNgBlocked,
      );
      expect(
        communityApiErrorCodeText(l10n, 'TAG_NG_WORD_LIMIT_EXCEEDED'),
        contains('${CommunityService.maxTagNgWordsPerWork}'),
      );
    }
  });

  testWidgets('作品設定からNGワードを追加・削除できる', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = CommunityService();
    addTearDown(service.dispose);
    final work = ownWork(service);
    await service.addTag(work.id, '荒らしタグ');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommunityService>.value(value: service),
          ChangeNotifierProvider(create: (_) => SettingsService()),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommunityWorkSettingsScreen(workId: work.id),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(find.text(l10n.communityWorkTagNgWordsTitle), findsOneWidget);
    expect(find.text(l10n.communityWorkTagNgWordsEmpty), findsOneWidget);

    final addButton = find.byKey(const Key('communityWorkTagNgWordAdd'));
    await tester.ensureVisible(addButton);
    await tester.pumpAndSettle();
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('communityWorkTagNgWordInput')),
      '荒らし',
    );
    await tester.tap(find.byKey(const Key('communityWorkTagNgWordSave')));
    await tester.pumpAndSettle();

    expect(service.byId(work.id)!.tagNgWords, ['荒らし']);
    expect(service.byId(work.id)!.tags, isNot(contains('荒らしタグ')));
    expect(
      find.byKey(const ValueKey('communityWorkTagNgWord-荒らし')),
      findsOneWidget,
    );

    final deleteButton = find.byKey(
      const ValueKey('communityWorkTagNgWordDelete-荒らし'),
    );
    await tester.ensureVisible(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    expect(find.text(l10n.communityRemoveTagNgWordConfirm), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, l10n.commonDelete));
    await tester.pumpAndSettle();
    expect(service.byId(work.id)!.tagNgWords, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
