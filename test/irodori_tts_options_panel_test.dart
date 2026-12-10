import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/screens/timeline/widgets/irodori_tts_options_panel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Irodori v5 panel emits supported defaults and acting tags', (
    tester,
  ) async {
    final speechText = TextEditingController(
      text: 'こんにちは、どうしたの？',
    );
    IrodoriTtsSynthesisOptions? latest;

    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                TextField(controller: speechText),
                IrodoriTtsOptionsPanel(
                  speechTextController: speechText,
                  onChanged: (value) => latest = value,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(latest, isNotNull);
    expect(latest!.parameters['voice'], 'niarim_fixed_voice');
    expect(latest!.parameters['language'], 'ja');
    expect(latest!.parameters['steps'], 40);
    expect(latest!.parameters['speed'], isNull);
    expect(latest!.parameters['cfg_guidance_mode'], 'independent');
    expect(latest!.parameters.containsKey('voice_caption'), isFalse);
    expect(latest!.parameters.containsKey('cfg_scale_voice_caption'), isFalse);

    final instruction = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText?.contains('話し方・演技') == true,
    );
    await tester.ensureVisible(instruction);
    await tester.enterText(instruction, '明るく元気に、少し早口で');
    await tester.pump();
    expect(latest!.parameters['instructions'], '明るく元気に、少し早口で');
    expect(latest!.parameters.containsKey('cfg_scale_instructions'), isTrue);

    speechText.value = TextEditingValue(
      text: 'こんにちは',
      selection: const TextSelection(baseOffset: 0, extentOffset: 5),
    );
    final whisper = find.widgetWithText(ActionChip, 'whisper');
    await tester.ensureVisible(whisper);
    await tester.tap(whisper);
    await tester.pump();
    expect(speechText.text, '<whisper>こんにちは</whisper>');
    expect(latest!.parameters.containsKey('cfg_scale_tag'), isTrue);
    expect(latest!.parameters.containsKey('cfg_min_t_tag'), isTrue);
  });

  testWidgets('voice captions only appear when voice is set to none', (
    tester,
  ) async {
    final speechText = TextEditingController(text: 'こんにちは');
    IrodoriTtsSynthesisOptions? latest;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                TextField(controller: speechText),
                IrodoriTtsOptionsPanel(
                  speechTextController: speechText,
                  onChanged: (value) => latest = value,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final voiceChoice = find.byKey(const Key('irodoriChoice_voice'));
    await tester.ensureVisible(voiceChoice);
    await tester.tap(voiceChoice);
    await tester.pumpAndSettle();
    await tester.tap(find.text('モデルに声を選ばせる').last);
    await tester.pumpAndSettle();

    expect(latest!.parameters['voice'], 'none');
    final caption = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText?.contains('voice_caption') == true,
    );
    expect(caption, findsOneWidget);
    await tester.ensureVisible(caption);
    await tester.enterText(caption, '透明感のある明るい女性の声');
    await tester.pump();
    expect(latest!.parameters['voice_caption'], '透明感のある明るい女性の声');
    expect(latest!.parameters.containsKey('cfg_scale_voice_caption'), isTrue);
  });

  testWidgets('v5 CFG time ranges stay valid when maximum time is reduced', (
    tester,
  ) async {
    final speechText = TextEditingController(text: '<whisper>テスト</whisper>');
    IrodoriTtsSynthesisOptions? latest;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                TextField(controller: speechText),
                IrodoriTtsOptionsPanel(
                  speechTextController: speechText,
                  onChanged: (value) => latest = value,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final instruction = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText?.contains('話し方・演技') == true,
    );
    await tester.ensureVisible(instruction);
    await tester.enterText(instruction, '穏やかに話す');
    await tester.pump();

    final section = find.byKey(const Key('irodoriGuidanceOptions'));
    await tester.ensureVisible(section);
    await tester.tap(section);
    await tester.pumpAndSettle();

    final maxTime = tester.widget<Slider>(
      find.byKey(const Key('irodoriSlider_cfg_max_t')),
    );
    maxTime.onChanged!(0.6);
    await tester.pump();

    expect(latest!.parameters['cfg_max_t'], 0.6);
    expect(latest!.parameters['cfg_min_t_instructions'], 0.6);
    expect(latest!.parameters['cfg_min_t_tag'], 0.6);
    expect(
      (latest!.parameters['cfg_min_t_instructions'] as num) <=
          (latest!.parameters['cfg_max_t'] as num),
      isTrue,
    );
  });
}
