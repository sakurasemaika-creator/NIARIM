// 自動塗り実行ダイアログの実画面キャプチャ（2026-12-25）。
// 「従来の自動塗り／まとめて塗り分け」の2択が無くなり、
// 塗り方・とぎれた線をつないで塗る・実行対象が選べることを撮る。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/timeline/widgets/autofill_run_dialog.dart';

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
    expect(find.text('途切れた線をつないで塗る'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('autofillJoinBrokenLines')),
      findsOneWidget,
    );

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
}
