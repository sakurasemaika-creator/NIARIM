import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/settings/irodori_voice_setup_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('cancelling the public-distribution warning does not export', (
    tester,
  ) async {
    var exportCalls = 0;
    int? exportResult = -1;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                exportResult = await runIrodoriProfileExportAfterConsent<int>(
                  context,
                  exportProfile: () async {
                    exportCalls++;
                    return 42;
                  },
                );
              },
              child: const Text('Export profile'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Export profile'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('irodoriProfileExportWarningDialog')),
      findsOneWidget,
    );
    expect(find.textContaining('公開版APK/AAB'), findsOneWidget);
    expect(find.textContaining('すべての利用者'), findsOneWidget);

    await tester.tap(find.byKey(const Key('irodoriProfileExportCancelButton')));
    await tester.pumpAndSettle();

    expect(exportCalls, 0);
    expect(exportResult, isNull);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('profile export starts only after explicit confirmation', (
    tester,
  ) async {
    var exportCalls = 0;
    int? exportResult;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                exportResult = await runIrodoriProfileExportAfterConsent<int>(
                  context,
                  exportProfile: () async {
                    exportCalls++;
                    return 42;
                  },
                );
              },
              child: const Text('Export profile'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Export profile'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('irodoriProfileExportConfirmButton')),
    );
    await tester.pumpAndSettle();

    expect(exportCalls, 1);
    expect(exportResult, 42);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
