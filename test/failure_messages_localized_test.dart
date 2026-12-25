import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/autofill/autofill_preset_screen.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/utils/app_error_reporter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/first_use_tooltips.dart';
import 'helpers/pump_real_async.dart';

/// 書き出し・作成・読み込みに失敗したときの文は、画面の言語の理由
/// （`fileFailureReason`・`exportShareFailureText`）で書き、例外の文は
/// エラーの記録（伏せた形）にだけ残す（DISC069）。
///
/// 以前は自動塗り設定の読み込みの失敗が「読み込みに失敗しました:
/// FormatException: Unexpected character (at character 1)」のように例外の文を
/// そのまま出し、レイヤーの全画面のプレビューも描けなかったときに例外の文を
/// 出していた。
class _Picker extends FilePicker {
  List<PlatformFile> files = const [];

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
  }) async => FilePickerResult(files);
}

/// The failure messages whose placeholder takes the reason of a failed file
/// operation (the community messages take `communityErrorText`).
const _fileFailureKeys = [
  'homeSharedImportFailedSnackbar',
  'toneImportFailedSnackbar',
  'toneExportFailedSnackbar',
  'stampExportFailedSnackbar',
  'themeExportFailedSnackbar',
  'exportFailedError',
  'brushExportFailedSnackbar',
  'projectDetailNiashareFailedSnackbar',
  'projectNiashareSavedNotShared',
  'autofillPresetImportFailedSnackbar',
  'autofillPresetExportFailedSnackbar',
  'saveTreeSaveFailedSnackbar',
  'workspaceShareFailedSnackbar',
  'workspaceImportFailedSnackbar',
  'colorPickerShareFailedSnackbar',
  'colorPickerImportFailedSnackbar',
  'shareCardSaveFailedSnackbar',
  'shareCardImportFailedSnackbar',
];

/// Calls that turn a failure into a sentence in the screen language.
final _reasonMakers = RegExp(
  r'^(fileFailureReason|exportShareFailureText|communityErrorText)\(',
);

/// The text of the call's argument list starting at [open] (the `(`).
String _arguments(String source, int open) {
  var depth = 0;
  for (var i = open; i < source.length; i++) {
    final c = source[i];
    if (c == '(') depth++;
    if (c == ')' && --depth == 0) return source.substring(open + 1, i);
  }
  return source.substring(open + 1);
}

void main() {
  test('every file failure message gets a reason in the screen language, '
      'never the text of an exception', () {
    final problems = <String>[];
    final files = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path.replaceAll('\\', '/').contains('lib/l10n/'))
          f,
    ];
    var calls = 0;
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final key in _fileFailureKeys) {
        for (final m in RegExp('\\.$key\\(').allMatches(source)) {
          calls++;
          final argument = _arguments(
            source,
            m.end - 1,
          ).trim().replaceAll(RegExp(r',$'), '');
          final where =
              '${file.path}:'
              '${source.substring(0, m.start).split('\n').length} $key';
          if (_reasonMakers.hasMatch(argument)) continue;
          if (RegExp(r'^[A-Za-z_]\w*$').hasMatch(argument)) {
            // A variable: every value given to it is a reason sentence.
            for (final set in RegExp(
              '\\b$argument\\s*=\\s*([^;]+);',
            ).allMatches(source)) {
              if (!_reasonMakers.hasMatch(set.group(1)!.trim())) {
                problems.add('$where: $argument = ${set.group(1)}');
              }
            }
            continue;
          }
          problems.add('$where($argument)');
        }
      }
      // The text of a caught exception shown as it is.
      for (final m in RegExp(
        r'Text\(\s*(_?\w*[eE]rror|e|err|exception)\.toString\(\)',
      ).allMatches(source)) {
        problems.add(
          '${file.path}:${source.substring(0, m.start).split('\n').length} '
          '${m.group(0)}',
        );
      }
    }
    expect(calls, greaterThan(_fileFailureKeys.length));
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  testWidgets('a broken share card says why in the screen language and keeps '
      'the exception in the error log', (tester) async {
    final picker = _Picker();
    FilePicker.platform = picker;
    SharedPreferences.setMockInitialValues({
      'language': 'fr',
      'first_launch': false,
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final providers = (await tester.runAsync(buildAppProviders))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: Builder(
          builder: (themeContext) => MaterialApp(
            theme: themeContext.watch<ThemeService>().themeData,
            locale: const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const AutofillPresetScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final l10n = AppLocalizations.of(
      tester.element(find.byType(AutofillPresetScreen)),
    )!;
    final broken = Uint8List.fromList(utf8.encode('not a preset {'));
    picker.files = [
      PlatformFile(name: 'broken.png', size: broken.length, bytes: broken),
    ];
    final logged = AppErrorReporter.recentErrors.length;
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    // ＋ボタンのシートの読み込み行は、共有カード統一後の
    // 「共有カードを読み込む」（旧「読み込み」の行は無い）。
    final importRow = find.text(l10n.timelineEffectScatterImportCard);
    expect(importRow, findsOneWidget, reason: '共有カードを読み込む行がある');
    await tester.tap(importRow);
    final failure = find.text(
      l10n.autofillPresetImportFailedSnackbar(l10n.fileFailureReasonFormat),
    );
    for (var i = 0; i < 50 && failure.evaluate().isEmpty; i++) {
      await pumpRealAsync(tester, const Duration(milliseconds: 200));
    }
    expect(failure, findsOneWidget);
    expect(find.textContaining('FormatException'), findsNothing);
    expect(AppErrorReporter.recentErrors.length, greaterThan(logged));
    expect(AppErrorReporter.recentErrors.first, contains('FormatException'));
    await tester.pump(const Duration(seconds: 6));
  });
}
