// 設定（テーマ・外観、言語、ペン入力、ワークスペース、パフォーマンス、
// 容量削減、設定の引き継ぎ、エラーの記録）と自動塗り設定の画面の操作を2つ
// 続けたときにだけ出る不具合を探す。
//
// 本物のアプリ（起動処理とNiarimApp）でホーム→設定と開き、利用者と同じように
// 各画面の行・スイッチ・スライダー・メニュー・ダイアログを押して、操作A→
// 操作B→確かめの順に動かし、毎回同じ決まりを確かめる：
//   - 例外が出ない・開いたままのダイアログ・シート・メニューが無い
//   - 画面の言語は設定の言語、画面の色は今のテーマの色
//   - 起動し直したときと同じ：保存（SharedPreferences）から作り直した設定・
//     テーマ・自動塗り設定・パフォーマンスの設定が、動いているものと同じ
//   - 自動塗り設定の画面の行がサービスの設定と同じ。選んでいる件数の表示が、
//     選んでいて今ある設定の数
//   - Aがしたことが、Bで消えたり変わったりしない（Bがそれを変える操作の
//     ときを除く）
//   - 確かめとして、今の設定を引き継ぎで書き出してすぐ読み込むと、何も
//     変わらない（読み直しても変わらない）
//
// 何も指定しないと、見張りの組（[_guardPairs]）だけを流す（数分）。
// 全部の組はPAIRS_ALL=1。PAIRS_A・PAIRS_B・PAIRS_ONLY（a>b,…）で絞れる。
// 全部の組はPAIRS_AでAを分けて流す（-j 1）。
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/l10n/autofill_names.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/router.dart';
import 'package:niarim/screens/autofill/autofill_preset_screen.dart';
import 'package:niarim/screens/home/home_screen.dart';
import 'package:niarim/screens/settings/error_log_screen.dart';
import 'package:niarim/screens/settings/pen_settings_screen.dart';
import 'package:niarim/screens/settings/performance_settings_screen.dart';
import 'package:niarim/screens/settings/settings_screen.dart';
import 'package:niarim/screens/settings/storage_screen.dart';
import 'package:niarim/screens/settings/theme_settings_screen.dart';
import 'package:niarim/screens/settings/transfer_screen.dart';
import 'package:niarim/screens/settings/workspace_settings_screen.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/services/performance_service.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/save_tree_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/utils/app_error_reporter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/fake_path_provider.dart';
import 'helpers/fake_share_channel.dart';

/// The pairs run when nothing is chosen: those that found a bug and a few
/// that show the ordinary flow still works. The whole matrix: PAIRS_ALL=1.
const _guardPairs = {
  // The ordinary flow.
  'themeAdopt>themeUndo',
  'themeColor>language',
  'language>afAdd',
  'penStabilize>transferImport',
  'afDuplicate>afDelete',
  'afExport>afImport',
  'storageEmptyTrash>storageOpen',
  'perfQuality>transferImport',
};

const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');
const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');

class _Picker extends FilePicker {
  String? next;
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
  }) async {
    final path = next;
    if (path == null) return null;
    final file = File(path);
    return FilePickerResult([
      PlatformFile(
        path: path,
        name: path.split('/').last,
        size: file.lengthSync(),
      ),
    ]);
  }
}

enum _Screen {
  home,
  settings,
  theme,
  pen,
  workspace,
  performance,
  storage,
  transfer,
  errorLog,
  autofill,
  other,
}

class _SCtx {
  _SCtx(this.tester, this.root, this.picker);

  final WidgetTester tester;
  final Directory root;
  final _Picker picker;
  late ProjectService projects;
  late SettingsService settings;
  late ThemeService theme;
  late AutofillPresetService autofill;
  late PerformanceService perf;
  late SaveTreeService saves;

  final List<String> problems = [];
  final List<String> log = [];
  final Map<String, Object?> notes = {};

  /// Files given to the share sheet.
  final List<List<String>> shared = [];

  AppLocalizations get l10n =>
      AppLocalizations.of(tester.element(find.byType(Navigator).first))!;

  void problem(String what) {
    problems.add(what);
    log.add('PROBLEM: $what');
  }

  bool isCurrent(Type t) {
    final f = find.byType(t);
    for (final e in f.evaluate()) {
      if (ModalRoute.of(e)?.isCurrent ?? false) return true;
    }
    return false;
  }

  _Screen get screen {
    for (final (type, s) in [
      (ThemeSettingsScreen, _Screen.theme),
      (PenSettingsScreen, _Screen.pen),
      (WorkspaceSettingsScreen, _Screen.workspace),
      (PerformanceSettingsScreen, _Screen.performance),
      (StorageScreen, _Screen.storage),
      (TransferScreen, _Screen.transfer),
      (ErrorLogScreen, _Screen.errorLog),
      (AutofillPresetScreen, _Screen.autofill),
      (SettingsScreen, _Screen.settings),
      (HomeScreen, _Screen.home),
    ]) {
      if (isCurrent(type)) return s;
    }
    return _Screen.other;
  }

  bool get dialogOpen =>
      find.byType(Dialog).evaluate().isNotEmpty ||
      find.byType(BottomSheet).evaluate().isNotEmpty ||
      find.byWidgetPredicate((w) => w is PopupMenuItem).evaluate().isNotEmpty;

  /// What the saved settings hold, the way a restart reads them.
  Map<String, String> digest({
    required SettingsService s,
    required ThemeService t,
    required AutofillPresetService a,
    required PerformanceService p,
  }) => {
    'language': s.language,
    'forcePcMode': '${s.forcePcMode}',
    'leftHanded': '${s.isLeftHanded}',
    'stabilization': '${s.strokeStabilization}',
    'palm': '${s.palmRejectionEnabled}',
    'endCardHidden': '${s.endCardDefaultHiddenForPremium}',
    'theme.current': jsonEncode(t.current.toJson()),
    'theme.presets': [
      for (final x in t.presets) '${x.id}:${x.name}:${x.isFavorite}',
    ].join(','),
    'autofill': [
      for (final x in a.presets) '${x.id}:${x.name}:${x.parts.length}',
    ].join(','),
    'perf': '${p.qualityLevel}/${p.saveMode}/${p.slotCount}',
  };

  Map<String, String> liveDigest() =>
      digest(s: settings, t: theme, a: autofill, p: perf);
}

typedef _Check = void Function(_SCtx c);

class _Op {
  const _Op(this.name, this.run, {this.lastingCheck, this.lostBy = const {}});
  final String name;
  final Future<void> Function(_SCtx c) run;
  final _Check? lastingCheck;
  final Set<String> lostBy;
}

const _themeOps = {'themeAdopt', 'themeUndo', 'themeColor'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;
  _SCtx? current;
  final picker = _Picker();
  String? clipboard;

  setUp(() {
    root = Directory.systemTemp.createTempSync('niarim_set_pairs_');
    messenger.setMockMethodCallHandler(_pathChannel, (_) async => root.path);
    installFakePathProvider(() => root.path);
    messenger.setMockMethodCallHandler(_shareChannel, (call) async {
      final args = Map<Object?, Object?>.from(call.arguments as Map);
      final paths = List<String>.from((args['paths'] as List?) ?? const []);
      // Keep what was shared (the share sheet's files are temporary).
      final kept = [
        for (final p in paths)
          if (File(p).existsSync())
            (File(p).copySync(
              '${root.path}/shared_${current?.shared.length ?? 0}_'
              '${p.split('/').last}',
            )).path,
      ];
      current?.shared.add(kept);
      return 'dev.fluttercommunity.plus/share/success';
    });
    installFakeSharePlatform((paths) async {
      final kept = [
        for (final p in paths)
          if (File(p).existsSync())
            (File(p).copySync(
              '${root.path}/shared_${current?.shared.length ?? 0}_'
              '${p.split('/').last}',
            )).path,
      ];
      current?.shared.add(kept);
      return 'dev.fluttercommunity.plus/share/success';
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String?;
      }
      if (call.method == 'Clipboard.getData') {
        return {'text': clipboard};
      }
      return null;
    });
    clipboard = null;
    picker.next = null;
    FilePicker.platform = picker;
    appRouter.go('/home');
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
      'first_launch': false,
      'language': Platform.environment['PAIRS_LANG'] ?? 'ja',
    });
  });

  tearDown(() {
    current = null;
    for (final ch in [_pathChannel, _shareChannel, SystemChannels.platform]) {
      messenger.setMockMethodCallHandler(ch, null);
    }
    for (var i = 0; i < 5; i++) {
      try {
        if (root.existsSync()) root.deleteSync(recursive: true);
        break;
      } on FileSystemException {
        sleep(const Duration(milliseconds: 20));
      }
    }
  });

  // ─── Driving the screens ──────────────────────────────────────────────

  Future<void> settle(_SCtx c, [int rounds = 4]) async {
    for (var i = 0; i < rounds; i++) {
      await c.tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await c.tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<bool> waitUntil(
    _SCtx c,
    bool Function() done, {
    int rounds = 50,
  }) async {
    for (var i = 0; i < rounds && !done(); i++) {
      await settle(c, 1);
    }
    return done();
  }

  Future<void> tapF(_SCtx c, Finder f, {int rounds = 4}) async {
    await c.tester.ensureVisible(f.first);
    await c.tester.pump();
    await c.tester.tap(f.first);
    await settle(c, rounds);
  }

  Finder inDialog(Finder f) => find.descendant(
    of: find.byWidgetPredicate((w) => w is Dialog || w is AlertDialog),
    matching: f,
  );

  Future<void> closeOverlays(_SCtx c) async {
    for (var i = 0; i < 4 && c.dialogOpen; i++) {
      await c.tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(c, 3);
    }
  }

  /// Brings [f] into view on the [screen] (its list builds the rows near
  /// the view only, and keeps where it was scrolled).
  Future<Finder> reveal(_SCtx c, Type screen, Finder f) async {
    if (f.hitTestable().evaluate().isNotEmpty) return f;
    final list = find
        .descendant(of: find.byType(screen), matching: find.byType(Scrollable))
        .first;
    c.tester.state<ScrollableState>(list).position.jumpTo(0);
    await c.tester.pump();
    await c.tester.scrollUntilVisible(f, 120, scrollable: list);
    return f;
  }

  /// The row of the settings list that opens [screen].
  String rowTitle(_SCtx c, _Screen screen) => switch (screen) {
    _Screen.theme => c.l10n.settingsThemeTitle,
    _Screen.pen => c.l10n.settingsPenTitle,
    _Screen.workspace => c.l10n.settingsWorkspaceTitle,
    _Screen.performance => c.l10n.settingsPerformanceTitle,
    _Screen.storage => c.l10n.storageScreenTitle,
    _Screen.transfer => c.l10n.settingsTransferTitle,
    _Screen.errorLog => c.l10n.settingsErrorLogTitle,
    _Screen.autofill => c.l10n.homeDrawerAutofillPreset,
    _ => '',
  };

  Future<void> tapSettingsRow(_SCtx c, String title) async {
    final row = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.text(title),
    );
    final list = find
        .descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    // The list keeps where it was scrolled: start from its top.
    c.tester.state<ScrollableState>(list).position.jumpTo(0);
    await c.tester.pump();
    await c.tester.scrollUntilVisible(row, 120, scrollable: list);
    await tapF(c, row, rounds: 6);
  }

  Future<bool> goTo(_SCtx c, _Screen target) async {
    for (var step = 0; step < 6; step++) {
      await closeOverlays(c);
      final at = c.screen;
      if (at == target) return true;
      if (at == _Screen.home) {
        appRouter.push('/settings');
        await settle(c, 5);
        continue;
      }
      if (at != _Screen.settings) {
        await c.tester.binding.handlePopRoute();
        await settle(c, 4);
        continue;
      }
      if (target == _Screen.settings) return true;
      await tapSettingsRow(c, rowTitle(c, target));
    }
    c.log.add('(could not reach $target from ${c.screen})');
    return c.screen == target;
  }

  // ─── Checks used everywhere ───────────────────────────────────────────

  void expectShown(_SCtx c, String when) {
    final e = c.tester.takeException();
    if (e != null) c.problem('exception $when: $e');
    if (c.dialogOpen) c.problem('$when: a dialog, sheet or menu is open');
    // The language of the screens is the chosen one.
    final scaffold = find.byType(Scaffold);
    if (scaffold.evaluate().isNotEmpty) {
      final element = scaffold.evaluate().last;
      final locale = Localizations.localeOf(element);
      final tag = locale.scriptCode == 'Hant'
          ? '${locale.languageCode}_Hant'
          : locale.languageCode;
      if (tag != c.settings.language) {
        c.problem(
          '$when: the screen is in $tag, the chosen language is '
          '${c.settings.language}',
        );
      }
      final theme = Theme.of(element);
      if (theme.colorScheme.primary.toARGB32() !=
              c.theme.current.accentColor.toARGB32() ||
          theme.scaffoldBackgroundColor.toARGB32() !=
              c.theme.current.panelBgColor.toARGB32()) {
        c.problem(
          '$when: the screen is drawn in other colours than the theme '
          '(accent ${theme.colorScheme.primary} vs '
          '${c.theme.current.accentColor})',
        );
      }
    }
    // The autofill list shows the service's settings.
    if (c.screen == _Screen.autofill) {
      final count = find.descendant(
        of: find.byType(AutofillPresetScreen),
        matching: find.textContaining(RegExp(r'^\d+$')),
      );
      final bar = find.byTooltip(c.l10n.homeSelectionAllSelect);
      if (bar.evaluate().isNotEmpty && count.evaluate().isNotEmpty) {
        final shown = int.tryParse(
          c.tester.widget<Text>(count.first).data ?? '',
        );
        final selected = c.notes['af.selected'] as Set<String>? ?? {};
        final live = selected
            .where((id) => c.autofill.presets.any((p) => p.id == id))
            .length;
        if (shown != null && shown != live && selected.isNotEmpty) {
          c.problem(
            '$when: the selection bar says $shown, $live selected settings '
            'are left',
          );
        }
      }
    }
  }

  /// A fresh start from what is saved holds the same settings.
  Future<void> expectSaved(_SCtx c, String when) async {
    final live = c.liveDigest();
    final fresh = await c.tester.runAsync(() async {
      final s = SettingsService();
      await s.init();
      final t = ThemeService();
      await t.init();
      final a = AutofillPresetService();
      await a.init();
      final p = PerformanceService();
      await p.detectDeviceCapability();
      final d = c.digest(s: s, t: t, a: a, p: p);
      for (final x in [s, t, a, p]) {
        x.dispose();
      }
      return d;
    });
    if (fresh == null) return;
    for (final k in live.keys) {
      if (live[k] != fresh[k]) {
        c.problem(
          '$when: $k is ${_short(live[k])} now, but a restart reads '
          '${_short(fresh[k])}',
        );
      }
    }
  }

  // ─── Shared steps ─────────────────────────────────────────────────────

  Future<String?> exportTransfer(_SCtx c) async {
    if (!await goTo(c, _Screen.transfer)) return null;
    final before = c.shared.length;
    final button = find.widgetWithText(FilledButton, c.l10n.transferExport);
    // PC幅では引き継ぎ画面は設定の右側に埋め込まれ、下のボタン段が画面の
    // 下端に来る。直前の操作の知らせ（SnackBar）は外側のScaffoldの下端に
    // 出るのでボタン段に重なり、押しても知らせに当たって書き出しが始まら
    // ない（スマホ幅では引き継ぎ画面自身の段の上へ浮くので重ならない）。
    // 知らせを消してから押し、届かなかったときはもう一度押す。
    for (var attempt = 0; attempt < 2 && c.shared.length == before; attempt++) {
      ScaffoldMessenger.of(
        c.tester.element(find.byType(TransferScreen).first),
      ).clearSnackBars();
      await settle(c, 3);
      await tapF(c, button, rounds: 4);
      await waitUntil(c, () => c.shared.length > before, rounds: 60);
    }
    await settle(c, 3);
    if (c.shared.length == before) {
      final enabled = button.evaluate().isEmpty
          ? 'none'
          : '${c.tester.widget<ButtonStyleButton>(button.first).onPressed != null}';
      final snack = find
          .descendant(
            of: find.byType(SnackBar),
            matching: find.bySubtype<Text>(),
          )
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .join(' ');
      c.problem(
        '書き出す shared nothing (button enabled $enabled, notice "$snack", '
        'errors ${AppErrorReporter.recentErrors.take(2).map(_short).toList()})',
      );
      return null;
    }
    final path = c.shared.last.firstOrNull;
    if (path == null || !path.endsWith('.niatra')) {
      c.problem('書き出す shared $path, not a .niatra');
      return null;
    }
    return path;
  }

  Finder presetRow(_SCtx c, String id) => find.byKey(ValueKey(id));

  /// Until the storage screen has counted (its sections stop loading).
  Future<void> waitStorage(_SCtx c) async {
    await waitUntil(
      c,
      () => find
          .descendant(
            of: find.byType(StorageScreen),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is CircularProgressIndicator ||
                  w is LinearProgressIndicator,
            ),
          )
          .evaluate()
          .isEmpty,
      rounds: 60,
    );
    await settle(c, 2);
  }

  Future<void> themeRowMenu(_SCtx c, String id, String item) async {
    final row = presetRow(c, id);
    await c.tester.scrollUntilVisible(
      row,
      120,
      scrollable: find
          .descendant(
            of: find.byType(ThemeSettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final menu = find.descendant(
      of: row,
      matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
    );
    await tapF(c, menu);
    await c.tester.tap(find.text(item).last);
    await settle(c, 4);
  }

  /// The autofill settings' rows (the star of each row carries the row).
  Finder afMenus(_SCtx c) => find.descendant(
    of: find.byType(AutofillPresetScreen),
    matching: find.byType(PopupMenuButton<String>),
  );

  /// Ends choosing autofill settings (the row menus are not shown while
  /// choosing), the way a user does: 全解除.
  Future<void> leaveSelection(_SCtx c) async {
    for (final f in [
      find.byTooltip(c.l10n.homeSelectionAllDeselect),
      find.text(c.l10n.homeSelectionAllDeselect),
    ]) {
      final inScreen = find.descendant(
        of: find.byType(AutofillPresetScreen),
        matching: f,
      );
      if (inScreen.hitTestable().evaluate().isNotEmpty) {
        await tapF(c, inScreen.hitTestable());
        c.notes.remove('af.selected');
        return;
      }
    }
  }

  Future<void> afMenu(_SCtx c, int index, String item) async {
    await leaveSelection(c);
    final menus = afMenus(c);
    if (menus.evaluate().length <= index) {
      c.log.add('(no autofill row $index)');
      return;
    }
    await tapF(c, menus.at(index));
    await c.tester.tap(find.text(item).last);
    await settle(c, 4);
  }

  String afName(_SCtx c, int index) {
    final presets = c.autofill.presets;
    return index < presets.length ? presets[index].displayName(c.l10n) : '';
  }

  /// Exports the first autofill setting as a share card and returns the
  /// shared PNG's path (null, with a problem recorded, when it cannot).
  ///
  /// The row menu no longer shares straight away: it makes the card, shows
  /// it in the created-card dialog, and only the dialog's share button
  /// shares it (the old .niafill export shared from the menu itself).
  Future<String?> exportAfShareCard(_SCtx c) async {
    if (c.autofill.presets.isEmpty) {
      c.problem('書き出し: no autofill setting to export');
      return null;
    }
    final exportedId = c.autofill.presets.first.id;
    final before = c.shared.length;
    await afMenu(c, 0, c.l10n.shareCardExportMenu);
    final created = inDialog(find.text(c.l10n.shareCardCreatedTitle));
    // Making the card (drawing, writing and re-reading the PNG) is real
    // asynchronous work and can take seconds on a busy CI machine.
    final shown = await waitUntil(
      c,
      () => created.evaluate().isNotEmpty,
      rounds: 300,
    );
    if (!shown) {
      final snack = find
          .descendant(
            of: find.byType(SnackBar),
            matching: find.bySubtype<Text>(),
          )
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .join(' ');
      c.problem(
        '書き出し did not show the created share card (notice "$snack", '
        'errors ${AppErrorReporter.recentErrors.take(2).map(_short).toList()})',
      );
      await closeOverlays(c);
      return null;
    }
    if (inDialog(find.byType(Image)).evaluate().isEmpty) {
      c.problem('書き出し: the created-card dialog shows no card');
    }
    final share = inDialog(find.text(c.l10n.commonShare));
    if (share.evaluate().isEmpty) {
      c.problem('書き出し: the created-card dialog has no share button');
      await closeOverlays(c);
      return null;
    }
    await tapF(c, share);
    final done = await waitUntil(
      c,
      () => c.shared.length > before && !c.dialogOpen,
      rounds: 60,
    );
    if (!done || c.shared.length == before) {
      c.problem(
        '書き出し shared nothing from the created-card dialog '
        '(dialog open: ${c.dialogOpen})',
      );
      await closeOverlays(c);
      return null;
    }
    final paths = c.shared.last;
    final path = paths.firstOrNull;
    final bytes = path != null && File(path).existsSync()
        ? File(path).readAsBytesSync()
        : const <int>[];
    final isPng =
        bytes.length > 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47;
    if (paths.length != 1 || path == null || !path.endsWith('.png') || !isPng) {
      c.problem('書き出し shared $paths, not one PNG share card');
      return null;
    }
    c.notes['shareCard'] = path;
    c.notes['shareCard.presetId'] = exportedId;
    return path;
  }

  // ─── The operations ───────────────────────────────────────────────────

  final ops = <_Op>[
    // Theme & appearance.
    _Op(
      'themeAdopt',
      (c) async {
        if (!await goTo(c, _Screen.theme)) return;
        final now = c.theme.current;
        final other = c.theme.presets.firstWhere(
          (p) =>
              p.accentColor != now.accentColor ||
              p.panelBgColor != now.panelBgColor,
        );
        c.notes['theme.before'] = now;
        final row = presetRow(c, other.id);
        await c.tester.scrollUntilVisible(
          row,
          120,
          scrollable: find
              .descendant(
                of: find.byType(ThemeSettingsScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await c.tester.ensureVisible(row);
        await c.tester.pumpAndSettle();
        final box = c.tester.getRect(row);
        await c.tester.tapAt(Offset(box.left + 40, box.center.dy));
        await settle(c, 4);
        if (find.byType(SnackBar).evaluate().isEmpty) {
          c.log.add('(no notice after tapping the theme row at $box)');
        }
        c.notes['theme.adopted'] = other;
        if (c.theme.current.accentColor != other.accentColor ||
            c.theme.current.panelBgColor != other.panelBgColor) {
          c.problem('tapping ${other.name} did not take its colours');
        }
      },
      lastingCheck: (c) {
        final want = c.notes['theme.adopted'] as AppThemePreset?;
        if (want != null && c.theme.current.panelBgColor != want.panelBgColor) {
          c.problem('the adopted theme colours are gone');
        }
      },
      lostBy: {..._themeOps, 'transferImport'},
    ),
    _Op('themeUndo', (c) async {
      if (!await goTo(c, _Screen.theme)) return;
      final undo = find.widgetWithText(SnackBarAction, c.l10n.homeUndoAction);
      if (undo.evaluate().isEmpty) {
        c.log.add('themeUndo: no 元に戻す shown');
        return;
      }
      for (var i = 0; i < 10 && undo.hitTestable().evaluate().isEmpty; i++) {
        await c.tester.pump(const Duration(milliseconds: 100));
      }
      await tapF(c, undo);
      final before = c.notes['theme.before'] as AppThemePreset?;
      if (before != null &&
          c.theme.current.panelBgColor != before.panelBgColor) {
        c.problem('元に戻す did not bring the colours back');
      }
    }),
    _Op(
      'themeColor',
      (c) async {
        if (!await goTo(c, _Screen.theme)) return;
        final tile = await reveal(
          c,
          ThemeSettingsScreen,
          find.descendant(
            of: find.byType(ThemeSettingsScreen),
            matching: find.text(c.l10n.themeColorAccent),
          ),
        );
        // A notice at the bottom may cover it for a few seconds.
        await c.tester.ensureVisible(tile);
        await waitUntil(
          c,
          () => tile.hitTestable().evaluate().isNotEmpty,
          rounds: 60,
        );
        await tapF(c, tile);
        final hex = find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              RegExp(
                r'^#?[0-9A-Fa-f]{6,8}$',
              ).hasMatch(w.controller?.text ?? ''),
        );
        if (hex.evaluate().isEmpty) {
          c.problem('the colour picker has no colour code');
          await closeOverlays(c);
          return;
        }
        await c.tester.enterText(hex.first, '#12A05E');
        await c.tester.testTextInput.receiveAction(TextInputAction.done);
        await settle(c, 3);
        final close = inDialog(find.byTooltip(c.l10n.commonClose));
        await tapF(c, close);
        c.notes['theme.accent'] = 0xFF12A05E;
        if (c.theme.current.accentColor.toARGB32() != 0xFF12A05E) {
          c.problem(
            'the accent is ${c.theme.current.accentColor}, not #12A05E',
          );
        }
      },
      lastingCheck: (c) {
        if (c.notes['theme.accent'] case final int want
            when c.theme.current.accentColor.toARGB32() != want) {
          c.problem('the chosen accent colour is gone');
        }
      },
      lostBy: {..._themeOps, 'transferImport'},
    ),
    _Op('themeDuplicate', (c) async {
      if (!await goTo(c, _Screen.theme)) return;
      final n = c.theme.presets.length;
      await themeRowMenu(
        c,
        c.theme.presets.first.id,
        c.l10n.themeDuplicateAction,
      );
      if (c.theme.presets.length != n + 1) {
        c.problem('複製 made ${c.theme.presets.length - n} themes');
      }
    }),
    _Op('themeDelete', (c) async {
      if (!await goTo(c, _Screen.theme)) return;
      final own = c.theme.presets.where(
        (p) => p.id.startsWith('theme_') && !p.isFavorite,
      );
      if (own.isEmpty) {
        c.log.add('themeDelete: no theme of one\'s own');
        return;
      }
      final id = own.last.id;
      await themeRowMenu(c, id, c.l10n.commonDelete);
      final confirm = inDialog(find.byType(FilledButton));
      if (confirm.evaluate().isNotEmpty) await tapF(c, confirm.last);
      if (c.theme.presets.any((p) => p.id == id)) {
        c.problem('削除 left the theme');
      }
    }),

    // Language (the basic settings sheet).
    _Op(
      'language',
      (c) async {
        if (!await goTo(c, _Screen.settings)) return;
        final next = c.settings.language == 'ja' ? 'en' : 'ja';
        await tapSettingsRow(c, c.l10n.settingsBasicTitle);
        final row = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text(c.l10n.settingsLanguage),
        );
        await tapF(c, row);
        final label = next == 'en'
            ? c.l10n.settingsLanguageEnglish
            : c.l10n.settingsLanguageJapanese;
        await tapF(
          c,
          find.descendant(
            of: find.byType(SimpleDialog),
            matching: find.text(label),
          ),
          rounds: 6,
        );
        await closeOverlays(c);
        c.notes['language'] = next;
        if (c.settings.language != next) {
          c.problem('choosing $next left the language ${c.settings.language}');
        }
      },
      lastingCheck: (c) {
        final want = c.notes['language'] as String?;
        if (want != null && c.settings.language != want) {
          c.problem('the language went back to ${c.settings.language}');
        }
      },
      lostBy: {'language'},
    ),

    // Pen input.
    _Op(
      'penStabilize',
      (c) async {
        if (!await goTo(c, _Screen.pen)) return;
        final before = c.settings.strokeStabilization;
        final slider = await reveal(
          c,
          PenSettingsScreen,
          find.byKey(const Key('penSettingsStabilizationSlider')),
        );
        if (slider.evaluate().isEmpty) {
          c.log.add('penStabilize: no slider');
          return;
        }
        await tapF(
          c,
          find.descendant(
            of: slider,
            matching: find.byIcon(Icons.add_circle_outline),
          ),
        );
        c.notes['stab'] = c.settings.strokeStabilization;
        if (c.settings.strokeStabilization <= before) {
          c.problem('＋ left the stabilisation at $before');
        }
      },
      lastingCheck: (c) {
        final want = c.notes['stab'] as int?;
        if (want != null && c.settings.strokeStabilization != want) {
          c.problem(
            'the stabilisation is ${c.settings.strokeStabilization}, '
            'it was set to $want',
          );
        }
      },
      lostBy: {'penStabilize'},
    ),
    _Op(
      'penPalm',
      (c) async {
        if (!await goTo(c, _Screen.pen)) return;
        final was = c.settings.palmRejectionEnabled;
        final sw = await reveal(
          c,
          PenSettingsScreen,
          find.widgetWithText(
            SwitchListTile,
            c.l10n.penSettingsPalmRejectionTitle,
          ),
        );
        await tapF(c, sw);
        c.notes['palm'] = !was;
        if (c.settings.palmRejectionEnabled == was) {
          c.problem('the palm rejection switch did not change');
        }
      },
      lastingCheck: (c) {
        final want = c.notes['palm'] as bool?;
        if (want != null && c.settings.palmRejectionEnabled != want) {
          c.problem('the palm rejection went back');
        }
      },
      lostBy: {'penPalm'},
    ),

    // Workspace.
    _Op(
      'pcMode',
      (c) async {
        if (!await goTo(c, _Screen.workspace)) return;
        final next = c.settings.forcePcMode == null ? true : null;
        final title = next == true
            ? c.l10n.workspacePcModeAlwaysPc
            : c.l10n.workspacePcModeAuto;
        final radio = await reveal(
          c,
          WorkspaceSettingsScreen,
          find.descendant(
            of: find.byType(WorkspaceSettingsScreen),
            matching: find.text(title),
          ),
        );
        await tapF(c, radio, rounds: 6);
        c.notes['pc'] = '$next';
        if (c.settings.forcePcMode != next) {
          c.problem('choosing $title left ${c.settings.forcePcMode}');
        }
      },
      lastingCheck: (c) {
        final want = c.notes['pc'] as String?;
        if (want != null && '${c.settings.forcePcMode}' != want) {
          c.problem('the PC mode went back to ${c.settings.forcePcMode}');
        }
      },
      lostBy: {'pcMode'},
    ),
    _Op(
      'leftHanded',
      (c) async {
        if (!await goTo(c, _Screen.workspace)) return;
        final was = c.settings.isLeftHanded;
        final sw = await reveal(
          c,
          WorkspaceSettingsScreen,
          find.widgetWithText(SwitchListTile, c.l10n.workspaceLeftHandedMode),
        );
        await tapF(c, sw);
        c.notes['left'] = !was;
        if (c.settings.isLeftHanded == was) {
          c.problem('the left-handed switch did not change');
        }
      },
      lastingCheck: (c) {
        final want = c.notes['left'] as bool?;
        if (want != null && c.settings.isLeftHanded != want) {
          c.problem('left-handed mode went back');
        }
      },
      lostBy: {'leftHanded'},
    ),

    // Performance.
    _Op(
      'perfQuality',
      (c) async {
        if (!await goTo(c, _Screen.performance)) return;
        final now = c.perf.qualityLevel;
        final next = now == QualityLevel.low
            ? QualityLevel.high
            : QualityLevel.low;
        final radios = find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == '_RadioRow<QualityLevel>',
        );
        Finder? target;
        for (final e in radios.evaluate()) {
          if ((e.widget as dynamic).value == next) {
            target = find.byWidget(e.widget);
          }
        }
        if (target == null) {
          c.problem('no radio for $next');
          return;
        }
        await tapF(c, target, rounds: 6);
        // A change of the way of saving may ask first.
        final ok = inDialog(find.byType(FilledButton));
        if (ok.evaluate().isNotEmpty) await tapF(c, ok.last, rounds: 6);
        c.notes['quality'] = c.perf.qualityLevel;
        if (c.perf.qualityLevel != next) {
          c.problem('choosing $next left ${c.perf.qualityLevel}');
        }
        if ((c.perf.saveMode == SaveMode.tree) != c.saves.isTreeMode) {
          c.problem(
            'the way of saving is ${c.perf.saveMode}, the saves are '
            '${c.saves.isTreeMode ? 'a tree' : 'slots'}',
          );
        }
      },
      lastingCheck: (c) {
        final want = c.notes['quality'];
        if (want != null && c.perf.qualityLevel != want) {
          c.problem('the quality went back to ${c.perf.qualityLevel}');
        }
      },
      lostBy: {'perfQuality', 'transferImport'},
    ),

    // Storage.
    _Op('storageOpen', (c) async {
      if (!await goTo(c, _Screen.storage)) return;
      await waitStorage(c);
      if (find
          .byKey(const ValueKey('storageBreakdownRetry'))
          .evaluate()
          .isNotEmpty) {
        c.problem('容量削減 could not count the storage');
      }
    }),
    _Op('storageEmptyTrash', (c) async {
      if (!await goTo(c, _Screen.storage)) return;
      await waitStorage(c);
      final row = find.text(c.l10n.storageEmptyTrashButton);
      await waitUntil(c, () => row.evaluate().isNotEmpty, rounds: 30);
      if (row.evaluate().isEmpty) {
        c.log.add('storageEmptyTrash: no row');
        return;
      }
      if (c.projects.trash.isEmpty) {
        c.log.add('storageEmptyTrash: the trash is empty');
        return;
      }
      await tapF(c, row);
      final ok = inDialog(find.byType(FilledButton));
      if (ok.evaluate().isEmpty) {
        c.log.add('storageEmptyTrash: nothing asked (empty?)');
        return;
      }
      await tapF(c, ok.last, rounds: 6);
      await waitUntil(c, () => c.projects.trash.isEmpty && !c.dialogOpen);
      if (c.projects.trash.isNotEmpty) {
        c.problem('ゴミ箱を空にする left ${c.projects.trash.length} works');
      }
    }),
    _Op('storageEraseCancel', (c) async {
      if (!await goTo(c, _Screen.storage)) return;
      final row = find.text(c.l10n.storageEraseAllButton);
      await waitUntil(c, () => row.evaluate().isNotEmpty, rounds: 30);
      final n = c.projects.projects.length;
      await tapF(c, row);
      final cancel = inDialog(find.text(c.l10n.commonCancel));
      if (cancel.evaluate().isEmpty) {
        c.problem('全データを削除 asked nothing');
        await closeOverlays(c);
        return;
      }
      await tapF(c, cancel.last);
      if (c.projects.projects.length != n) {
        c.problem('cancelling 全データを削除 changed the works');
      }
    }),

    // Transfer.
    _Op('transferExport', (c) async {
      final path = await exportTransfer(c);
      c.notes['niatra'] = path;
    }),
    _Op('transferImport', (c) async {
      // The settings as they are now, written out and read straight back.
      final path = await exportTransfer(c);
      if (path == null) return;
      final before = c.liveDigest();
      c.picker.next = path;
      final importButton = find.ancestor(
        of: find.text(c.l10n.transferImport),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      );
      await tapF(c, importButton, rounds: 4);
      // Until the import ends (its button can be pressed again).
      final ended = await waitUntil(
        c,
        () =>
            importButton.evaluate().isNotEmpty &&
            c.tester.widget<ButtonStyleButton>(importButton.first).onPressed !=
                null,
        rounds: 600,
      );
      if (!ended) c.problem('読み込み did not end');
      // A confirmation dialog, if any.
      final ok = inDialog(find.byType(FilledButton));
      if (ok.evaluate().isNotEmpty) await tapF(c, ok.last, rounds: 6);
      c.picker.next = null;
      await settle(c, 4);
      final after = c.liveDigest();
      for (final k in before.keys) {
        if (before[k] != after[k]) {
          c.problem(
            'reading back this device\'s own .niatra changed $k: '
            '${_short(before[k])} → ${_short(after[k])}',
          );
        }
      }
    }),

    // Error log.
    _Op('errorLog', (c) async {
      AppErrorReporter.record(StateError('pair probe'), StackTrace.empty);
      if (!await goTo(c, _Screen.errorLog)) return;
      final copy = find.byKey(const Key('errorLogCopyAll'));
      if (copy.evaluate().isEmpty) {
        c.problem('the error log shows no copy button with an error recorded');
        return;
      }
      await tapF(c, copy);
      if (!(clipboard ?? '').contains('pair probe')) {
        c.problem('コピー put "${_short(clipboard)}" on the clipboard');
      }
    }),

    // Autofill settings.
    _Op(
      'afAdd',
      (c) async {
        if (!await goTo(c, _Screen.autofill)) return;
        final n = c.autofill.presets.length;
        await tapF(c, find.byTooltip(c.l10n.commonAdd).last);
        await tapF(c, find.text(c.l10n.autofillPresetNewDialogTitle).last);
        final field = inDialog(find.byType(TextField));
        if (field.evaluate().isEmpty) {
          c.problem('新規 did not ask for a name');
          return;
        }
        await c.tester.enterText(field.first, 'AF新');
        await c.tester.pump();
        await tapF(c, inDialog(find.text(c.l10n.commonCreate)).last);
        await waitUntil(c, () => c.autofill.presets.length == n + 1);
        if (c.autofill.presets.length != n + 1) {
          c.problem('新規 made ${c.autofill.presets.length - n} settings');
        }
        c.notes['af.added'] = c.autofill.presets
            .where((p) => p.name.startsWith('AF新'))
            .map((p) => p.id)
            .lastOrNull;
      },
      lastingCheck: (c) {
        final id = c.notes['af.added'] as String?;
        if (id != null && !c.autofill.presets.any((p) => p.id == id)) {
          c.problem('the new autofill setting is gone');
        }
      },
      lostBy: {'afDelete'},
    ),
    _Op(
      'afRename',
      (c) async {
        if (!await goTo(c, _Screen.autofill)) return;
        if (c.autofill.presets.isEmpty) return;
        final id = c.autofill.presets.first.id;
        await afMenu(c, 0, c.l10n.commonRename);
        final field = inDialog(find.byType(TextField));
        if (field.evaluate().isEmpty) {
          c.problem('名前を変更 did not open');
          return;
        }
        await c.tester.enterText(field.first, '改名');
        await c.tester.pump();
        await tapF(c, inDialog(find.text(c.l10n.commonChange)).last);
        await waitUntil(
          c,
          () => c.autofill.presets.any((p) => p.id == id && p.name == '改名'),
        );
        c.notes['af.renamed'] = id;
        if (!c.autofill.presets.any((p) => p.id == id && p.name == '改名')) {
          c.problem('the autofill setting was not renamed');
        }
      },
      lastingCheck: (c) {
        final id = c.notes['af.renamed'] as String?;
        if (id == null) return;
        final p = c.autofill.presets.where((p) => p.id == id).firstOrNull;
        if (p != null && p.name != '改名') {
          c.problem('the renamed autofill setting is "${p.name}" again');
        }
      },
      lostBy: {'afRename'},
    ),
    _Op('afDuplicate', (c) async {
      if (!await goTo(c, _Screen.autofill)) return;
      final n = c.autofill.presets.length;
      await afMenu(c, 0, c.l10n.commonDuplicate);
      await waitUntil(c, () => c.autofill.presets.length == n + 1);
      if (c.autofill.presets.length != n + 1) {
        c.problem('複製 made ${c.autofill.presets.length - n} settings');
      }
    }),
    _Op('afDelete', (c) async {
      if (!await goTo(c, _Screen.autofill)) return;
      final presets = c.autofill.presets;
      final index = presets.lastIndexWhere((p) => !p.isFavorite);
      if (index < 0) {
        c.log.add('afDelete: all favourites');
        return;
      }
      final id = presets[index].id;
      await afMenu(c, index, c.l10n.commonDelete);
      final ok = inDialog(
        find.widgetWithText(FilledButton, c.l10n.commonDelete),
      );
      if (ok.evaluate().isEmpty) {
        c.problem('削除 did not ask');
        return;
      }
      await tapF(c, ok.last);
      await waitUntil(c, () => !c.autofill.presets.any((p) => p.id == id));
      if (c.autofill.presets.any((p) => p.id == id)) {
        c.problem('削除 left the autofill setting');
      }
    }),
    _Op('afSelect', (c) async {
      if (!await goTo(c, _Screen.autofill)) return;
      if (c.autofill.presets.isEmpty) return;
      final name = afName(c, 0);
      final row = find.descendant(
        of: find.byType(AutofillPresetScreen),
        matching: find.text(name),
      );
      if (row.evaluate().isEmpty) {
        c.log.add('afSelect: "$name" not shown');
        return;
      }
      await c.tester.longPress(row.first);
      await settle(c, 3);
      c.notes['af.selected'] = {c.autofill.presets.first.id};
    }),
    _Op('afExport', (c) async {
      if (!await goTo(c, _Screen.autofill)) return;
      await exportAfShareCard(c);
    }),
    _Op('afImport', (c) async {
      if (!await goTo(c, _Screen.autofill)) return;
      var path = c.notes['shareCard'] as String?;
      path ??= await exportAfShareCard(c);
      if (path == null) {
        c.problem('nothing to import');
        return;
      }
      // The card holds a setting this device already has, unchanged, so
      // reading it back reports one setting imported and reuses the one
      // here: no conflict question, no second copy.
      final beforeCount = c.autofill.presets.length;
      final before = c.liveDigest()['autofill'];
      final exportedId = c.notes['shareCard.presetId'] as String?;
      // An earlier notice would keep the import's own notice waiting.
      ScaffoldMessenger.of(
        c.tester.element(find.byType(AutofillPresetScreen).first),
      ).clearSnackBars();
      await settle(c, 2);
      c.picker.next = path;
      await tapF(c, find.byTooltip(c.l10n.commonAdd).last);
      final item = find.text(c.l10n.timelineEffectScatterImportCard);
      final sheetShown = await waitUntil(
        c,
        () => item.hitTestable().evaluate().isNotEmpty,
        rounds: 30,
      );
      if (!sheetShown) {
        c.problem('読み込み: the add sheet has no share-card import row');
        c.picker.next = null;
        await closeOverlays(c);
        return;
      }
      await tapF(c, item.last, rounds: 4);
      final success = find.text(
        c.l10n.autofillPresetImportSuccessSnackbar(1),
      );
      final conflict = find.byKey(const Key('autofillShareConflictDialog'));
      final done = await waitUntil(
        c,
        () =>
            success.evaluate().isNotEmpty || conflict.evaluate().isNotEmpty,
        rounds: 80,
      );
      c.picker.next = null;
      if (conflict.evaluate().isNotEmpty) {
        c.problem('読み込み asked about a conflict for the identical card');
        await tapF(c, find.byKey(const Key('autofillShareConflictCancel')));
        return;
      }
      if (!done) {
        final snack = find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.bySubtype<Text>(),
            )
            .evaluate()
            .map((e) => (e.widget as Text).data)
            .join(' ');
        c.problem(
          '読み込み did not report importing 1 setting (notice "$snack", '
          'errors '
          '${AppErrorReporter.recentErrors.take(2).map(_short).toList()})',
        );
        await closeOverlays(c);
        return;
      }
      await settle(c, 3);
      if (c.autofill.presets.length != beforeCount) {
        c.problem(
          '読み込み made ${c.autofill.presets.length - beforeCount} '
          'settings from the identical card',
        );
      }
      final after = c.liveDigest()['autofill'];
      if (before != after) {
        c.problem('読み込み changed the settings: $before → $after');
      }
      if (exportedId != null &&
          !c.autofill.presets.any((p) => p.id == exportedId)) {
        c.problem('読み込み lost the exported setting $exportedId');
      }
    }),
  ];

  Future<void> drive(_SCtx c, _Op op) async {
    try {
      await op.run(c);
    } catch (e) {
      if (e is! StateError && e is! FlutterError) rethrow;
      c.log.add('(could not drive ${op.name} here: ${'$e'.split('\n').first})');
      await closeOverlays(c);
    }
  }

  // ─── The fixture ──────────────────────────────────────────────────────

  Future<_SCtx> open(WidgetTester tester) async {
    tester.view.physicalSize = Size(
      double.tryParse(Platform.environment['PAIRS_WIDTH'] ?? '') ?? 800,
      double.tryParse(Platform.environment['PAIRS_HEIGHT'] ?? '') ?? 1000,
    );
    tester.view.devicePixelRatio = 1;
    final textScale = double.tryParse(
      Platform.environment['PAIRS_SCALE'] ?? '',
    );
    if (textScale != null) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = _SCtx(tester, root, picker);
    current = c;
    AppErrorReporter.recentErrors.clear();
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(providers: providers, child: const NiarimApp()),
    );
    await settle(c, 4);
    final home = tester.element(find.byType(HomeScreen));
    c.projects = home.read<ProjectService>();
    c.settings = home.read<SettingsService>();
    c.theme = home.read<ThemeService>();
    c.autofill = home.read<AutofillPresetService>();
    c.perf = home.read<PerformanceService>();
    c.saves = home.read<SaveTreeService>();
    await tester.runAsync(() async {
      for (final name in ['作品A', '捨てた']) {
        final p = await c.projects.createProject(
          name: name,
          fps: 6,
          durationSeconds: 1,
          backgroundColor: 0xFFFFFFFF,
          exportWidth: 64,
          exportHeight: 36,
        );
        await c.projects.saveProject(p.id);
        if (name == '捨てた') await c.projects.deleteProject(p.id);
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await settle(c, 3);
    appRouter.push('/settings');
    await settle(c, 6);
    expect(c.screen, _Screen.settings);
    return c;
  }

  // ─── The pairs ────────────────────────────────────────────────────────

  List<String>? listFrom(String name) {
    final v = Platform.environment[name];
    if (v == null || v.trim().isEmpty) return null;
    return v
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  final sequenceOnly = Platform.environment['PAIRS_SEQ'] != null;
  final onlyA = sequenceOnly ? const <String>[] : listFrom('PAIRS_A');
  final onlyB = listFrom('PAIRS_B');
  final only = listFrom('PAIRS_ONLY');
  final runAll = Platform.environment['PAIRS_ALL'] != null;
  final guard =
      !runAll &&
      !sequenceOnly &&
      onlyA == null &&
      onlyB == null &&
      only == null;
  final names = {for (final op in ops) op.name};
  for (final pair in _guardPairs) {
    if (!pair.split('>').every(names.contains)) {
      throw StateError('a guard pair names an unknown operation: $pair');
    }
  }

  final sequenceCount =
      int.tryParse(Platform.environment['PAIRS_SEQ'] ?? '') ?? 0;
  if (sequenceCount > 0) {
    final sequenceLength =
        int.tryParse(Platform.environment['PAIRS_SEQ_LEN'] ?? '') ?? 10;
    final random = math.Random(
      int.tryParse(Platform.environment['PAIRS_SEED'] ?? '') ?? 1,
    );
    for (var index = 0; index < sequenceCount; index++) {
      final sequenceNumber = index + 1;
      final sequence = [
        for (var step = 0; step < sequenceLength; step++)
          ops[random.nextInt(ops.length)],
      ];
      final name = sequence.map((op) => op.name).join(' > ');
      testWidgets('random sequence $sequenceNumber: $name', (tester) async {
        final c = await open(tester);
        final completed = <_Op>[];
        for (var step = 0; step < sequence.length; step++) {
          final op = sequence[step];
          c.log.add('step ${step + 1}: ${op.name}');
          await drive(c, op);
          await settle(c, 2);
          completed.add(op);
          for (final (i, earlier) in completed.indexed) {
            final later = sequence
                .skip(i + 1)
                .take(step - i)
                .map((op) => op.name);
            if (!later.any(earlier.lostBy.contains)) {
              earlier.lastingCheck?.call(c);
            }
          }
          expectShown(c, 'after step ${step + 1} (${op.name})');
          await expectSaved(c, 'after step ${step + 1} (${op.name})');
        }
        await goTo(c, _Screen.settings);
        expectShown(c, 'back on the settings list');
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        debugPrint('NOTES sequence $sequenceNumber: ${c.log.join(' | ')}');
        if (c.problems.isNotEmpty) {
          fail('sequence $sequenceNumber:\n${c.log.join('\n')}');
        }
      });
    }
  }

  for (final a in ops) {
    if (onlyA != null && !onlyA.contains(a.name)) continue;
    for (final b in ops) {
      if (onlyB != null && !onlyB.contains(b.name)) continue;
      if (only != null && !only.contains('${a.name}>${b.name}')) continue;
      if (guard && !_guardPairs.contains('${a.name}>${b.name}')) continue;
      testWidgets('${a.name} > ${b.name}', (tester) async {
        final c = await open(tester);
        c.log.add('A: ${a.name}');
        await drive(c, a);
        await settle(c, 2);
        expectShown(c, 'after ${a.name}');
        await expectSaved(c, 'after ${a.name}');

        c.log.add('B: ${b.name}');
        await drive(c, b);
        await settle(c, 2);
        expectShown(c, 'after ${a.name} > ${b.name}');
        if (!a.lostBy.contains(b.name)) a.lastingCheck?.call(c);
        await expectSaved(c, 'after ${a.name} > ${b.name}');

        // Back to the settings list: the screens below still match.
        await goTo(c, _Screen.settings);
        expectShown(c, 'back on the settings list');
        final e = tester.takeException();
        if (e != null) c.problem('exception at the end: $e');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        debugPrint('NOTES ${a.name} > ${b.name}: ${c.log.join(' | ')}');
        if (c.problems.isNotEmpty) {
          fail('${a.name} > ${b.name}:\n${c.log.join('\n')}');
        }
      });
    }
  }
}

String _short(String? s) {
  if (s == null) return 'null';
  return s.length > 80 ? '${s.substring(0, 80)}…' : s;
}
