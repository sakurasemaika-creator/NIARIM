import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_windows/webview_windows.dart';

import '../../../l10n/app_localizations.dart';
import 'community_youtube_player.dart' show CommunityPlayerHandle;

/// Windows版の広場YouTube再生。Android/iOSの youtube_player_iframe は
/// Windows未対応のため、WebView2 の中で公式YouTube IFrame APIをそのまま
/// 表示する。動画ファイルの取得や生ストリーム再生はしない（Android側と
/// 同じ決まり）。操作（再生・一時停止・シーク・全画面）はYouTubeの
/// プレーヤー自身のものを使い、外側との連携（再生状態・終了・再生位置・
/// 公開状態の再確認）だけをJSブリッジで受け渡す。
///
/// WebView2ランタイムが無い環境では、同梱したMicrosoft公式の
/// Evergreen Bootstrapper（MicrosoftEdgeWebview2Setup.exe、exeの隣に
/// 配置）でランタイムを入れてから、そのまま再生を再開する。
/// 実行前に必ずAuthenticode署名（Microsoft Corporation署名）を
/// ネイティブ側で検証し、検証できないファイルは決して実行しない。
/// 「YouTubeでみる」は予備として小さく残す。
class WindowsYoutubePlayer extends StatefulWidget {
  const WindowsYoutubePlayer({
    super.key,
    required this.videoId,
    required this.playing,
    this.active = true,
    this.startSeconds,
    this.handle,
    this.onEnded,
    this.validatePlayback,
    this.onPlayingChanged,
  });

  final String videoId;
  final bool playing;
  final bool active;
  final double? startSeconds;
  final CommunityPlayerHandle? handle;
  final void Function(VoidCallback replay)? onEnded;
  final Future<bool> Function()? validatePlayback;
  final ValueChanged<bool>? onPlayingChanged;

  @override
  State<WindowsYoutubePlayer> createState() => _WindowsYoutubePlayerState();
}

/// IFrame APIを読み込む最小のHTML。仮想ホスト（https://niarim.player）から
/// 配信することで、YouTubeが求める識別可能なorigin/refererを持たせる
/// （Android側が origin に applicationId を渡しているのと同じ理由。
/// originが無いと Error 153 で再生できない）。
const String windowsYoutubePlayerHtml = '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
html, body { margin: 0; padding: 0; background: #000; height: 100%; overflow: hidden; }
#player, iframe { width: 100%; height: 100%; border: 0; }
</style>
</head>
<body>
<div id="player"></div>
<script>
var params = new URLSearchParams(location.search);
var niarimPlayer = null;
function niarimPost(obj) {
  if (window.chrome && window.chrome.webview) {
    window.chrome.webview.postMessage(JSON.stringify(obj));
  }
}
var tag = document.createElement('script');
tag.src = 'https://www.youtube.com/iframe_api';
document.head.appendChild(tag);
function onYouTubeIframeAPIReady() {
  niarimPlayer = new YT.Player('player', {
    host: 'https://www.youtube-nocookie.com',
    videoId: params.get('v'),
    playerVars: {
      autoplay: params.get('autoplay') === '1' ? 1 : 0,
      controls: 1,
      playsinline: 1,
      fs: 1,
      rel: 0,
      start: Math.floor(parseFloat(params.get('start') || '0')),
      origin: location.origin,
      widget_referrer: location.origin
    },
    events: {
      onReady: function (e) { niarimPost({type: 'ready'}); },
      onStateChange: function (e) { niarimPost({type: 'state', state: e.data}); },
      onError: function (e) { niarimPost({type: 'error', code: e.data}); }
    }
  });
}
window.niarimPlay = function () {
  if (niarimPlayer && niarimPlayer.playVideo) niarimPlayer.playVideo();
};
window.niarimPause = function () {
  if (niarimPlayer && niarimPlayer.pauseVideo) niarimPlayer.pauseVideo();
};
window.niarimLoad = function (videoId, autoplay) {
  if (!niarimPlayer) return;
  if (autoplay) {
    niarimPlayer.loadVideoById(videoId);
  } else {
    niarimPlayer.cueVideoById(videoId);
  }
};
window.niarimTime = function () {
  if (niarimPlayer && niarimPlayer.getCurrentTime) {
    return niarimPlayer.getCurrentTime();
  }
  return 0;
};
</script>
</body>
</html>
''';

/// YouTube動画IDの形式（11文字）。videoIdはサーバー／投稿データ由来で、
/// executeScriptの文字列へ埋め込むため、形式外の値は一切WebViewへ渡さない
/// （引用符や括弧を含む値でのJSインジェクション防止）。

/// The script that loads [videoId] in the player page. The id is
/// JSON-encoded, never interpolated raw, so no id value can break out
/// of the string literal into the page's script.
String windowsYoutubeLoadScript(String videoId, {required bool autoplay}) =>
    'window.niarimLoad(${jsonEncode(videoId)}, $autoplay)';

bool isValidWindowsYoutubeVideoId(String videoId) =>
    RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId);

/// JSブリッジから届くメッセージの解釈。テストで確かめられるよう純関数にする。
({String type, int? state, int? code})? parseWindowsYoutubeMessage(
  Object? message,
) {
  if (message is! String) return null;
  try {
    final decoded = jsonDecode(message);
    if (decoded is! Map) return null;
    final type = decoded['type'];
    // The bridge only ever sends these three; anything else (a navigated
    // page posting forged messages) is ignored.
    if (type is! String ||
        (type != 'ready' && type != 'state' && type != 'error')) {
      return null;
    }
    return (
      type: type,
      state: decoded['state'] is int ? decoded['state'] as int : null,
      code: decoded['code'] is int ? decoded['code'] as int : null,
    );
  } catch (_) {
    return null;
  }
}

/// ブートストラッパーを実行してよいかの判定。ファイルが存在し、かつ
/// Authenticode署名の検証（Microsoft Corporation署名）が通った場合
/// だけ実行を許す。検証結果が得られない場合はfalse側に倒す。
bool canRunWebView2Bootstrapper({
  required bool bootstrapperExists,
  required bool signatureValid,
}) => bootstrapperExists && signatureValid;

/// ネイティブ側（windows/runner/authenticode_channels.cpp）の
/// WinVerifyTrust＋署名者確認で、ブートストラッパーの署名を検証する。
/// チャネルが無い・例外・true以外はすべて検証失敗として扱う
/// （fail closed）。テストではチャネルを差し替えられるよう引数で受ける。
Future<bool> verifyWebView2BootstrapperSignature(
  String path, {
  MethodChannel channel = const MethodChannel('com.niarim.niarim/authenticode'),
}) async {
  try {
    final result = await channel.invokeMethod<bool>(
      'verifyMicrosoftSignature',
      <String, String>{'path': path},
    );
    return result == true;
  } catch (_) {
    return false;
  }
}

class _WindowsYoutubePlayerState extends State<WindowsYoutubePlayer> {
  WebviewController? _controller;
  StreamSubscription<dynamic>? _messages;
  bool _ready = false;
  bool _failed = false;

  /// WebView2ランタイムが無く、同梱ブートストラッパーで入れられる状態。
  bool _runtimeMissing = false;
  bool _installingRuntime = false;
  bool _runtimeInstallFailed = false;
  bool _endedReported = false;
  bool _verifyingPlayback = false;

  /// YT.PlayerState: -1未開始 / 0終了 / 1再生中 / 2一時停止 / 3バッファ中 / 5頭出し済み
  int _lastState = -1;

  static bool _environmentReady = false;

  @override
  void initState() {
    super.initState();
    widget.handle?.bind(_position);
    unawaited(_init());
  }

  Future<({double seconds, bool playing})?> _position() async {
    final controller = _controller;
    if (controller == null || !_ready) return null;
    final value = await controller.executeScript('window.niarimTime()');
    final seconds = value is num ? value.toDouble() : 0.0;
    return (seconds: seconds, playing: _lastState == 1);
  }

  Future<void> _ensureEnvironment(Directory supportDir) async {
    if (_environmentReady) return;
    try {
      await WebviewController.initializeEnvironment(
        userDataPath: '${supportDir.path}${Platform.pathSeparator}webview2',
        // 広場のプレーヤーは画面を開いたら再生する作り（Android側と同じ）。
        // ユーザー操作なしの自動再生を許可しないと、再生ボタン待ちになる。
        additionalArguments: '--autoplay-policy=no-user-gesture-required',
      );
    } catch (_) {
      // 既に初期化済み（別のプレーヤーが先に作った）場合はそのまま使う。
    }
    _environmentReady = true;
  }

  Future<void> _init() async {
    if (!isValidWindowsYoutubeVideoId(widget.videoId)) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    try {
      final version = await WebviewController.getWebViewVersion();
      if (version == null) {
        // WebView2ランタイムが無い。同梱ブートストラッパーが存在し、
        // Microsoft署名の検証も通る場合だけインストール案内を出す。
        // 署名が検証できないファイル（差し替え・破損）は実行候補に
        // せず、従来どおり失敗表示（YouTubeでみる）にする。
        final bootstrapper = _bootstrapperFile();
        final exists = bootstrapper.existsSync();
        final signatureValid =
            exists &&
            await verifyWebView2BootstrapperSignature(bootstrapper.path);
        if (mounted) {
          setState(() {
            if (canRunWebView2Bootstrapper(
              bootstrapperExists: exists,
              signatureValid: signatureValid,
            )) {
              _runtimeMissing = true;
            } else {
              _failed = true;
            }
          });
        }
        return;
      }
      final supportDir = await getApplicationSupportDirectory();
      await _ensureEnvironment(supportDir);
      final playerDir = Directory(
        '${supportDir.path}${Platform.pathSeparator}youtube_player',
      );
      await playerDir.create(recursive: true);
      await File(
        '${playerDir.path}${Platform.pathSeparator}index.html',
      ).writeAsString(windowsYoutubePlayerHtml);

      final controller = WebviewController();
      _controller = controller;
      await controller.initialize();
      if (!mounted) return;
      await controller.setBackgroundColor(Colors.black);
      await controller.setPopupWindowPolicy(WebviewPopupWindowPolicy.deny);
      _messages = controller.webMessage.listen(_onMessage);
      await controller.addVirtualHostNameMapping(
        'niarim.player',
        playerDir.path,
        WebviewHostResourceAccessKind.denyCors,
      );
      final autoplay = widget.playing && widget.active;
      final start = widget.startSeconds ?? 0;
      await controller.loadUrl(
        'https://niarim.player/index.html'
        '?v=${Uri.encodeComponent(widget.videoId)}'
        '&autoplay=${autoplay ? 1 : 0}'
        '&start=${start.toStringAsFixed(3)}',
      );
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onMessage(dynamic message) {
    if (!mounted) return;
    final parsed = parseWindowsYoutubeMessage(message);
    if (parsed == null) return;
    switch (parsed.type) {
      case 'ready':
        _ready = true;
        // 読み込み中に再生・停止の希望が変わっていたら合わせる。
        unawaited(_applyPlayback());
      case 'error':
        if (!_failed) setState(() => _failed = true);
      case 'state':
        final state = parsed.state;
        if (state == null || state == _lastState) return;
        _lastState = state;
        if (state == 1) {
          _endedReported = false;
          widget.onPlayingChanged?.call(true);
          if (widget.validatePlayback != null && !_verifyingPlayback) {
            unawaited(_recheckNativePlay());
          }
        } else if (state == 2 || state == 0) {
          widget.onPlayingChanged?.call(false);
        }
        if (state == 0 && !_endedReported) {
          _endedReported = true;
          widget.onEnded?.call(() {
            if (mounted && widget.active) {
              if (isValidWindowsYoutubeVideoId(widget.videoId)) {
                unawaited(
                  _script(
                    windowsYoutubeLoadScript(widget.videoId, autoplay: true),
                  ),
                );
              }
            }
          });
        }
    }
  }

  Future<void> _recheckNativePlay() async {
    if (_verifyingPlayback) return;
    _verifyingPlayback = true;
    bool allowed = false;
    try {
      allowed = await widget.validatePlayback?.call() ?? true;
    } catch (_) {
      allowed = false;
    } finally {
      _verifyingPlayback = false;
    }
    if (!allowed && mounted) {
      await _script('window.niarimPause()');
    }
  }

  Future<void> _script(String script) async {
    final controller = _controller;
    if (controller == null || !_ready) return;
    try {
      await controller.executeScript(script);
    } catch (_) {
      if (mounted && !_failed) setState(() => _failed = true);
    }
  }

  Future<void> _applyPlayback() async {
    if (widget.active && widget.playing) {
      await _script('window.niarimPlay()');
    } else {
      await _script('window.niarimPause()');
    }
  }

  @override
  void didUpdateWidget(covariant WindowsYoutubePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.handle, widget.handle)) {
      oldWidget.handle?.unbind(_position);
      widget.handle?.bind(_position);
    }
    if (oldWidget.videoId != widget.videoId) {
      _endedReported = false;
      _lastState = -1;
      if (!isValidWindowsYoutubeVideoId(widget.videoId)) {
        if (!_failed) setState(() => _failed = true);
        return;
      }
      final autoplay = widget.playing && widget.active;
      unawaited(
        _script(windowsYoutubeLoadScript(widget.videoId, autoplay: autoplay)),
      );
      return;
    }
    if (oldWidget.playing != widget.playing ||
        oldWidget.active != widget.active) {
      unawaited(_applyPlayback());
    }
  }

  @override
  void dispose() {
    widget.handle?.unbind(_position);
    final messages = _messages;
    _messages = null;
    if (messages != null) unawaited(messages.cancel());
    final controller = _controller;
    _controller = null;
    if (controller != null && controller.value.isInitialized) {
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  /// 同梱したMicrosoft公式Evergreen Bootstrapper。ビルド時にexeの隣へ
  /// 配置される（windows/CMakeLists.txtのinstall）。
  File _bootstrapperFile() {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    return File(
      '$exeDir${Platform.pathSeparator}MicrosoftEdgeWebview2Setup.exe',
    );
  }

  /// ブートストラッパーを静かに実行してWebView2ランタイムを入れ、
  /// 入ったことを確認できたらアプリ再起動なしでそのまま再生を始める。
  Future<void> _installRuntime() async {
    if (_installingRuntime) return;
    setState(() {
      _installingRuntime = true;
      _runtimeInstallFailed = false;
    });
    var installed = false;
    try {
      // 実行の直前にもう一度署名を検証する（案内表示から実行までの
      // 間にファイルが差し替えられていても実行しない）。
      final bootstrapper = _bootstrapperFile();
      final signatureValid = await verifyWebView2BootstrapperSignature(
        bootstrapper.path,
      );
      if (!canRunWebView2Bootstrapper(
        bootstrapperExists: bootstrapper.existsSync(),
        signatureValid: signatureValid,
      )) {
        throw StateError('WebView2 bootstrapper signature not verified');
      }
      final result = await Process.run(bootstrapper.path, const [
        '/silent',
        '/install',
      ]).timeout(const Duration(minutes: 10));
      // 終了コードだけでは入ったと言い切れないため、実際に
      // ランタイムが見えるまで少し待って確かめる。
      if (result.exitCode == 0) {
        for (var attempt = 0; attempt < 30; attempt++) {
          if (await WebviewController.getWebViewVersion() != null) {
            installed = true;
            break;
          }
          await Future<void>.delayed(const Duration(seconds: 2));
        }
      }
    } catch (_) {
      installed = false;
    }
    if (!mounted) return;
    if (installed) {
      setState(() {
        _installingRuntime = false;
        _runtimeMissing = false;
      });
      // ランタイムが無い間に環境初期化を試みていた場合に備え、
      // 初期化済みフラグを戻してから再生初期化をやり直す。
      _environmentReady = false;
      await _init();
    } else {
      setState(() {
        _installingRuntime = false;
        _runtimeInstallFailed = true;
      });
    }
  }

  Future<void> _openOnYoutube() async {
    if (!isValidWindowsYoutubeVideoId(widget.videoId)) return;
    final url = Uri.https('www.youtube.com', '/watch', {'v': widget.videoId});
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      // 開けなければ何もしない（再生欄の表示はそのまま）。
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_runtimeMissing) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                _runtimeInstallFailed
                    ? l10n.communityPlayerRuntimeInstallFailed
                    : l10n.communityPlayerRuntimeMissing,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 12),
            if (_installingRuntime)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                  const SizedBox(width: 10),
                  Text(l10n.communityPlayerRuntimeInstalling),
                ],
              )
            else
              FilledButton(
                onPressed: () => unawaited(_installRuntime()),
                child: Text(l10n.communityPlayerRuntimeInstall),
              ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => unawaited(_openOnYoutube()),
              child: Text(l10n.communityWorkDetailViewOnYoutube),
            ),
          ],
        ),
      );
    }
    if (_failed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                l10n.communityPlayerPlaybackFailed,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => unawaited(_openOnYoutube()),
              child: Text(l10n.communityWorkDetailViewOnYoutube),
            ),
          ],
        ),
      );
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: SizedBox(
            width: 32,
            height: 32,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
        ),
      );
    }
    return ColoredBox(color: Colors.black, child: Webview(controller));
  }
}
