import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/widgets/irodori_voice_tutorial_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tutorial pages swipe and recording starts only at the end', (
    tester,
  ) async {
    var copyCalls = 0;
    var recordingCalls = 0;
    await tester.view.setPhysicalSize(const Size(900, 1600));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showIrodoriVoiceTutorialDialog(
                context,
                onCopyScript: () => copyCalls++,
                onStartRecording: () => recordingCalls++,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('1｜まず知っておくこと'), findsOneWidget);
    expect(find.byKey(const ValueKey('irodoriTutorialStartRecording')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('irodoriTutorialNext')));
    await tester.pumpAndSettle();
    expect(find.text('2｜録音する場所を整える'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-700, 0));
    await tester.pumpAndSettle();
    expect(find.text('3｜マイクとの距離・話し方'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('irodoriTutorialNext')));
    await tester.pumpAndSettle();
    expect(find.text('4｜見本のセリフを読む'), findsOneWidget);
    await tester.tap(find.text('台本をコピー'));
    expect(copyCalls, 1);

    await tester.tap(find.byKey(const ValueKey('irodoriTutorialNext')));
    await tester.pumpAndSettle();
    expect(find.textContaining('5｜何秒・何文録ればいい？'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('irodoriTutorialStartRecording')));
    await tester.pumpAndSettle();
    expect(recordingCalls, 1);
    expect(find.byType(Dialog), findsNothing);
  });
}
