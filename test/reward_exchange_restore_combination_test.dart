// オパール・特典の交換のタブは、開くたびに何も選んでいない状態から始まり、
// 「前回の組み合わせを復元」で前回の特典と利用期間を同じようにチェックする
// （所有者の依頼、2026-12-02「特典交換はデフォルトは毎回リセットされるけど
// 前回の組み合わせを復元するボタンをタップしたら同じ組み合わせがチェック
// されるようにしましょう。」）。
//
// 前回の組み合わせ＝交換のタブで最後にチェックしていた空でない組み合わせ。
// 交換したとき（確かめのダイアログで交換を選んだとき）と、何かをチェック
// したままタブ・画面を離れたときに、ログインしているアカウントごとにこの
// 端末へ残す。
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:niarim/engine/niatra_serializer.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/coin_benefit_price_proposal.dart';
import 'package:niarim/models/coin_unlock_quote.dart';
import 'package:niarim/screens/rewards/coin_benefits_screen.dart';
import 'package:niarim/screens/rewards/reward_unlock_screen.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/reward_exchange_combination_store.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/utils/coin_duration_label.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/cut_controls.dart';
import 'helpers/load_app_fonts.dart';
import 'helpers/text_fit_problems.dart';

const _accountId = 'restore-test-account';
const _savedKey = '${RewardExchangeCombinationStore.keyPrefix}$_accountId';

class _Account implements GoogleSignInAccount {
  @override
  String get id => _accountId;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends GoogleAuthService {
  @override
  final GoogleSignInAccount account = _Account();
}

class _Api extends CommunityApi {
  _Api(super.client);

  int balance = 600000;
  final redeemed = <List<String>>[];

  int _price(List<String> targets, String duration, int quantity) {
    final period = CoinUnlockDuration(
      quantity,
      CoinDurationUnit.values.byName(duration),
    );
    return targets.fold<int>(
      0,
      (sum, name) =>
          sum +
          CoinBenefitPriceCatalog.cost(
            CoinUnlockTarget.values.byName(name),
            period,
          ),
    );
  }

  @override
  Future<Map<String, dynamic>> myRewardState() async => {
    'balanceCoins': balance,
    'redemptionEnabled': true,
    'individualRedemptionEnabled': true,
    'entitlements': <Object>[],
  };

  @override
  Future<Map<String, dynamic>> fullPremiumCoinQuote({int months = 1}) async => {
    'enabled': false,
  };

  @override
  Future<Map<String, dynamic>> selectedBenefitCoinQuote({
    required List<String> targets,
    required String duration,
    required int quantity,
  }) async {
    final price = _price(targets, duration, quantity);
    return {
      'enabled': true,
      'priceCoins': price,
      'catalogPriceCoins': price,
      'priceVersion': CoinBenefitPriceCatalog.version,
    };
  }

  @override
  Future<Map<String, dynamic>> redeemSelectedBenefitCoins({
    required List<String> targets,
    required String duration,
    required int quantity,
    required String requestId,
    required String priceVersion,
  }) async {
    redeemed.add(targets);
    balance -= _price(targets, duration, quantity);
    return {'redeemed': true};
  }
}

class _Harness {
  _Harness(this.tester, this.locale);

  final WidgetTester tester;
  final Locale locale;
  final client = NiarimApiClient(baseUrl: 'https://example.invalid');
  late final api = _Api(client);
  final auth = _Auth();
  final premium = PremiumService();
  final settings = SettingsService();
  late final community = CommunityService(api: api);
  final shot = GlobalKey();

  AppLocalizations get l10n => lookupAppLocalizations(locale);

  Future<void> open({
    Size size = const Size(360, 800),
    double scale = 1,
    Widget home = const CoinBenefitsScreen(),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    premium.bindGoogleAuth(auth);
    final theme = ThemeService().themeDataFor(locale);
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<GoogleAuthService>.value(value: auth),
            ChangeNotifierProvider<CommunityService>.value(value: community),
            ChangeNotifierProvider<PremiumService>.value(value: premium),
            ChangeNotifierProvider<SettingsService>.value(value: settings),
          ],
          child: MaterialApp(
            theme: theme,
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: home,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    premium.dispose();
    settings.dispose();
    community.dispose();
    auth.dispose();
    client.close();
  }

  Finder get list => find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .hitTestable()
      .first;

  Finder get restore => find.byKey(const Key('rewardRestoreLastCombination'));

  Finder tile(CoinUnlockTarget target) =>
      find.byKey(ValueKey('rewardFeature_${target.name}'));

  Future<void> top() async {
    await tester.scrollUntilVisible(
      find.byKey(const Key('rewardWalletCard')),
      -400,
      scrollable: list,
    );
    await tester.pumpAndSettle();
  }

  /// The list from its very start (the wallet at the top).
  Future<void> start() async {
    tester.state<ScrollableState>(list).position.jumpTo(0);
    await tester.pumpAndSettle();
  }

  Future<void> reveal(Finder finder) async {
    await tester.scrollUntilVisible(finder, 200, scrollable: list);
    await tester.pumpAndSettle();
    // Under the tab bar: bring the whole row into view.
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tap(CoinUnlockTarget target) async {
    await top();
    await reveal(tile(target));
    await tester.tap(tile(target));
    await tester.pumpAndSettle();
  }

  /// What is ticked, row by row from the top.
  Future<Set<CoinUnlockTarget>> ticked() async {
    await top();
    final out = <CoinUnlockTarget>{};
    for (final target in const [
      CoinUnlockTarget.fullPremium,
      CoinUnlockTarget.endCardEdit,
      CoinUnlockTarget.watermark,
      CoinUnlockTarget.toneCurve,
      CoinUnlockTarget.levelAdjustment,
      CoinUnlockTarget.unlimitedDuration,
      CoinUnlockTarget.customAutomation,
      CoinUnlockTarget.projectListAds,
      CoinUnlockTarget.canvasAds,
      CoinUnlockTarget.timelineAds,
      CoinUnlockTarget.processingAds,
      CoinUnlockTarget.allAds,
    ]) {
      await reveal(tile(target));
      final box = tester.widget<Checkbox>(
        find.descendant(of: tile(target), matching: find.byType(Checkbox)),
      );
      if (box.value == true) out.add(target);
    }
    await top();
    return out;
  }

  Future<String> duration() async {
    await top();
    final label = find.descendant(
      of: find.byKey(const Key('rewardDurationButton')),
      matching: find.bySubtype<Text>(),
    );
    return tester.widget<Text>(label).data!;
  }

  Future<void> chooseDays(int days) async {
    await top();
    await tester.tap(find.byKey(const Key('rewardDurationButton')));
    await tester.pumpAndSettle();
    // The groups: hours, days, weeks, months.
    await tester.tap(find.byType(ExpansionTile).at(1));
    await tester.pumpAndSettle();
    final row = find.byKey(ValueKey('rewardDuration_day_$days'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  Future<String> total() async {
    final total = find.byKey(const Key('rewardTotalCoins'));
    await reveal(total);
    final text = tester.widget<Text>(total).data!;
    await top();
    return text;
  }

  Future<void> showTab(int index) async {
    final tabs = find.descendant(
      of: find.byType(TabBar),
      matching: find.byType(Tab),
    );
    await tester.tap(tabs.at(index));
    await tester.pumpAndSettle();
  }

  Future<Map<String, Object?>?> saved() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_savedKey);
    return raw == null ? null : jsonDecode(raw) as Map<String, Object?>;
  }

  Future<void> capture(String name) async {
    final render =
        shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await render.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    await tester.runAsync(() async {
      final dir = Directory('build/reward-restore-combination')
        ..createSync(recursive: true);
      await File('${dir.path}/$name.png').writeAsBytes(bytes!);
    });
  }
}

String _expectedTotal(
  AppLocalizations l10n,
  Iterable<CoinUnlockTarget> targets,
  CoinUnlockDuration duration,
) => l10n.coinAmount(
  targets.fold<int>(
    0,
    (sum, target) => sum + CoinBenefitPriceCatalog.cost(target, duration),
  ),
);

void main() {
  const ja = Locale('ja');
  const twoDays = CoinUnlockDuration(2, CoinDurationUnit.day);

  tearDown(SharedPreferences.resetStatic);

  testWidgets('the exchange starts with nothing chosen each time; the button '
      'chooses the last combination and its period again, with the same '
      'total', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final h = _Harness(tester, ja);
    addTearDown(tester.view.reset);
    await h.open();

    // Nothing remembered yet: nothing ticked, no button.
    expect(await h.ticked(), isEmpty);
    expect(h.restore, findsNothing);

    await h.chooseDays(2);
    await h.tap(CoinUnlockTarget.toneCurve);
    await h.tap(CoinUnlockTarget.levelAdjustment);
    expect(await h.ticked(), {
      CoinUnlockTarget.toneCurve,
      CoinUnlockTarget.levelAdjustment,
    });
    final ticked = await h.total();
    expect(
      ticked,
      _expectedTotal(h.l10n, const [
        CoinUnlockTarget.toneCurve,
        CoinUnlockTarget.levelAdjustment,
      ], twoDays),
    );
    // While what is ticked is the remembered combination, no button.
    expect(h.restore, findsNothing);

    // Leave the tab and come back: nothing chosen, the period is back to
    // the first one, and the combination is kept.
    await h.showTab(1);
    expect(await h.saved(), {
      'targets': ['toneCurve', 'levelAdjustment'],
      'duration': 'day',
      'quantity': 2,
    });
    await h.showTab(2);
    expect(await h.ticked(), isEmpty);
    expect(
      await h.duration(),
      coinUnlockDurationLabel(
        h.l10n,
        const CoinUnlockDuration(1, CoinDurationUnit.hour),
      ),
    );
    expect(h.restore, findsOneWidget);
    expect(
      find.descendant(
        of: h.restore,
        matching: find.text(h.l10n.rewardUnlockRestoreLast),
      ),
      findsOneWidget,
    );

    await tester.tap(h.restore);
    await tester.pumpAndSettle();
    expect(await h.ticked(), {
      CoinUnlockTarget.toneCurve,
      CoinUnlockTarget.levelAdjustment,
    });
    expect(await h.duration(), coinUnlockDurationLabel(h.l10n, twoDays));
    expect(await h.total(), ticked);
    // Everything came back: no notice, and the button goes.
    expect(find.text(h.l10n.rewardUnlockRestorePartial), findsNothing);
    expect(h.restore, findsNothing);
    // The review lists the restored items like ticked ones.
    final review = find.byKey(const Key('rewardOverlapPreviewButton'));
    await h.reveal(review);
    expect(tester.widget<OutlinedButton>(review).onPressed, isNotNull);

    // Changing the choice brings the button back.
    await h.tap(CoinUnlockTarget.levelAdjustment);
    await h.top();
    expect(h.restore, findsOneWidget);
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('exchanging keeps the combination, and leaving with nothing '
      'chosen keeps the one before', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final h = _Harness(tester, ja);
    addTearDown(tester.view.reset);
    await h.open();

    await h.tap(CoinUnlockTarget.watermark);
    final redeem = find.byKey(const Key('rewardRedeemButton'));
    await h.reveal(redeem);
    await tester.tap(redeem);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ),
    );
    await tester.pumpAndSettle();
    expect(h.api.redeemed, [
      ['watermark'],
    ]);
    // Kept when exchanged, before leaving the tab.
    expect(await h.saved(), {
      'targets': ['watermark'],
      'duration': 'hour',
      'quantity': 1,
    });
    await h.top();
    expect(h.restore, findsNothing);

    // Untick and leave with nothing chosen: the exchanged one stays.
    await h.tap(CoinUnlockTarget.watermark);
    await h.showTab(1);
    await h.showTab(2);
    expect((await h.saved())!['targets'], ['watermark']);
    expect(h.restore, findsOneWidget);
    await tester.tap(h.restore);
    await tester.pumpAndSettle();
    expect(await h.ticked(), {CoinUnlockTarget.watermark});
    expect(tester.takeException(), isNull);
    await h.close();
  });

  testWidgets('benefits that can no longer be chosen are left out with a '
      'notice; with none left the button is not shown', (tester) async {
    SharedPreferences.setMockInitialValues({
      _savedKey: jsonEncode({
        'targets': ['toneCurve', 'communityPostQuota', 'retiredBenefit'],
        'duration': 'week',
        'quantity': 1,
      }),
    });
    final h = _Harness(tester, ja);
    addTearDown(tester.view.reset);
    await h.open();
    expect(await h.ticked(), isEmpty);
    expect(h.restore, findsOneWidget);
    await tester.tap(h.restore);
    await tester.pump();
    expect(find.text(h.l10n.rewardUnlockRestorePartial), findsOneWidget);
    await tester.pumpAndSettle();
    expect(await h.ticked(), {CoinUnlockTarget.toneCurve});
    expect(
      await h.duration(),
      coinUnlockDurationLabel(
        h.l10n,
        const CoinUnlockDuration(1, CoinDurationUnit.week),
      ),
    );
    expect(
      await h.total(),
      _expectedTotal(h.l10n, const [
        CoinUnlockTarget.toneCurve,
      ], const CoinUnlockDuration(1, CoinDurationUnit.week)),
    );
    await h.close();

    // Only benefits that cannot be chosen: nothing to restore.
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({
      _savedKey: jsonEncode({
        'targets': ['communityPostQuota', 'retiredBenefit'],
        'duration': 'hour',
        'quantity': 1,
      }),
    });
    final h2 = _Harness(tester, ja);
    await h2.open();
    expect(h2.restore, findsNothing);
    await h2.close();
  });

  testWidgets('the combination survives a restart, is kept when the screen '
      'is closed, and is per account', (tester) async {
    SharedPreferences.setMockInitialValues({
      // Another account's combination is not offered.
      '${RewardExchangeCombinationStore.keyPrefix}someone-else': jsonEncode({
        'targets': ['canvasAds'],
        'duration': 'hour',
        'quantity': 3,
      }),
      // A broken saved value is ignored.
      '${RewardExchangeCombinationStore.keyPrefix}broken': '{not json',
    });
    final h = _Harness(tester, ja);
    addTearDown(tester.view.reset);
    await h.open();
    expect(h.restore, findsNothing);
    await h.tap(CoinUnlockTarget.canvasAds);
    await h.tap(CoinUnlockTarget.timelineAds);
    // Closing the screen with something chosen keeps it.
    await h.close();

    final prefs = await SharedPreferences.getInstance();
    final values = {for (final key in prefs.getKeys()) key: prefs.get(key)!};
    expect(jsonDecode(values[_savedKey]! as String), {
      'targets': ['canvasAds', 'timelineAds'],
      'duration': 'hour',
      'quantity': 1,
    });

    // A new start of the app reads it from the saved preferences.
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues(values);
    final again = _Harness(tester, ja);
    await again.open();
    expect(await again.ticked(), isEmpty);
    expect(again.restore, findsOneWidget);
    await tester.tap(again.restore);
    await tester.pumpAndSettle();
    expect(await again.ticked(), {
      CoinUnlockTarget.canvasAds,
      CoinUnlockTarget.timelineAds,
    });
    await again.close();
  });

  test('the saved combination is this device\'s record, not moved by the '
      'settings transfer', () {
    expect(
      NiatraSerializer.deviceRecordPrefixes,
      contains(RewardExchangeCombinationStore.keyPrefix),
    );
  });

  testWidgets('the button fits on narrow screens and large text in every '
      'language', (tester) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.reset);
    for (final locale in AppLocalizations.supportedLocales) {
      for (final width in const [320.0, 360.0]) {
        for (final scale in const [1.0, 1.3, 2.0]) {
          final where = '${locale.toLanguageTag()} ${width}px x$scale';
          SharedPreferences.resetStatic();
          SharedPreferences.setMockInitialValues({
            _savedKey: jsonEncode({
              'targets': ['toneCurve', 'levelAdjustment'],
              'duration': 'day',
              'quantity': 2,
            }),
          });
          final h = _Harness(tester, locale);
          await h.open(size: Size(width, 760), scale: scale);
          expect(h.restore, findsOneWidget, reason: where);
          await tester.ensureVisible(h.restore);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: where);
          final rect = tester.getRect(h.restore);
          expect(rect.left, greaterThanOrEqualTo(0), reason: where);
          expect(rect.right, lessThanOrEqualTo(width), reason: where);
          expect(rect.height, greaterThanOrEqualTo(48), reason: where);
          final cut = cutControls(
            tester,
          ).where((line) => line.contains('rewardRestoreLastCombination'));
          expect(cut, isEmpty, reason: '$where: $cut');
          // The label is drawn inside the button, not cut, not in the
          // middle of a word.
          final labels = tester.renderObjectList<RenderBox>(
            find.descendant(
              of: h.restore,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Text &&
                    (w.data ?? w.textSpan?.toPlainText())?.replaceAll(
                          RegExp('[\u2060\u200B]'),
                          '',
                        ) ==
                        h.l10n.rewardUnlockRestoreLast,
              ),
            ),
          );
          expect(labels, isNotEmpty, reason: where);
          for (final box in labels) {
            final label = box.localToGlobal(Offset.zero) & box.size;
            expect(
              rect.contains(label.topLeft) &&
                  rect.contains(label.bottomRight - const Offset(0.5, 0.5)),
              isTrue,
              reason: '$where: label $label outside $rect',
            );
          }
          for (final paragraph in tester.renderObjectList<RenderParagraph>(
            find.descendant(of: h.restore, matching: find.byType(RichText)),
          )) {
            expect(textFitProblems(paragraph), isEmpty, reason: where);
          }
          await h.close();
        }
      }
    }
  });

  testWidgets('a page kept while another tab is shown starts again with '
      'nothing chosen when its tab is left', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final h = _Harness(tester, ja);
    addTearDown(tester.view.reset);
    // The page stays built whichever tab is chosen (as a kept page would).
    await h.open(
      home: const DefaultTabController(
        length: 2,
        initialIndex: 1,
        child: Scaffold(
          appBar: TabBar(
            tabs: [
              Tab(text: 'A'),
              Tab(text: 'B'),
            ],
          ),
          body: RewardUnlockScreen(embedded: true, tabIndex: 1),
        ),
      ),
    );
    await h.chooseDays(3);
    await h.tap(CoinUnlockTarget.customAutomation);
    await h.top();
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();
    expect(await h.ticked(), isEmpty);
    expect(
      await h.duration(),
      coinUnlockDurationLabel(
        h.l10n,
        const CoinUnlockDuration(1, CoinDurationUnit.hour),
      ),
    );
    expect(await h.saved(), {
      'targets': ['customAutomation'],
      'duration': 'day',
      'quantity': 3,
    });
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(h.restore, findsOneWidget);
    await tester.tap(h.restore);
    await tester.pumpAndSettle();
    expect(await h.ticked(), {CoinUnlockTarget.customAutomation});
    expect(
      await h.duration(),
      coinUnlockDurationLabel(
        h.l10n,
        const CoinUnlockDuration(3, CoinDurationUnit.day),
      ),
    );
    await h.close();
  });

  testWidgets('photographs the exchange tab with the button at 360px', (
    tester,
  ) async {
    await loadAppFonts(tester);
    addTearDown(tester.view.reset);
    debugDisableShadows = false;
    SharedPreferences.setMockInitialValues({
      _savedKey: jsonEncode({
        'targets': ['toneCurve', 'levelAdjustment'],
        'duration': 'day',
        'quantity': 2,
      }),
    });
    final h = _Harness(tester, ja);
    await h.open(size: const Size(360, 800));
    await h.start();
    expect(h.restore, findsOneWidget);
    await h.capture('ja_360_button');
    await tester.tap(h.restore);
    await tester.pumpAndSettle();
    // Tall enough to show the ticked rows under the period.
    tester.view.physicalSize = const Size(360, 1500);
    await tester.pumpAndSettle();
    await h.start();
    await h.capture('ja_360_restored');
    await h.close();
    debugDisableShadows = true;
  });
}
