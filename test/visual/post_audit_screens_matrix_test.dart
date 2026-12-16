// 全面監査（2026-11-24）の後に足した・作り直した画面とダイアログ（オパールの
// クーポン・プレゼント、全データの削除、エラーの記録、.niashareの同梱の選択、
// 自動塗り設定の受け取りの確かめ、作品広場の横画面・縦画面の切り替え、
// メイキングの書き出しの長さ）を、日本語・フランス語×幅320/412px×文字1倍/2倍で
// 開き、ほかの画面と同じ決まりを守っているかを確かめる：
//
// - 例外（はみ出し）が出ない
// - 日本語の語・欧文の語を途中で折らない（欄の1行に入らない語は除く）、
//   長音符・小さいかな・閉じ括弧で行を始めない
// - ボタン・チップが切る欄に一部だけ切られない（[cutControls]）
// - ボタンの押せる所が48×48より小さくない
//
// `NIARIM_POST_AUDIT_CAPTURE_DIR`を渡すと、各セルの画面をPNGで残す（目で見る
// ため）。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/models/community_orientation.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart';
import 'package:niarim/screens/community/widgets/community_orientation_switch.dart';
import 'package:niarim/screens/home/widgets/project_list_widget.dart';
import 'package:niarim/screens/project/making_screen.dart';
import 'package:niarim/screens/rewards/opal_gifts.dart';
import 'package:niarim/screens/settings/error_log_screen.dart';
import 'package:niarim/screens/settings/widgets/erase_all_dialog.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/export_storage.dart';
import 'package:niarim/services/google_auth_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/utils/app_error_reporter.dart';
import 'package:niarim/utils/line_break.dart';
import 'package:niarim/widgets/autofill_share_import.dart';
import 'package:niarim/widgets/project_autosave_notice.dart';
import 'package:niarim/widgets/stepped_slider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/cut_controls.dart';
import '../helpers/first_use_tooltips.dart';
import '../helpers/load_app_fonts.dart';
import '../helpers/paragraph_lines.dart';
import '../helpers/pump_real_async.dart';
import '../helpers/word_breaks.dart';
import 'package:niarim/widgets/spaced_segmented_button.dart';

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');
const _makingProject = 'post_audit_making';

class _Account implements GoogleSignInAccount {
  @override
  String get id => 'post-audit-account';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends GoogleAuthService {
  @override
  final GoogleSignInAccount account = _Account();
}

class _GiftApi extends CommunityApi {
  _GiftApi() : super(NiarimApiClient(baseUrl: 'https://example.invalid'));

  @override
  Future<Map<String, dynamic>> myGifts() async => {
    'niarimUserId': 'N0123456789abcdef0123456789abcdef',
    'serverNowEpochMs': 0,
    'accountCreatedAtEpochMs': 0,
    'accountAgeSeconds': 400 * 24 * 3600,
    'presents': [
      _present('0mgzabc12deadbeef', 'メンテナンスのお詫び', 300, false, {
        'fr': {
          'title': 'Excuses pour la maintenance',
          'body':
              'Merci de votre patience pendant la maintenance du 1er décembre.',
        },
      }),
      _present('0mgzabc13deadbeef', '新規登録ありがとうございます', 1000, true, {
        'fr': {
          'title': 'Merci de votre inscription',
          'body': 'Bienvenue sur NIARIM.',
        },
      }),
    ],
    'unclaimedCount': 1,
  };
}

/// 起動時に作品ファイルが読めず、自動保存から戻した作品（開くと確かめの
/// ダイアログが出る）。
class _RecoveredProjects extends ProjectService {
  DateTime? _recoveredAt = DateTime(2026, 12, 2, 9, 41);

  @override
  DateTime? takeAutosaveRecovery(String projectId) {
    final at = _recoveredAt;
    _recoveredAt = null;
    return at;
  }
}

Map<String, dynamic> _present(
  String id,
  String title,
  int coins,
  bool claimed,
  Map<String, dynamic> translations,
) => {
  'id': id,
  'coins': coins,
  'title': title,
  'body': '12月1日のメンテナンスでご不便をおかけしました。',
  'translations': translations,
  'visibleFromEpochMs': 0,
  'claimUntilEpochMs': DateTime(2026, 12, 8, 23, 59).millisecondsSinceEpoch,
  'claimed': claimed,
  'claimedAtEpochMs': null,
};

/// 開いた画面のうち、[scope]の中に描かれて画面に見えている段落の問題。
List<String> _paragraphProblems(
  WidgetTester tester,
  Finder scope,
  String language,
  String where,
) {
  final out = <String>[];
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  for (final element
      in find
          .descendant(of: scope, matching: find.byType(RichText))
          .evaluate()) {
    final p = element.renderObject;
    if (p is! RenderParagraph || !p.attached || !p.hasSize) continue;
    if (p.text.style?.fontFamily == 'MaterialIcons') continue;
    final at = p.localToGlobal(Offset.zero);
    if (at.dy > screen.height || at.dy + p.size.height < 0) continue;
    final lines = ParagraphLines(p);
    final text = lines.visible;
    if (text.trim().isEmpty) continue;
    if (p.didExceedMaxLines) out.add('$where: cut 「$text」');
    // 欄が文より低く、文の終わりが切れて見えない（スクロールしない
    // ダイアログの本文など。例外にはならない）。
    final full = p.getDryLayout(
      BoxConstraints(maxWidth: p.constraints.maxWidth),
    );
    if (full.height > p.size.height + 0.5) {
      out.add(
        '$where: clipped 「$text」 '
        '(${p.size.height.toStringAsFixed(0)} of '
        '${full.height.toStringAsFixed(0)}px)',
      );
    }
    if (language == 'ja') {
      var from = 0;
      for (final word in japaneseWordParts(text)) {
        final i = text.indexOf(word, from);
        if (i < 0) continue;
        from = i + word.length;
        if (lines.breaksWithin(i, i + word.length).isEmpty) continue;
        final width = p
            .getBoxesForSelection(lines.sourceSelection(i, i + word.length))
            .fold<double>(0, (s, b) => s + b.right - b.left);
        if (width > p.constraints.maxWidth + 0.5) continue;
        out.add('$where: 「$word」 split in ${lines.lines.join(' / ')}');
      }
      final shown = lines.lines;
      for (var i = 1; i < shown.length; i++) {
        final head = shown[i].trimLeft();
        if (head.isNotEmpty && isNoLineStartCharacter(head[0])) {
          out.add(
            '$where: line starts with 「${head[0]}」: ${shown.join(' / ')}',
          );
        }
      }
    } else {
      for (final broken in wordsBrokenThatFit(p)) {
        out.add('$where: word split $broken');
      }
    }
    for (final v in lines.lineEdgeViolations()) {
      out.add('$where: $v');
    }
  }
  return out;
}

/// [scope]の中のボタン・チップで、押せる所が48×48より小さいもの。
List<String> _smallTargets(WidgetTester tester, Finder scope, String where) {
  final out = <String>[];
  final controls = find.descendant(
    of: scope,
    matching: find.byWidgetPredicate(
      (w) =>
          w is ButtonStyleButton ||
          w is IconButton ||
          w is SpacedSegmentedButton ||
          w is RawChip,
    ),
  );
  for (final element in controls.evaluate()) {
    final box = element.renderObject;
    if (box is! RenderBox || !box.attached || !box.hasSize) continue;
    // セグメントの中のボタンは、切り替え全体の高さで測る。アプリ全体の
    // スライダー（SteppedSlider）の－・＋は、どの画面でも同じ40pxの形なので
    // ここでは数えない（この画面だけの決まりではない）。
    var skip = false;
    element.visitAncestorElements((a) {
      if ((element.widget is ButtonStyleButton &&
              a.widget is SpacedSegmentedButton) ||
          a.widget is SteppedSlider) {
        skip = true;
      }
      return !skip && a.widget is! Scaffold;
    });
    if (skip) continue;
    final size = box.size;
    if (size.height < 47.5 || size.width < 47.5) {
      out.add(
        '$where: ${element.widget.runtimeType}'
        '${element.widget.key == null ? '' : ' ${element.widget.key}'} '
        'is ${size.width.toStringAsFixed(0)}×'
        '${size.height.toStringAsFixed(0)}',
      );
    }
  }
  return out;
}

/// 画面のスクロールを上から下へ送りながら、[scope]の中の問題を集める。
Future<List<String>> _scrolledProblems(
  WidgetTester tester,
  Finder scope,
  String language,
  String where,
) async {
  final out = [
    ..._paragraphProblems(tester, scope, language, where),
    ..._smallTargets(tester, scope, where),
  ];
  final scroll = find.descendant(of: scope, matching: find.byType(Scrollable));
  for (final element in scroll.evaluate().toList()) {
    final state = (element as StatefulElement).state as ScrollableState;
    final position = state.position;
    if (position.axis != Axis.vertical) continue;
    if (position.maxScrollExtent <= 0) continue;
    for (var i = 0; i < 12; i++) {
      final before = position.pixels;
      position.jumpTo(
        (before + position.viewportDimension * 0.7).clamp(
          0,
          position.maxScrollExtent,
        ),
      );
      await tester.pump();
      if (position.pixels == before) break;
      out.addAll(
        _paragraphProblems(
          tester,
          scope,
          language,
          '$where (+${position.pixels.round()})',
        ),
      );
      out.addAll(_smallTargets(tester, scope, where));
    }
    position.jumpTo(0);
    await tester.pump();
  }
  return out.toSet().toList();
}

class _Case {
  const _Case(this.name, this.open, this.scope, {this.home, this.then});

  final String name;

  /// 画面の上から開く（ダイアログ・画面を積む）。
  final void Function(BuildContext context) open;

  /// 確かめる範囲（開いたダイアログ・画面）。
  final Finder Function() scope;

  /// 開く前の画面（無ければ空のScaffold）。
  final Widget? home;

  /// 開いた後の操作（入力の誤りを出す等）。
  final Future<void> Function(WidgetTester tester)? then;
}

Finder _dialog() => find.byType(AlertDialog).last;
Finder _topScaffold() => find.byType(Scaffold).last;

List<_Case> _cases(CommunityApi api) => [
  _Case(
    'coupon',
    (context) => showDialog<int>(
      context: context,
      builder: (_) => OpalCouponDialog(api: api),
    ),
    _dialog,
    then: (tester) async {
      // 形の合わないコードで、欄の下の誤りの知らせを出す。
      await tester.enterText(find.byKey(const Key('opalCouponField')), 'AB');
      await tester.pump();
      await tester.tap(find.byKey(const Key('opalCouponSubmit')));
      await tester.pumpAndSettle();
    },
  ),
  _Case(
    'coupon-offer',
    (context) => showDialog<int>(
      context: context,
      builder: (_) => OpalCouponDialog(api: api, offer: true),
    ),
    _dialog,
  ),
  _Case(
    'present-box',
    (context) => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const OpalPresentBoxScreen()),
    ),
    _topScaffold,
  ),
  _Case(
    'gift-actions',
    (_) {},
    _topScaffold,
    then: (tester) async {
      // 受け取っていない数の印が、ボタンの名前に重ならない。
      final badge = find.descendant(
        of: find.byKey(const Key('opalPresentBadge')),
        matching: find.text('1'),
      );
      final label = find.descendant(
        of: find.byKey(const Key('opalPresentBoxButton')),
        matching: find.byWidgetPredicate(
          (w) => w is Text && (w.data?.length ?? 0) > 1,
        ),
      );
      expect(badge, findsOneWidget);
      final overlap = tester
          .getRect(badge)
          .intersect(tester.getRect(label.first));
      expect(
        overlap.width <= 0.5 || overlap.height <= 0.5,
        isTrue,
        reason: 'the count badge covers the label: $overlap',
      );
    },
    home: const Scaffold(
      body: Padding(padding: EdgeInsets.all(16), child: OpalGiftActions()),
    ),
  ),
  _Case(
    'erase-all',
    (context) => showDialog<bool>(
      context: context,
      builder: (_) => const EraseAllDataDialog(),
    ),
    _dialog,
  ),
  _Case(
    'error-log',
    (context) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ErrorLogScreen())),
    _topScaffold,
  ),
  _Case(
    'niashare-include',
    (context) => showMaterialIncludeDialog(context, autofillPresetCount: 2),
    _dialog,
  ),
  _Case(
    'autofill-conflict',
    (context) => showAutofillConflictDialog(
      context,
      name: 'キャラクターA（制服）',
      withWork: true,
    ),
    _dialog,
  ),
  _Case(
    'autosave-recovered',
    (context) => settleOpenedWork(context, 'p1', saveEntry: 'projectDetail'),
    _dialog,
  ),
  _Case(
    'orientation-switch',
    (_) {},
    _topScaffold,
    home: Scaffold(
      body: Column(
        children: [
          CommunityOrientationSwitch(
            value: CommunityOrientation.landscape,
            onChanged: (_) {},
          ),
          CommunityOtherOrientationButton(
            current: CommunityOrientation.landscape,
            onPressed: () {},
          ),
        ],
      ),
    ),
  ),
  _Case(
    'making',
    (_) {},
    _topScaffold,
    home: const MakingScreen(projectId: _makingProject),
  ),
];

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  final root = Platform.environment['NIARIM_POST_AUDIT_CAPTURE_DIR'];
  if (root == null || root.isEmpty) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('$root/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;
  var fontsLoaded = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('niarim_post_audit_');
    final documents = Directory('${root.path}/documents')..createSync();
    final temporary = Directory('${root.path}/temporary')..createSync();
    final making = Directory(
      '${documents.path}/niarim/projects/$_makingProject/Making',
    )..createSync(recursive: true);
    // 130操作＝16秒：書き出しの長さのスライダーと倍速のチップが出る。
    final jpeg = img.encodeJpg(
      img.Image(width: 96, height: 64)..clear(img.ColorRgb8(240, 230, 220)),
    );
    for (var i = 0; i < 130; i++) {
      File(
        '${making.path}/making_${(i + 1).toString().padLeft(6, '0')}.jpg',
      ).writeAsBytesSync(jpeg);
    }
    ExportStorage.invalidate();
    messenger.setMockMethodCallHandler(_pathChannel, (call) async {
      return call.method == 'getTemporaryDirectory'
          ? temporary.path
          : documents.path;
    });
    AppErrorReporter.recentErrors
      ..clear()
      ..addAll([
        '2026-12-02 10:15:03 FileSystemException: Cannot open file, '
            'path = \'/data/user/0/com.niarim.niarim/app_flutter/niarim/'
            'projects/abc/work.niapro\' (OS Error: Permission denied, '
            'errno = 13)',
        '2026-12-02 10:14:58 FormatException: Unexpected end of input '
            '(at character 1)',
      ]);
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(_pathChannel, null);
    AppErrorReporter.recentErrors.clear();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  for (final locale in const [Locale('ja'), Locale('fr')]) {
    for (final size in const [Size(320, 640), Size(412, 915)]) {
      for (final scale in const [1.0, 2.0]) {
        final cell =
            '${locale.languageCode}-${size.width.toInt()}-x${scale.toInt()}';
        testWidgets('screens added after the full audit follow the rules '
            '($cell)', (tester) async {
          if (!fontsLoaded) {
            await loadAppFonts(tester);
            fontsLoaded = true;
          }
          final themes = ThemeService();
          await tester.runAsync(themes.init);
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          debugDisableShadows = false;
          final api = _GiftApi();
          final problems = <String>[];
          for (final c in _cases(api)) {
            final captureKey = GlobalKey();
            BuildContext? home;
            final premium = PremiumService();
            await tester.pumpWidget(
              RepaintBoundary(
                key: captureKey,
                child: MultiProvider(
                  providers: [
                    ChangeNotifierProvider<ThemeService>.value(value: themes),
                    ChangeNotifierProvider<GoogleAuthService>.value(
                      value: _Auth(),
                    ),
                    ChangeNotifierProvider<CommunityService>.value(
                      value: CommunityService(api: api),
                    ),
                    ChangeNotifierProvider<PremiumService>.value(
                      value: premium,
                    ),
                    ChangeNotifierProvider<ProjectService>(
                      create: (_) => _RecoveredProjects(),
                    ),
                  ],
                  child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    locale: locale,
                    theme: themes.themeDataFor(locale),
                    localizationsDelegates:
                        AppLocalizations.localizationsDelegates,
                    supportedLocales: AppLocalizations.supportedLocales,
                    home:
                        c.home ??
                        Builder(
                          builder: (context) {
                            home = context;
                            return const Scaffold(body: SizedBox.expand());
                          },
                        ),
                  ),
                ),
              ),
            );
            if (c.home is MakingScreen) {
              final summary = find.byKey(
                const Key('makingExportOutputSummary'),
              );
              for (var i = 0; i < 100 && summary.evaluate().isEmpty; i++) {
                await pumpRealAsync(tester, const Duration(milliseconds: 50));
              }
              expect(summary, findsOneWidget, reason: '$cell making');
            }
            await tester.pump();
            await tester.pump();
            if (c.home == null) {
              c.open(home!);
              await tester.pumpAndSettle();
            } else {
              await tester.pumpAndSettle();
            }
            await c.then?.call(tester);
            final language = locale.languageCode;
            final scope = c.scope();
            expect(scope, findsWidgets, reason: '$cell ${c.name}');
            problems.addAll(
              await _scrolledProblems(
                tester,
                scope,
                language,
                '$cell ${c.name}',
              ),
            );
            for (final cut in cutControls(tester)) {
              problems.add('$cell ${c.name}: $cut');
            }
            final error = tester.takeException();
            if (error != null) problems.add('$cell ${c.name}: $error');
            await _capture(tester, captureKey, '${c.name}-$cell');
            await tester.pumpWidget(const SizedBox.shrink());
            premium.dispose();
          }
          debugDisableShadows = true;
          expect(problems, isEmpty, reason: problems.join('\n'));
        }, timeout: const Timeout(Duration(minutes: 6)));
      }
    }
  }

  // キャンバスのフレーム一覧の長押しのメニューと保持セル数のダイアログ
  // （後ろのコマをずらす・上書きするの2つの選択肢）。
  for (final locale in const [Locale('ja'), Locale('fr')]) {
    for (final size in const [Size(320, 640), Size(412, 915)]) {
      for (final scale in const [1.0, 2.0]) {
        final cell =
            '${locale.languageCode}-${size.width.toInt()}-x${scale.toInt()}';
        testWidgets('the frame hold dialog follows the rules ($cell)', (
          tester,
        ) async {
          if (!fontsLoaded) {
            await loadAppFonts(tester);
            fontsLoaded = true;
          }
          SharedPreferences.setMockInitialValues({
            'first_launch': false,
            'language': locale.languageCode,
            firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
          });
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final providers = (await tester.runAsync(buildAppProviders))!;
          final captureKey = GlobalKey();
          ProjectService? projects;
          StateSetter? rebuild;
          String? projectId;
          await tester.pumpWidget(
            RepaintBoundary(
              key: captureKey,
              child: MultiProvider(
                providers: providers,
                child: Builder(
                  builder: (themeContext) => MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: themeContext.watch<ThemeService>().themeDataFor(
                      locale,
                    ),
                    locale: locale,
                    localizationsDelegates:
                        AppLocalizations.localizationsDelegates,
                    supportedLocales: AppLocalizations.supportedLocales,
                    home: StatefulBuilder(
                      builder: (context, setState) {
                        projects ??= context.read<ProjectService>();
                        rebuild = setState;
                        if (projectId == null) return const SizedBox.expand();
                        return CanvasScreen(projectId: projectId);
                      },
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          final project = (await tester.runAsync(
            () => projects!.createProject(
              name: 'hold',
              fps: 12,
              durationSeconds: 1,
              backgroundColor: 0xFFFFFFFF,
              exportWidth: 320,
              exportHeight: 320,
            ),
          ))!;
          projectId = project.id;
          rebuild!(() {});
          await tester.pump(const Duration(milliseconds: 1400));
          for (var i = 0; i < 6; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 30)),
            );
            await tester.pump(const Duration(milliseconds: 50));
          }
          final problems = <String>[];
          final language = locale.languageCode;
          final frame = find.byKey(const ValueKey('frameStripCell0'));
          await tester.ensureVisible(frame);
          await tester.pumpAndSettle();
          await tester.longPress(frame);
          await tester.pumpAndSettle();
          final menu = find.byKey(const Key('frameStripMenuHold'));
          expect(menu, findsOneWidget, reason: cell);
          problems.addAll(
            _paragraphProblems(
              tester,
              find.ancestor(of: menu, matching: find.byType(ListBody)),
              language,
              '$cell frame menu',
            ),
          );
          await _capture(tester, captureKey, 'frame-menu-$cell');
          await tester.tap(menu);
          await tester.pumpAndSettle();
          problems.addAll(
            await _scrolledProblems(
              tester,
              _dialog(),
              language,
              '$cell hold dialog',
            ),
          );
          for (final cut in cutControls(tester)) {
            problems.add('$cell hold dialog: $cut');
          }
          final error = tester.takeException();
          if (error != null) problems.add('$cell hold dialog: $error');
          await _capture(tester, captureKey, 'hold-dialog-$cell');
          await tester.pumpWidget(const SizedBox.shrink());
          expect(problems, isEmpty, reason: problems.join('\n'));
        }, timeout: const Timeout(Duration(minutes: 4)));
      }
    }
  }
}
