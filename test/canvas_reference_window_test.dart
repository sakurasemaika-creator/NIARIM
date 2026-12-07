import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/canvas/widgets/reference_window.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/docked_panel_scope.dart';
import 'package:provider/provider.dart';

/// 1x1の赤いPNGを返すピッカー。実ファイルを介さず画像ありの状態を作る。
class _FakeFilePicker extends FilePicker {
  _FakeFilePicker(this.bytes);

  final Uint8List bytes;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    @Deprecated('unused') bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => FilePickerResult([
    PlatformFile(name: 'ref.png', size: bytes.length, bytes: bytes),
  ]);
}

/// 1x1の透明PNG（68バイト）。実ファイルを介さず画像ありの状態を作る。
const _transparentPng = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReferenceImageController controller;
  late ThemeService theme;
  late Uint8List png;

  setUp(() {
    controller = ReferenceImageController();
    theme = ThemeService();
    png = Uint8List.fromList(_transparentPng);
    FilePicker.platform = _FakeFilePicker(png);
    addTearDown(controller.dispose);
    addTearDown(theme.dispose);
  });

  Future<void> pumpWindow(WidgetTester tester, {bool docked = false}) async {
    Widget window = ReferenceWindow(controller: controller, onClose: () {});
    if (docked) {
      window = DockedPanelScope(
        child: SizedBox(width: 400, height: 400, child: window),
      );
    }
    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeService>.value(
        value: theme,
        child: MaterialApp(
          locale: const Locale('ja'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(body: Stack(children: [window])),
        ),
      ),
    );
    await tester.pump();
  }

  /// 画像選択ボタンのタップではなくコントローラー経由で読み込む。
  /// 画像デコードは実機の非同期処理のため、runAsyncで待つ。
  Future<void> loadImage(WidgetTester tester) async {
    await tester.runAsync(() async => controller.pickImage());
  }

  Matrix4 currentTransform(WidgetTester tester) {
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    return viewer.transformationController!.value;
  }

  testWidgets('画像を外すと空の状態に戻り、選ぶボタンだけが残る', (tester) async {
    await pumpWindow(tester);
    expect(find.text('画像を選択'), findsOneWidget);
    expect(find.byTooltip('画像を外す'), findsNothing);

    await loadImage(tester);
    await tester.pump();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byTooltip('画像を外す'), findsOneWidget);

    await tester.tap(find.byTooltip('画像を外す'));
    await tester.pump();
    expect(find.text('画像を選択'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(find.byTooltip('画像を外す'), findsNothing);
  });

  testWidgets('表示を元に戻すとピンチで変えた拡大・移動が初期状態に戻る', (tester) async {
    await pumpWindow(tester);
    await loadImage(tester);
    await tester.pump();
    expect(find.byTooltip('表示を元に戻す'), findsOneWidget);
    expect(currentTransform(tester), Matrix4.identity());

    // 2本指で広げて拡大する。
    final center = tester.getCenter(find.byType(InteractiveViewer));
    final first = await tester.startGesture(center + const Offset(-40, 0));
    final second = await tester.startGesture(center + const Offset(40, 0));
    await first.moveTo(center + const Offset(-80, 0));
    await second.moveTo(center + const Offset(80, 0));
    await tester.pump();
    await first.up();
    await second.up();
    await tester.pump();
    expect(currentTransform(tester), isNot(Matrix4.identity()));

    await tester.tap(find.byTooltip('表示を元に戻す'));
    await tester.pump();
    expect(currentTransform(tester), Matrix4.identity());
  });

  testWidgets('画像を差し替えると前の画像の拡大・移動を引き継がない', (tester) async {
    await pumpWindow(tester);
    await loadImage(tester);
    await tester.pump();

    final center = tester.getCenter(find.byType(InteractiveViewer));
    final first = await tester.startGesture(center + const Offset(-40, 0));
    final second = await tester.startGesture(center + const Offset(40, 0));
    await first.moveTo(center + const Offset(-80, 0));
    await second.moveTo(center + const Offset(80, 0));
    await tester.pump();
    await first.up();
    await second.up();
    await tester.pump();
    expect(currentTransform(tester), isNot(Matrix4.identity()));

    await loadImage(tester);
    await tester.pump();
    expect(currentTransform(tester), Matrix4.identity());
  });

  testWidgets('ドックでも画像を外せる', (tester) async {
    await pumpWindow(tester, docked: true);
    await loadImage(tester);
    await tester.pump();
    expect(find.byTooltip('画像を外す'), findsOneWidget);
    expect(find.byTooltip('表示を元に戻す'), findsOneWidget);

    await tester.tap(find.byTooltip('画像を外す'));
    await tester.pump();
    expect(find.text('画像を選択'), findsOneWidget);
  });
}
