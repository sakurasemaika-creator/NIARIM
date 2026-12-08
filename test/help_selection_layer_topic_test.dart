import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/help/help_screen.dart';

/// The selection layer has its own help entry (item 21): opening Help on
/// the '選択レイヤー' topic shows that entry alone, opened, in every language.
void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('the selection layer topic opens its own entry in $locale', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HelpScreen(initialTopic: '選択レイヤー'),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(tester.element(find.byType(Scaffold)))!;
      expect(l10n.helpSelectionLayerDesc, isNot(contains('︙')));
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, isEmpty);
      // The entry alone, opened.
      final tiles = tester.widgetList<ExpansionTile>(
        find.byType(ExpansionTile),
      );
      expect(tiles, hasLength(1));
      expect(tiles.single.initiallyExpanded, isTrue);
      expect(find.text(l10n.helpSelectionLayerTitle), findsOneWidget);
      expect(find.text(l10n.helpSelectionLayerDesc), findsOneWidget);
    });
  }
}
