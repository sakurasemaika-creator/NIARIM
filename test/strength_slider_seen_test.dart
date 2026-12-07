// 指先・ぼかし・モザイクの度合いスライダーを初めて開いた既読フラグは、
// ツールごとに SharedPreferences へ残り、アプリを再起動しても残る
// （2回目以降は自動展開しないためのもの。所有者の決定、2026-12-07）。
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('strength slider seen flag survives a restart', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();
    addTearDown(settings.dispose);
    await tester.runAsync(settings.init);
    expect(settings.strengthSliderSeen('finger'), isFalse);
    expect(settings.strengthSliderSeen('blur'), isFalse);
    expect(settings.strengthSliderSeen('mosaic'), isFalse);

    await tester.runAsync(() => settings.rememberStrengthSliderSeen('finger'));
    expect(settings.strengthSliderSeen('finger'), isTrue);
    expect(settings.strengthSliderSeen('blur'), isFalse);

    // 起動し直しても、開いたツールだけ既読のまま。
    final reopened = SettingsService();
    addTearDown(reopened.dispose);
    await tester.runAsync(reopened.init);
    expect(reopened.strengthSliderSeen('finger'), isTrue);
    expect(reopened.strengthSliderSeen('blur'), isFalse);
    expect(reopened.strengthSliderSeen('mosaic'), isFalse);
    expect(tester.takeException(), isNull);
  });
}
