// 無料会員には、書き出し・処理中（作品の書き出し・連番・フィルターの一括・
// 自動塗りの一括・自動操作・メイキングの書き出し）の間もバナー広告を出す。
//
// 以前はリリースのビルドだけ、どのダイアログ（処理中のダイアログも）が出ても
// 画面の上のバナーを隠し、処理中のダイアログの中の正方形の広告も出さなかった
// （デバッグのビルドとtestでは出ていたので気づかれなかった）。リリースの決まりは
// `topBannerAllowed(releaseBuild: true)`で確かめる。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
// The ad events the SDK sends from Android are encoded with this codec.
// ignore: implementation_imports
import 'package:google_mobile_ads/src/ad_instance_manager.dart'
    show AdMessageCodec;
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/services/ad_modal_visibility_observer.dart';
import 'package:niarim/services/ad_placement_policy.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/widgets/ad_banner_mock_widget.dart';
import 'package:niarim/widgets/ad_live_slot_widget.dart';
import 'package:niarim/widgets/ad_processing_scope.dart';
import 'package:niarim/widgets/progress_dialog.dart';
import 'package:provider/provider.dart';

class _Free extends PremiumService {
  @override
  bool get isPremium => false;
}

class _Member extends PremiumService {
  @override
  bool get isPremium => true;
}

/// Not a member, with the processing ads removed by an opal perk.
class _ProcessingAdsPerk extends PremiumService {
  @override
  bool isServerCoinBenefitActive(String benefit) => benefit == 'processingAds';
}

/// Ads that may be requested (consent done), as on a free user's phone.
class _Ads extends AdvertisingService {
  _Ads({required super.premiumService});

  @override
  bool get shouldShowAds =>
      !premiumService.isPremium &&
      !premiumService.isServerCoinBenefitActive('allAds');
}

class _NoFill extends LoadAdError {
  _NoFill() : super(3, 'com.google.android.gms.ads', 'No fill.', null);
}

const _adsChannel = 'plugins.flutter.io/google_mobile_ads';
final _adsCodec = StandardMethodCodec(AdMessageCodec());

const _banner = Key('fixed-banner-ad-mock');
const _rectangle = Key('medium-rectangle-ad-mock');

Widget _app({
  required PremiumService premium,
  required Widget home,
  required String path,
  AdvertisingService? ads,
}) {
  final observer = adModalVisibilityObserver;
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<PremiumService>.value(value: premium),
      if (ads != null)
        ChangeNotifierProvider<AdvertisingService>.value(value: ads),
    ],
    child: MaterialApp(
      locale: const Locale('ja'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      navigatorObservers: [observer],
      // The app's own arrangement (lib/app.dart), with the release rules.
      builder: (context, child) => ListenableBuilder(
        listenable: Listenable.merge([
          observer.hidesBanner,
          observer.pageTaskRunning,
        ]),
        builder: (context, _) => AdPersistentRootFrame(
          route: path,
          allowBanner: topBannerAllowed(
            path: path,
            hasLocalContent: true,
            pageTaskRunning: observer.pageTaskRunning.value,
            popupHidesBanner: observer.hidesBanner.value,
            releaseBuild: true,
          ),
          child: child!,
        ),
      ),
      home: home,
    ),
  );
}

/// Lets the observer and the banner frame catch up (each waits a frame).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pumpAndSettle();
    await tester.pump();
  }
}

class _Launcher extends StatelessWidget {
  const _Launcher();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => const ProgressDialog(title: '書き出し中', progress: 0.4),
          ),
          child: const Text('export'),
        ),
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (dialog) => AlertDialog(
              content: const Text('confirm'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: const Text('ok'),
                ),
              ],
            ),
          ),
          child: const Text('ask'),
        ),
      ],
    ),
  );
}

/// The making screen's export: the progress is on the page, no popup.
class _PageTask extends StatefulWidget {
  const _PageTask();

  @override
  State<_PageTask> createState() => _PageTaskState();
}

class _PageTaskState extends State<_PageTask> {
  bool _exporting = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        TextButton(
          onPressed: () => setState(() => _exporting = !_exporting),
          child: const Text('toggle'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (page) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.pop(page),
                  child: const Text('back'),
                ),
              ),
            ),
          ),
          child: const Text('open'),
        ),
        if (_exporting)
          const AdProcessingScope(child: LinearProgressIndicator(value: 0.3)),
      ],
    ),
  );
}

void _bigScreen(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Future<void> _closePopup(WidgetTester tester) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
  navigator.pop();
  await _settle(tester);
}

void main() {
  test('the release rule keeps the banner for processing only', () {
    bool allowed(
      String path, {
      bool pageTask = false,
      bool popupHides = false,
      bool release = true,
    }) => topBannerAllowed(
      path: path,
      hasLocalContent: true,
      pageTaskRunning: pageTask,
      popupHidesBanner: popupHides,
      releaseBuild: release,
    );

    // A progress popup over the canvas / timeline: the banner stays.
    expect(allowed('/canvas/1'), isTrue);
    expect(allowed('/timeline/1'), isTrue);
    // An alert / confirmation popup: release builds hide it (debug does not).
    expect(allowed('/canvas/1', popupHides: true), isFalse);
    expect(allowed('/canvas/1', popupHides: true, release: false), isTrue);
    // The making screen has no banner, except while its export runs.
    expect(allowed('/making/1'), isFalse);
    expect(allowed('/making/1', pageTask: true), isTrue);
    expect(allowed('/making/1', pageTask: true, popupHides: true), isFalse);
    // The export screen carries the ad in its progress popup instead.
    expect(allowed('/export/1'), isFalse);
    // Screens that never show a banner stay so without a task.
    expect(allowed('/settings'), isFalse);
    expect(allowed('/premium'), isFalse);
  });

  test('release builds no longer drop the processing ads', () {
    // The rectangle in the progress popup used to return nothing in release.
    final mock = File(
      'lib/widgets/ad_banner_mock_widget.dart',
    ).readAsStringSync();
    final rectangle = mock.substring(
      mock.indexOf('class _AdMediumRectangleMockWidgetState'),
    );
    expect(rectangle, isNot(contains('kReleaseMode')));
    // The app's banner decision goes through the rule tested above (it used
    // to hide the banner under any popup in release).
    final app = File('lib/app.dart').readAsStringSync();
    expect(app, contains('allowBanner: topBannerAllowed('));
    expect(app, isNot(contains('!adModalVisibilityObserver.isModalVisible')));
    // Every progress popup and the making export mark their wait.
    expect(
      File('lib/widgets/progress_dialog.dart').readAsStringSync(),
      contains('AdProcessingScope('),
    );
    expect(
      File('lib/screens/project/making_screen.dart').readAsStringSync(),
      contains('AdProcessingScope('),
    );
    expect(
      File('lib/screens/canvas/canvas_screen.dart').readAsStringSync(),
      contains('AdProcessingScope('),
    );
  });

  testWidgets('a progress popup keeps the banner, other popups hide it', (
    tester,
  ) async {
    _bigScreen(tester);
    await tester.pumpWidget(
      _app(premium: _Free(), path: '/canvas/1', home: const _Launcher()),
    );
    await _settle(tester);
    expect(find.byKey(_banner), findsOneWidget);

    await tester.tap(find.text('export'));
    await _settle(tester);
    expect(adModalVisibilityObserver.isModalVisible.value, isTrue);
    expect(adModalVisibilityObserver.hidesBanner.value, isFalse);
    expect(find.byKey(_banner), findsOneWidget);
    // The popup carries its own ad too, and the barrier does not cover the
    // banner (the banner is above the navigator).
    expect(find.byKey(_rectangle), findsOneWidget);
    expect(
      tester.getRect(find.byType(AlertDialog)).top,
      greaterThanOrEqualTo(tester.getRect(find.byKey(_banner)).bottom),
    );
    final barrier = find.byWidgetPredicate(
      (widget) => widget is ModalBarrier && widget.dismissible == false,
    );
    expect(
      tester.getRect(barrier.last).top,
      greaterThanOrEqualTo(tester.getRect(find.byKey(_banner)).bottom),
    );

    await _closePopup(tester);
    expect(adModalVisibilityObserver.isModalVisible.value, isFalse);
    expect(find.byKey(_banner), findsOneWidget);

    await tester.tap(find.text('ask'));
    await _settle(tester);
    expect(adModalVisibilityObserver.hidesBanner.value, isTrue);
    expect(find.byKey(_banner), findsNothing);

    await tester.tap(find.text('ok'));
    await _settle(tester);
    expect(adModalVisibilityObserver.hidesBanner.value, isFalse);
    expect(find.byKey(_banner), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('members and the processing perk see no ad while waiting', (
    tester,
  ) async {
    _bigScreen(tester);
    for (final (premium, banner) in <(PremiumService, bool)>[
      (_Member(), false),
      // The perk removes the popup's ad; the screen's banner is its own.
      (_ProcessingAdsPerk(), true),
    ]) {
      await tester.pumpWidget(
        _app(premium: premium, path: '/canvas/1', home: const _Launcher()),
      );
      await _settle(tester);
      await tester.tap(find.text('export'));
      await _settle(tester);
      expect(find.byType(ProgressDialog), findsOneWidget);
      expect(find.byKey(_rectangle), findsNothing);
      expect(find.byKey(_banner), banner ? findsOneWidget : findsNothing);
      await _closePopup(tester);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('the making export brings the banner while it runs', (
    tester,
  ) async {
    _bigScreen(tester);
    await tester.pumpWidget(
      _app(premium: _Free(), path: '/making/1', home: const _PageTask()),
    );
    await _settle(tester);
    expect(find.byKey(_banner), findsNothing);

    await tester.tap(find.text('toggle'));
    await _settle(tester);
    expect(adModalVisibilityObserver.pageTaskRunning.value, isTrue);
    expect(find.byKey(_banner), findsOneWidget);

    // Another page over it: that page does not inherit the task's banner.
    await tester.tap(find.text('open'));
    await _settle(tester);
    expect(adModalVisibilityObserver.pageTaskRunning.value, isFalse);
    expect(find.byKey(_banner), findsNothing);
    await tester.tap(find.text('back'));
    await _settle(tester);
    expect(find.byKey(_banner), findsOneWidget);

    await tester.tap(find.text('toggle'));
    await _settle(tester);
    expect(adModalVisibilityObserver.pageTaskRunning.value, isFalse);
    expect(find.byKey(_banner), findsNothing);

    // A member never sees it.
    await tester.pumpWidget(
      _app(premium: _Member(), path: '/making/1', home: const _PageTask()),
    );
    await _settle(tester);
    await tester.tap(find.text('toggle'));
    await _settle(tester);
    expect(adModalVisibilityObserver.pageTaskRunning.value, isTrue);
    expect(find.byKey(_banner), findsNothing);
    await tester.tap(find.text('toggle'));
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a free user\'s progress popup requests the real rectangle ad, '
      'and gives the room back when none comes', (tester) async {
    _bigScreen(tester);
    final messenger = tester.binding.defaultBinaryMessenger;
    final loads = <(int, String)>[];
    messenger.setMockMessageHandler(_adsChannel, (message) async {
      final call = _adsCodec.decodeMethodCall(message);
      if (call.method == 'loadBannerAd') {
        final arguments = call.arguments as Map;
        loads.add((arguments['adId'] as int, arguments['adUnitId'] as String));
      }
      return _adsCodec.encodeSuccessEnvelope(null);
    });
    addTearDown(() => messenger.setMockMessageHandler(_adsChannel, null));

    final premium = _Free();
    await tester.pumpWidget(
      _app(
        premium: premium,
        ads: _Ads(premiumService: premium),
        path: '/export/1',
        home: const _Launcher(),
      ),
    );
    await _settle(tester);
    // The export screen itself has no banner.
    expect(find.byType(AdMobLiveSlot), findsNothing);

    await tester.tap(find.text('export'));
    await _settle(tester);
    final slot = find.descendant(
      of: find.byType(ProgressDialog),
      matching: find.byType(AdMobLiveSlot),
    );
    expect(slot, findsOneWidget);
    expect(tester.widget<AdMobLiveSlot>(slot).rectangle, isTrue);
    expect(loads, hasLength(1));
    expect(loads.single.$2, isNotEmpty);
    // The room is kept while it loads.
    expect(tester.getSize(slot), const Size(300, 250));

    await messenger.handlePlatformMessage(
      _adsChannel,
      _adsCodec.encodeMethodCall(
        MethodCall('onAdEvent', {
          'adId': loads.single.$1,
          'eventName': 'onAdFailedToLoad',
          'loadAdError': _NoFill(),
        }),
      ),
      (_) {},
    );
    await _settle(tester);
    expect(tester.getSize(slot), Size.zero);
    expect(find.text('書き出し中'), findsOneWidget);

    await _closePopup(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('members get no rectangle ad request at all', (tester) async {
    _bigScreen(tester);
    final messenger = tester.binding.defaultBinaryMessenger;
    var requests = 0;
    messenger.setMockMessageHandler(_adsChannel, (message) async {
      requests++;
      return _adsCodec.encodeSuccessEnvelope(null);
    });
    addTearDown(() => messenger.setMockMessageHandler(_adsChannel, null));
    for (final premium in <PremiumService>[_Member(), _ProcessingAdsPerk()]) {
      await tester.pumpWidget(
        _app(
          premium: premium,
          ads: _Ads(premiumService: premium),
          path: '/export/1',
          home: const _Launcher(),
        ),
      );
      await _settle(tester);
      await tester.tap(find.text('export'));
      await _settle(tester);
      expect(find.byType(ProgressDialog), findsOneWidget);
      expect(find.byType(AdMobLiveSlot), findsNothing);
      await _closePopup(tester);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    expect(requests, 0);
  });
}
