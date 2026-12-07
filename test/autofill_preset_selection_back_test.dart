// 自動塗り設定の一覧で設定を長押しして選んでいる間は、端末の「戻る」・
// 上部バーの「←」・Escで選ぶのを終えて画面に残る（ホームと同じ）。以前は
// 「戻る」で画面ごと閉じて設定の一覧へ戻り、Escは何もしなかった
// （所有者への説明で見つけた、2026-12-02）。選んでいないときの「戻る」は
// 今までどおり画面を閉じる。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/screens/autofill/autofill_preset_screen.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('back and Esc end choosing presets and keep the screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    const preset = AutofillPreset(id: 'back-test', name: 'Back test preset');
    final providers = (await tester.runAsync(buildAppProviders))!;
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: Text('below')),
        ),
      ),
    );
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const AutofillPresetScreen()),
    );
    await tester.pumpAndSettle();
    final service = tester
        .element(find.byType(AutofillPresetScreen))
        .read<AutofillPresetService>();
    await service.addPreset(preset);
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('en'));
    final row = find.widgetWithText(ListTile, preset.name);
    // Choosing shows the actions on the chosen presets (duplicate, …).
    final choosing = find.byTooltip(l10n.commonDuplicate);

    Future<void> choose() async {
      await tester.ensureVisible(row);
      await tester.longPress(row);
      await tester.pumpAndSettle();
      expect(choosing, findsOneWidget, reason: 'long press starts choosing');
    }

    // The system back.
    await choose();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AutofillPresetScreen), findsOneWidget);
    expect(choosing, findsNothing);

    // The app bar's back.
    await choose();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(AutofillPresetScreen), findsOneWidget);
    expect(choosing, findsNothing);

    // Esc.
    await choose();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(AutofillPresetScreen), findsOneWidget);
    expect(choosing, findsNothing);

    // Not choosing: back leaves the screen as before.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AutofillPresetScreen), findsNothing);
    expect(find.text('below'), findsOneWidget);
  });
}
