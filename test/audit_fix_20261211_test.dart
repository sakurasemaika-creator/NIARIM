import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/services/palette_service.dart';
import 'package:niarim/widgets/fallback_back_button.dart';
import 'package:niarim/widgets/last_saved_label.dart';
import 'package:niarim/widgets/unsaved_changes_guard.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('ja'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void main() {
  test('パレットの色は削除しても元の位置へ戻せる（取り消し）', () async {
    SharedPreferences.setMockInitialValues({});
    final palette = PaletteService();
    await palette.init();
    final id = palette.activePalette!.id;
    await palette.addColorToPalette(id, 0xFF112233);
    await palette.addColorToPalette(id, 0xFF445566);
    await palette.addColorToPalette(id, 0xFF778899);
    await palette.removeColorFromPalette(id, 1);
    expect(palette.activePalette!.colors, [0xFF112233, 0xFF778899]);
    await palette.insertColorIntoPalette(id, 1, 0xFF445566);
    expect(palette.activePalette!.colors, [0xFF112233, 0xFF445566, 0xFF778899]);
    // 範囲外の位置でも末尾へ入る。
    await palette.insertColorIntoPalette(id, 99, 0xFF000000);
    expect(palette.activePalette!.colors.last, 0xFF000000);
  });

  testWidgets('最終保存の時刻がHH:MMで出て、更新に追随する', (tester) async {
    final savedAt = ValueNotifier<DateTime?>(DateTime(2026, 12, 11, 9, 5));
    await tester.pumpWidget(
      _app(Scaffold(body: LastSavedLabel(savedAt: savedAt))),
    );
    expect(find.text('最終保存 09:05'), findsOneWidget);
    savedAt.value = DateTime(2026, 12, 11, 23, 59);
    await tester.pump();
    expect(find.text('最終保存 23:59'), findsOneWidget);
    savedAt.value = null;
    await tester.pump();
    expect(find.byKey(const Key('lastSavedLabel')), findsNothing);
  });

  testWidgets('最終保存は幅に入らないとき省略記号で切らず出さない', (tester) async {
    final savedAt = ValueNotifier<DateTime?>(DateTime(2026, 12, 11, 9, 5));
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: SizedBox(width: 40, child: LastSavedLabel(savedAt: savedAt)),
        ),
      ),
    );
    // 「最終保存 0…」のような切れた表示は出ない（読み上げでは全部読める）。
    expect(find.byKey(const Key('lastSavedLabel')), findsNothing);
    expect(find.textContaining('…'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('未保存の破棄確認はキャンセルで残り、破棄でtrueを返す', (tester) async {
    bool? result;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () async {
                result = await showUnsavedChangesDiscardDialog(context);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('保存していない変更があります'), findsOneWidget);
    await tester.tap(find.byKey(const Key('unsavedChangesKeepEditing')));
    await tester.pumpAndSettle();
    expect(result, isFalse);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unsavedChangesDiscard')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('履歴が無い画面の戻るはフォールバック先へ行く', (tester) async {
    final router = GoRouter(
      initialLocation: '/detail',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) =>
              const Scaffold(body: Text('home', key: Key('homePage'))),
        ),
        GoRoute(
          path: '/detail',
          builder: (_, _) =>
              const Scaffold(appBar: _FallbackAppBar(), body: Text('detail')),
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('homePage')), findsOneWidget);
  });
}

class _FallbackAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _FallbackAppBar();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
    leading: const FallbackBackButton(fallbackPath: '/home'),
    title: const Text('detail'),
  );
}
