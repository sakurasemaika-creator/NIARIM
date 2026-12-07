// 操作の記録中に出る「操作記録停止」の浮かぶボタンは、キャンバスの上のほかの
// 窓（フォーカスの窓）と同じく影を付けない（所有者の依頼、2026-12-04「黒くて
// 太い縁取りは消してください」。以前は elevation 8 の影で、testの画像では黒い
// 太い縁に見えた）。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/widgets/custom_automation_manager_sheet.dart';

void main() {
  testWidgets('the stop-recording pill has no shadow', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Stack(
            children: [CustomAutomationRecordingStopButton(onStop: () {})],
          ),
        ),
      ),
    );
    final pill = find.descendant(
      of: find.byType(CustomAutomationRecordingStopButton),
      matching: find.byType(PhysicalShape),
    );
    final shapes = tester.widgetList<PhysicalShape>(pill);
    expect(shapes, isNotEmpty);
    for (final shape in shapes) {
      expect(shape.elevation, 0);
    }
    final models = tester.widgetList<PhysicalModel>(
      find.descendant(
        of: find.byType(CustomAutomationRecordingStopButton),
        matching: find.byType(PhysicalModel),
      ),
    );
    for (final model in models) {
      expect(model.elevation, 0);
    }
    final theme = Theme.of(
      tester.element(find.byType(CustomAutomationRecordingStopButton)),
    );
    final surface = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(CustomAutomationRecordingStopButton),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(surface.color, theme.colorScheme.surface);
  });
}
