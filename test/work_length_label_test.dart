// 作品の一覧の長さは、作品詳細の再生の時間と同じ値（実際のコマの数÷fps、
// 小数1桁）。
//
// 利用者の動きで見つかった（2026-12-01）：コマを複製して121コマ（12fps）に
// なった作品が、一覧では「11秒」（切り上げ）、作品詳細では「10.1s」と
// 食い違っていた。
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations_fr.dart';
import 'package:niarim/l10n/app_localizations_ja.dart';
import 'package:niarim/utils/work_length_label.dart';

void main() {
  String length(int frames, int fps, [String locale = 'ja']) =>
      formatWorkLength(
        frames: frames,
        fps: fps,
        savedSeconds: 99,
        localeName: locale,
      );

  test('the length is the real frames over fps, to one decimal', () {
    expect(length(121, 12), '10.1');
    expect(length(120, 12), '10');
    expect(length(6, 12), '0.5');
    expect(length(1, 24), '0');
    expect(length(3, 24), '0.1');
    // 作品詳細の再生の時間（toStringAsFixed(1)）と同じ数。
    for (var frames = 1; frames <= 400; frames++) {
      for (final fps in const [8, 12, 15, 24, 30, 60]) {
        expect(
          double.parse(length(frames, fps).replaceAll(',', '')),
          double.parse((frames / fps).toStringAsFixed(1)),
          reason: '$frames frames at $fps fps',
        );
      }
    }
  });

  test('works whose frames are not known yet keep the saved seconds', () {
    expect(length(0, 12), '99');
  });

  test('the card text uses the language’s decimal mark', () {
    expect(
      AppLocalizationsJa().homeProjectMeta(12, length(121, 12)),
      '12fps · 10.1秒',
    );
    expect(
      AppLocalizationsFr().homeProjectMeta(12, length(121, 12, 'fr')),
      '12 i/s · 10,1 s',
    );
  });
}
