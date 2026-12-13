import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/custom_scatter_settings.dart';
import 'package:niarim/screens/timeline/widgets/custom_scatter_params.dart';

void main() {
  testWidgets('scatter params show every control in Japanese', (tester) async {
    tester.view.physicalSize = const Size(420, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    CustomScatterSettings? changed;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: CustomScatterParams(
              settings: const CustomScatterSettings(),
              onChanged: (s) => changed = s,
              colorRow: const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('画像を選ぶ'), findsOneWidget);
    expect(find.text('密度（数）'), findsOneWidget);
    expect(find.text('明滅'), findsOneWidget);
    expect(find.text('ゆらぎ'), findsOneWidget);
    expect(find.text('寿命（フレーム、0で無限）'), findsOneWidget);
    expect(find.byKey(const ValueKey('scatterSavePreset')), findsOneWidget);
    expect(find.byKey(const ValueKey('scatterExportCard')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('scatterFlip')));
    await tester.pump();
    expect(changed?.flipRandom, 1);
  });
}
