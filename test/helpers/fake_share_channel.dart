import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/utils/app_error_reporter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import 'fake_path_provider.dart';

/// 共有のネイティブ側の代わり。呼ばれた回数と渡された内容を覚え、
/// 「共有の仕組みが無い」「失敗」「閉じた」「まだ開いている」を再現する
/// （外へは何も送らない）。書類・一時フォルダは作業用のフォルダへ向ける。
class FakeShareChannel {
  static const _share = MethodChannel('dev.fluttercommunity.plus/share');
  static const _paths = MethodChannel('plugins.flutter.io/path_provider');

  /// ネイティブの共有が呼ばれた回数。
  int calls = 0;

  /// 投げる例外（無ければ[result]を返す）。
  Object? failure;

  /// ネイティブが返す値。空文字は「共有シートを閉じた」。
  String result = 'audit.synthetic.status';

  /// 共有シートが開いたままの状態（終わるまで返さない）。
  Completer<String>? pending;

  final requests = <Map<dynamic, dynamic>>[];
  late Directory directory;
  bool _writesBroken = false;

  /// 書類・一時フォルダの場所を「ふつうのファイルの下」に変えて、そこへの
  /// 書き込み（書き出し・共有ファイルの作成）を失敗させる。[fixWrites]で戻す。
  void breakWrites() {
    File('${directory.path}/not_a_folder').writeAsStringSync('x');
    _writesBroken = true;
  }

  void fixWrites() => _writesBroken = false;

  /// 最後の共有で渡されたファイルのパス。
  List<String> get lastPaths => (requests.last['paths'] as List).cast<String>();

  void install() {
    // 失敗が記録されたことを件数で確かめるので、前のテストの分を消しておく
    // （記録は新しい20件までで、いっぱいになると件数が増えない）。
    AppErrorReporter.recentErrors.clear();
    calls = 0;
    failure = null;
    result = 'audit.synthetic.status';
    pending = null;
    requests.clear();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    directory = Directory.systemTemp.createTempSync('niarim_share_sites_');
    _writesBroken = false;
    messenger.setMockMethodCallHandler(
      _paths,
      (_) async => _writesBroken
          ? '${directory.path}/not_a_folder/inside'
          : directory.path,
    );
    installFakePathProvider(
      () => _writesBroken
          ? '${directory.path}/not_a_folder/inside'
          : directory.path,
    );
    // Linuxではshare_plusの実装がDart側でUnimplementedErrorを投げるため、
    // MethodChannelのモックだけでは共有を再現できない。プラットフォーム
    // 実装そのものを差し替える。
    SharePlatform.instance = _FakeSharePlatform(this);
    messenger.setMockMethodCallHandler(_share, (call) async {
      if (call.method != 'share') throw StateError('Unexpected share method');
      calls++;
      requests.add(Map<dynamic, dynamic>.from(call.arguments as Map));
      if (pending != null) return pending!.future;
      if (failure != null) throw failure!;
      return result;
    });
  }

  void remove() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_paths, null);
    messenger.setMockMethodCallHandler(_share, null);
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  }
}

/// 画面に出ている文をすべて集める（SnackBar・ダイアログ・メニューを含む）。
List<String> visibleTexts(WidgetTester tester) => [
  for (final text in tester.widgetList<RichText>(find.byType(RichText)))
    text.text.toPlainText(),
];

/// 利用者に見せてはいけない内部の文（例外の型・OSの文）が出ていないこと。
void expectNoInternalText(
  WidgetTester tester, {
  Iterable<String> also = const [],
  String? reason,
}) {
  final shown = visibleTexts(tester);
  for (final word in [
    'UnimplementedError',
    'UnsupportedError',
    'MissingPluginException',
    'PlatformException',
    ...also,
  ]) {
    if (word.isEmpty) continue;
    expect(
      shown.where((text) => text.contains(word)),
      isEmpty,
      reason: '${reason ?? ''} 「$word」が画面に出ている',
    );
  }
}

/// 「…に失敗しました: {error}」の、例外の文より前の部分。
String failureLead(String Function(String error) message) =>
    message('\u0001').split('\u0001').first.trim();

int _materializedCount = 0;

/// 本物のMethodChannelShareがする「pathの無いXFile（fromData）を
/// 一時フォルダへ書いてfileNameOverridesの名前で渡す」を再現する。
/// これが無いとfromDataのpathは空文字で、受け取る側は実在しない
/// ファイルを見る（引き継ぎ書き出しがshared nullになった）。
Future<List<String>> _materializedPaths(ShareParams params) async {
  final files = params.files ?? const <XFile>[];
  final overrides = params.fileNameOverrides;
  final paths = <String>[];
  for (final (index, file) in files.indexed) {
    if (file.path.isNotEmpty) {
      paths.add(file.path);
      continue;
    }
    final temp = await getTemporaryDirectory();
    final dir = Directory('${temp.path}/fake_share_${_materializedCount++}');
    await dir.create(recursive: true);
    final name = (overrides != null && index < overrides.length)
        ? overrides[index]
        : (file.name.isNotEmpty ? file.name : 'shared.bin');
    final path = '${dir.path}/$name';
    await File(path).writeAsBytes(await file.readAsBytes());
    paths.add(path);
  }
  return paths;
}

/// [FakeShareChannel]へ共有を渡すプラットフォーム実装。
class _FakeSharePlatform extends SharePlatform {
  _FakeSharePlatform(this.owner);

  final FakeShareChannel owner;

  @override
  Future<ShareResult> share(ShareParams params) async {
    final paths = await _materializedPaths(params);
    owner.calls++;
    owner.requests.add({
      'paths': paths,
      'text': params.text,
      'subject': params.subject,
      'title': params.title,
      'originX': params.sharePositionOrigin?.left,
      'originY': params.sharePositionOrigin?.top,
      'originWidth': params.sharePositionOrigin?.width,
      'originHeight': params.sharePositionOrigin?.height,
    });
    if (owner.pending != null) {
      final raw = await owner.pending!.future;
      return ShareResult(
        raw,
        raw.isEmpty ? ShareResultStatus.dismissed : ShareResultStatus.success,
      );
    }
    if (owner.failure != null) throw owner.failure!;
    return ShareResult(
      owner.result,
      owner.result.isEmpty
          ? ShareResultStatus.dismissed
          : ShareResultStatus.success,
    );
  }
}

/// 共有されたファイルのパスを受け取り、共有結果の生文字列を返す
/// 偽のshare_plusプラットフォーム実装を入れる。
void installFakeSharePlatform(
  Future<String> Function(List<String> paths) onShare,
) {
  SharePlatform.instance = _CallbackSharePlatform(onShare);
}

class _CallbackSharePlatform extends SharePlatform {
  _CallbackSharePlatform(this.onShare);

  final Future<String> Function(List<String> paths) onShare;

  @override
  Future<ShareResult> share(ShareParams params) async {
    final raw = await onShare(await _materializedPaths(params));
    return ShareResult(
      raw,
      raw.isEmpty ? ShareResultStatus.dismissed : ShareResultStatus.success,
    );
  }
}
