import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/config/accent_text_theme.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/l10n/reward_unlock_labels.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/grouped_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 契約状態の画面の特典の行の高さを測る。目標は 72px。
/// 行は `GroupedSheet` の中の `ListTile`（title + subtitle）で、画面側では
/// `minVerticalPadding: 16` と `BoxConstraints(minHeight: 72)` を指定して
/// いる。`minVerticalPadding: 16` だけだと ListTile の compat mode で
/// 高さが「題＋補足＋上下の余白」になり実測 69px になるため、最低 72px で
/// 行を 72px に固定する（文字が大きくなれば伸びる）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'language': 'ja'});
  });

  Future<Size> measureRow(WidgetTester tester) async {
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (context) => MaterialApp(
            theme: context.watch<ThemeService>().themeData,
            locale: const Locale('ja'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (context) {
                final l10n = AppLocalizations.of(context)!;
                final reward = RewardUnlockLabels.of(context);
                return Scaffold(
                  body: GroupedSheet(
                    children: [
                      ConstrainedBox(
                        // 画面と同じ作り（membership_benefits_screen.dart）。
                        constraints: const BoxConstraints(minHeight: 72),
                        child: ListTile(
                          minVerticalPadding: 16,
                          leading: Icon(
                            Icons.verified_outlined,
                            color: AccentTextTheme.of(context),
                          ),
                          title: Text(reward['toneCurve']),
                          subtitle: Text(
                            l10n.rewardNavigationMembershipPeriod(
                              DateTime(2026, 12, 1, 9, 41),
                              DateTime(2026, 12, 8, 9, 41),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return tester.getSize(find.byType(ListTile));
  }

  testWidgets('benefit row is 72px tall', (tester) async {
    final size = await measureRow(tester);
    debugPrint('benefit row size=$size');
    expect(size.height, 72.0);
  });
}
