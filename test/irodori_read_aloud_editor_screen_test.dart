import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/irodori_read_aloud_labels.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final locale in const [
    Locale('ja'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('ko'),
    Locale('zh'),
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  ]) {
    testWidgets('Irodori read-aloud editor labels exist for $locale', (
      tester,
    ) async {
      late IrodoriReadAloudLabels labels;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          home: Builder(
            builder: (context) {
              labels = IrodoriReadAloudLabels.of(context);
              return Scaffold(
                body: Column(
                  children: [
                    Text(labels.editorTitle),
                    Text(labels.charactersTitle),
                    Text(labels.addCharacter),
                    Text(labels.speechOptionsTitle),
                    Text(labels.previewButton),
                    Text(labels.saveSpeechOptions),
                  ],
                ),
              );
            },
          ),
        ),
      );
      expect(labels.editorTitle, isNotEmpty);
      expect(labels.charactersTitle, isNotEmpty);
      expect(labels.addCharacter, isNotEmpty);
      expect(labels.speechOptionsTitle, isNotEmpty);
      expect(labels.previewButton, isNotEmpty);
      expect(labels.saveSpeechOptions, isNotEmpty);
      expect(find.text(labels.editorTitle), findsOneWidget);
    });
  }
}
