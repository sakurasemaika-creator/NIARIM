import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/services/app_directories.dart';
import 'package:niarim/utils/file_failure_reason.dart';
import 'package:niarim/engine/export_engine.dart';

/// xdg-user-dirs フォールバック（不具合1）の設定読み取りと、
/// FFmpeg セッション作成失敗の理由文（不具合8）。
void main() {
  group('xdgDocumentsDirFromConfig', () {
    test(r'$HOME 付きの XDG_DOCUMENTS_DIR を読む', () {
      expect(
        xdgDocumentsDirFromConfig(
          '# XDG user dirs\nXDG_DOCUMENTS_DIR="\$HOME/Documents"\n',
          '/home/user',
        ),
        '/home/user/Documents',
      );
    });

    test(r'絶対パス・${HOME}・相対パスを読む', () {
      expect(
        xdgDocumentsDirFromConfig(
          'XDG_DOCUMENTS_DIR="/data/docs"\n',
          '/home/user',
        ),
        '/data/docs',
      );
      expect(
        xdgDocumentsDirFromConfig(
          'XDG_DOCUMENTS_DIR="\${HOME}/mydocs"\n',
          '/home/user',
        ),
        '/home/user/mydocs',
      );
      expect(
        xdgDocumentsDirFromConfig('XDG_DOCUMENTS_DIR="docs"\n', '/home/user'),
        '/home/user/docs',
      );
    });

    test('設定が無い・空なら null', () {
      expect(
        xdgDocumentsDirFromConfig(
          'XDG_DESKTOP_DIR="\$HOME/Desktop"\n',
          '/home/u',
        ),
        isNull,
      );
      expect(
        xdgDocumentsDirFromConfig('XDG_DOCUMENTS_DIR=""\n', '/home/u'),
        isNull,
      );
      expect(xdgDocumentsDirFromConfig('', '/home/u'), isNull);
    });
  });

  testWidgets('FFmpeg セッション作成失敗はエンコード機能不足の理由になる', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            final l10n = AppLocalizations.of(context)!;
            return Text(
              fileFailureReason(
                l10n,
                const ExportEncodingUnavailableException(),
              ),
            );
          },
        ),
      ),
    );
    expect(find.text('動画のエンコードに必要な機能がこの端末にありません。'), findsOneWidget);
  });

  group('appDocumentsDirectory', () {
    const channel = MethodChannel('plugins.flutter.io/path_provider');

    test('場所が無いときはフォールバック先を返す（xdg-user-dirs 不在の再現）', () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getApplicationDocumentsDirectory') {
          // path_provider が返す null は MissingPlatformDirectoryException
          // になる（xdg-user-dir 実行ファイルが無いときと同じ）。
          return null;
        }
        return Directory.systemTemp.path;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(channel, null),
      );
      final dir = await appDocumentsDirectory();
      // フォールバック先（XDG_DOCUMENTS_DIR・$HOME/Documents・
      // .local/share 配下）のいずれかで、ホーム配下に実在する。
      expect(dir.existsSync(), isTrue);
      expect(
        dir.path.startsWith('${Platform.environment['HOME']}/'),
        isTrue,
      );
    });

    test('それ以外の失敗はそのまま伝える', () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getApplicationDocumentsDirectory') {
          throw PlatformException(code: 'unavailable');
        }
        return Directory.systemTemp.path;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(channel, null),
      );
      await expectLater(
        appDocumentsDirectory(),
        throwsA(isA<PlatformException>()),
      );
    });
  });
}
