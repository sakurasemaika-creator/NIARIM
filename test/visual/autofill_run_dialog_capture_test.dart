// 自動塗り実行ダイアログの実画面キャプチャ（2026-12-25）。
// 「従来の自動塗り／まとめて塗り分け」の2択が無くなり、
// 塗り方と実行対象だけが選べることを撮って確かめる。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/timeline/widgets/autofill_run_dialog.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/keep_together_text.dart';

import '../helpers/load_app_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture autofill run dialog', (tester) async {
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final capture = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: capture,
        child: MaterialApp(
          theme: ThemeService().themeDataFor(const Locale('ja')),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showDialog<AutofillRunChoice>(
                    context: context,
                    builder: (_) => const AutofillRunDialog(frameCount: 24),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('まとめて塗り分け'), findsNothing);
    expect(find.text('従来の自動塗り'), findsNothing);

    final boundary =
        capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      return image.toByteData(format: ui.ImageByteFormat.png);
    });
    final out = Directory('build/autofill-run-dialog-capture')
      ..createSync(recursive: true);
    File(
      '${out.path}/ja-autofill-run-dialog-phone.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
  });

  testWidgets('capture checkbox dialog for comparison', (tester) async {
    await loadAppFonts(tester);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final capture = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: capture,
        child: MaterialApp(
          theme: ThemeService().themeDataFor(const Locale('ja')),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              final l10n = AppLocalizations.of(context)!;
              return Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: wordsText(context, l10n.themeDuplicateAction),
                        content: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: true,
                          onChanged: (_) {},
                          title: Text(
                            l10n.layerCommonDuplicateThisFrameOnly(1),
                          ),
                          subtitle: messageText(
                            l10n.layerCommonDuplicateThisFrameOnlyDesc,
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text(l10n.commonCancel),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text(l10n.themeDuplicateAction),
                          ),
                        ],
                      ),
                    ),
                    child: const Text('open'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final boundary =
        capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      return image.toByteData(format: ui.ImageByteFormat.png);
    });
    final out = Directory('build/autofill-run-dialog-capture')
      ..createSync(recursive: true);
    File(
      '${out.path}/ja-checkbox-dialog-compare.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
