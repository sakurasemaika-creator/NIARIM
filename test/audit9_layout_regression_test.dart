// 順位9/9 レイアウト監査の回帰テスト。
//
// PCホーム上部バーの表示切替セグメント（タイル/詳細・大/中/小）は、
// ボタンの面が48pxなのに切り取り（SegmentedButtonの枠）が44pxで、
// 下4pxが切れて描かれていた（fr/es・1440pxで実測）。面と枠が一致し、
// 下端も押せることを確かめる。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/cut_controls.dart';
import 'package:niarim/widgets/playback_controls.dart';

import 'helpers/home_keyboard_harness.dart';
import 'package:niarim/widgets/spaced_segmented_button.dart';

void main() {
  for (final language in ['ja', 'fr', 'es']) {
    testWidgets('$language PC home view segment is not cut', (tester) async {
      final home = await HomeKeyboardHarness.open(
        tester,
        language: language,
        size: const Size(1440, 900),
        works: 2,
        prefs: {'force_pc_mode': 1},
      );
      expect(find.byKey(const Key('homeViewModeSegment')), findsOneWidget);
      final cut = cutControls(
        tester,
      ).where((c) => c.contains('TextButton')).toList();
      expect(cut, isEmpty, reason: cut.join('\n'));

      // 下端2pxの所を押しても切り替わる（切れた帯が死んでいない）。
      final sizeSegment = find.byKey(const Key('homeViewSizeSegment'));
      final rect = tester.getRect(sizeSegment);
      expect(rect.height, greaterThanOrEqualTo(44));
      String selected() => tester
          .widget<SpacedSegmentedButton<dynamic>>(sizeSegment)
          .selected
          .toString();
      final before = selected();
      await tester.tapAt(Offset(rect.right - 20, rect.bottom - 2));
      await home.settle();
      final after = selected();
      expect(after, isNot(before));
    });
  }

  // 320px画面（余白を引いて288px）でも再生ボタンが44pxを割らない。
  testWidgets('transport buttons keep 44px at 288px bar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 288,
              child: PlaybackTransportBar(
                playing: false,
                onStart: () {},
                onBack: () {},
                onPlayPause: () {},
                onForward: () {},
                onEnd: () {},
                startTooltip: 'start',
                backTooltip: 'back',
                playTooltip: 'play',
                pauseTooltip: 'pause',
                forwardTooltip: 'forward',
                endTooltip: 'end',
                currentTime: const Text('0.0s'),
                totalTime: const Text('12.0s'),
              ),
            ),
          ),
        ),
      ),
    );
    for (final icon in [
      Icons.skip_previous,
      Icons.fast_rewind,
      Icons.fast_forward,
      Icons.skip_next,
    ]) {
      final button = find.ancestor(
        of: find.byIcon(icon),
        matching: find.byType(IconButton),
      );
      expect(tester.getSize(button).width, greaterThanOrEqualTo(44));
    }
  });
}
