import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/tolerant_preferences.dart';

/// ホーム画面ウィジェットの種類。
enum HomeWidgetKind {
  /// 好きな作品の、選んだフレーム1枚を表示し、タップでNIARIMを開く。
  artwork,

  /// ワンタップで「作品をつくる」（新規プロジェクト）へ。
  create,

  /// ワンタップで「作品広場」へ。
  plaza,
}

/// ショートカットウィジェットの意匠を焼く縦横比。
///
/// ホーム画面のマス目は正方形とは限らず、ユーザーが横長にも縦長にも
/// リサイズできる。1枚の正方形画像を`fitCenter`で出すと、横長のマスでは
/// 左右に、縦長のマスでは上下に大きな余白ができてしまうため、
/// **3通りの縦横比であらかじめ焼いておき**、ネイティブ側が実際に置かれた
/// マスの縦横比に近いものを選ぶ（`NiarimWidgetProviders.kt`）。
///
/// [wide]だけはアイコンと文字を**横並び**にする（縦並びのまま横へ伸ばすと
/// 中央に細長い余白が空くだけになるため）。[tall]は[square]と同じ縦並びで、
/// 背景のタイルだけが縦に伸びる。
enum ShortcutWidgetShape {
  /// 正方形（2x2マス相当）。既定。
  square,

  /// 横長（4x2マス相当）。アイコンと文字を横並びにする。
  wide,

  /// 縦長（2x4マス相当）。
  tall,
}

/// [ShortcutWidgetShape.wide]へ切り替える縦横比の下限。
///
/// 正方形(1.0)と横長(2.0)の対数中点＝√2。同様に[kShortcutWidgetTallRatio]は
/// 正方形と縦長(0.5)の対数中点＝1/√2。
const double kShortcutWidgetWideRatio = 1.41;

/// [ShortcutWidgetShape.tall]へ切り替える縦横比の上限。
const double kShortcutWidgetTallRatio = 0.71;

/// 実際に置かれたマスの寸法（単位は問わない）から、使う意匠の縦横比を選ぶ。
///
/// **ネイティブ側（`NiarimWidgetProviders.kt`の`imageKeyFor`）と同じ判定に
/// してあること**。実機ではKotlin側の実装が使われ、こちらはテストと
/// 将来のiOS実装のために同じ規則をDartでも持っている
/// （一致は`test/home_widget_cell_size_test.dart`が
/// Kotlinのソースを読んで機械的に検証する）。
ShortcutWidgetShape shortcutWidgetShapeFor(double width, double height) {
  if (width <= 0 || height <= 0) return ShortcutWidgetShape.square;
  final ratio = width / height;
  if (ratio >= kShortcutWidgetWideRatio) return ShortcutWidgetShape.wide;
  if (ratio <= kShortcutWidgetTallRatio) return ShortcutWidgetShape.tall;
  return ShortcutWidgetShape.square;
}

/// ウィジェットのタップで開くアプリ内のルート。
///
/// ネイティブ側（AppWidgetProvider）はこの文字列をPendingIntentのextraへ
/// 載せてMainActivityを起動し、Flutter側がgo_routerのpushへ橋渡しする。
/// ネイティブとDartで文字列を二重管理すると片方の変更に気付けないため、
/// 生成もここへ集約する。
String homeWidgetRoute(HomeWidgetKind kind) => switch (kind) {
  // 作品ウィジェットは「作品を眺めるための飾り」で、タップは
  // 「NIARIMを開く」という意味にする。表示している作品の編集画面へ
  // いきなり飛ばさない（ホーム画面から不意に編集画面へ入るより、
  // 通常の起動と同じ入口に着地するほうが迷わないため）。
  HomeWidgetKind.artwork => '/',
  HomeWidgetKind.create => '/new-project',
  HomeWidgetKind.plaza => '/community',
};

/// ウィジェットに表示する作品のフレーム1枚。
@immutable
class HomeWidgetArtwork {
  final String projectId;

  /// 表示するシーンのID。nullはその作品の先頭シーン（種類ごとのフレーム
  /// 選択を導入する前の設定からの移行）。
  final String? sceneId;

  /// 表示するフレームのインデックス（0始まり）。nullは先頭フレーム。
  final int? frameIndex;

  const HomeWidgetArtwork({
    required this.projectId,
    this.sceneId,
    this.frameIndex,
  });

  Map<String, Object?> toJson() => {
    'projectId': projectId,
    'sceneId': sceneId,
    'frameIndex': frameIndex,
  };

  static HomeWidgetArtwork? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['projectId'];
    if (id is! String || id.isEmpty) return null;
    final scene = json['sceneId'];
    final frame = json['frameIndex'];
    return HomeWidgetArtwork(
      projectId: id,
      sceneId: scene is String ? scene : null,
      frameIndex: frame is int ? frame : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HomeWidgetArtwork &&
      other.projectId == projectId &&
      other.sceneId == sceneId &&
      other.frameIndex == frameIndex;

  @override
  int get hashCode => Object.hash(projectId, sceneId, frameIndex);
}

/// ホーム画面ウィジェットの見た目の選び方。3種類のウィジェットとも同じ
/// 3つから選ぶ。
enum HomeWidgetLook {
  /// アプリのテーマの色で、印（作品をつくる・作品広場はアイコン、起動画面は
  /// アプリアイコン）と名前を描く。
  theme,

  /// 選んだ背景色・文字色で、同じ印と名前を描く。
  custom,

  /// 選んだ作品のフレーム1枚を表示する。
  artwork,
}

/// ホーム画面ウィジェットの設定（種類ごとの見た目・色・表示する作品の
/// フレーム）を保持する。
///
/// ## なぜ動画ではなく静止画なのか
///
/// Androidのホーム画面ウィジェットは`RemoteViews`で描画され、使えるのは
/// ImageView/TextView等の限られた部品だけで、**動画再生もWebViewも一切
/// できない**。したがってYouTube動画をウィジェット内で再生することは
/// 規約以前に技術的に不可能で、ローカルの自作作品の**選んだフレーム1枚**を
/// 静止画として出す形にしている。
///
/// `RemoteViews`の自動更新間隔の下限は30分（`updatePeriodMillis`）なので、
/// パラパラ動かすこともしない。
///
/// ## 色について
///
/// 色は**ウィジェットの種類ごとに独立**して持つ（`Map<HomeWidgetKind,
/// int>`）。3種類を並べて置いたときに色を変えて見分けたい、という使い方が
/// できるようにするため。背景色（[backgroundColorOf]）に加えて、アイコンと
/// 文字の色（[foregroundColorOf]）も指定できる。背景だけ変えられると、
/// 濃い背景に濃い文字といった読めない組み合わせになりうるため。
/// 任意のARGBを保存でき、既定は「アプリのテーマカラーに追従」
/// （その種類の色がnullのときがその状態）。
///
/// ## 見た目の選び方
///
/// 3種類とも同じ3つ（[HomeWidgetLook]：テーマに合わせる・色を選ぶ・作品を
/// 選ぶ）から選ぶ（所有者の依頼、2026-12-02）。作品のフレームは種類ごとに
/// 別々に選べ、見た目を色へ戻しても選んだフレームと色は覚えておく。
class HomeWidgetService extends ChangeNotifier {
  static const _prefsKey = 'home_widget_config_v1';

  /// 種類ごとに選んだ作品のフレーム。見た目を色に戻しても覚えておき、
  /// 「作品を選ぶ」へ戻したときに選び直さずに済むようにする。
  final Map<HomeWidgetKind, HomeWidgetArtwork> _artworks = {};

  /// 作品のフレームを表示している種類。
  final Set<HomeWidgetKind> _showingArtwork = {};

  /// 種類ごとの背景色（ARGB）。値が無い種類は「テーマカラーに追従」。
  final Map<HomeWidgetKind, int> _backgroundColors = {};

  /// 種類ごとのアイコン・文字の色（ARGB）。値が無い種類はテーマ追従
  /// （＝テーマの「メニュー背景色」）。
  final Map<HomeWidgetKind, int> _foregroundColors = {};

  /// [kind]に選んだ作品のフレーム。選んでいなければnull。
  HomeWidgetArtwork? artworkOf(HomeWidgetKind kind) => _artworks[kind];

  /// [kind]が作品のフレームを表示しているか。
  bool showsArtwork(HomeWidgetKind kind) =>
      _showingArtwork.contains(kind) && _artworks.containsKey(kind);

  /// [kind]の見た目の選び方。
  HomeWidgetLook lookOf(HomeWidgetKind kind) => showsArtwork(kind)
      ? HomeWidgetLook.artwork
      : followsTheme(kind)
      ? HomeWidgetLook.theme
      : HomeWidgetLook.custom;

  /// 起動画面ウィジェットに選んだ作品のID。未選択ならnull。
  String? get projectId => _artworks[HomeWidgetKind.artwork]?.projectId;

  /// 起動画面ウィジェットに選んだシーンのID（nullは先頭シーン）。
  String? get sceneId => _artworks[HomeWidgetKind.artwork]?.sceneId;

  /// 起動画面ウィジェットに選んだフレーム（nullは先頭フレーム）。
  int? get frameIndex => _artworks[HomeWidgetKind.artwork]?.frameIndex;

  /// [kind]の背景色（ARGB）。nullなら「アプリのテーマカラーに追従」。
  int? backgroundColorOf(HomeWidgetKind kind) => _backgroundColors[kind];

  /// [kind]のアイコン・文字の色（ARGB）。nullなら「テーマに追従」。
  int? foregroundColorOf(HomeWidgetKind kind) => _foregroundColors[kind];

  /// [kind]がテーマ追従かどうか。背景色を指定した時点で「色を指定する」
  /// 状態とみなす（文字色は、その状態のときだけ追加で選べる）。
  bool followsTheme(HomeWidgetKind kind) =>
      !_backgroundColors.containsKey(kind);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.readString(_prefsKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final artworks = json['artworks'];
      if (artworks is Map) {
        for (final kind in HomeWidgetKind.values) {
          final artwork = HomeWidgetArtwork.fromJson(artworks[kind.name]);
          if (artwork != null) _artworks[kind] = artwork;
        }
      } else {
        // 作品を選べるのが起動画面ウィジェットだけだった頃の保存値。
        final artwork = HomeWidgetArtwork.fromJson(json);
        if (artwork != null) _artworks[HomeWidgetKind.artwork] = artwork;
      }
      final showing = json['showingArtwork'];
      if (showing is List) {
        for (final kind in HomeWidgetKind.values) {
          if (showing.contains(kind.name)) _showingArtwork.add(kind);
        }
      } else if (_artworks.containsKey(HomeWidgetKind.artwork)) {
        // 以前の起動画面ウィジェットは、作品を選んでいればいつもその
        // フレームを表示していた。
        _showingArtwork.add(HomeWidgetKind.artwork);
      }
      final foregrounds = json['foregroundColors'];
      if (foregrounds is Map) {
        for (final kind in HomeWidgetKind.values) {
          final value = foregrounds[kind.name];
          if (value is int) _foregroundColors[kind] = value;
        }
      }
      final colors = json['backgroundColors'];
      if (colors is Map) {
        for (final kind in HomeWidgetKind.values) {
          final value = colors[kind.name];
          if (value is int) _backgroundColors[kind] = value;
        }
      } else {
        // 種類ごとの色を持つ前は3種類で1つの色を共有していた。
        // 既に色を選んでいた人の設定が消えないよう、全種類へ引き継ぐ。
        final legacy = json['backgroundColor'];
        if (legacy is int) {
          for (final kind in HomeWidgetKind.values) {
            _backgroundColors[kind] = legacy;
          }
        }
      }
    } catch (_) {
      // 壊れた設定で起動できなくなるほうが害が大きいので、既定値へ倒す。
      _artworks.clear();
      _showingArtwork.clear();
      _backgroundColors.clear();
      _foregroundColors.clear();
    }
  }

  /// [kind]のウィジェットに表示するフレームを選び、見た目を「作品を選ぶ」に
  /// する。
  ///
  /// [projectId]がnull（または空文字）なら選んだ作品を外し、見た目を色の
  /// 意匠（テーマか選んだ色）へ戻す。
  Future<void> selectArtwork({
    HomeWidgetKind kind = HomeWidgetKind.artwork,
    String? projectId,
    String? sceneId,
    int? frameIndex,
  }) async {
    if (projectId == null || projectId.isEmpty) {
      _artworks.remove(kind);
      _showingArtwork.remove(kind);
    } else {
      _artworks[kind] = HomeWidgetArtwork(
        projectId: projectId,
        sceneId: sceneId,
        frameIndex: frameIndex,
      );
      _showingArtwork.add(kind);
    }
    notifyListeners();
    await _persist();
  }

  /// 前に選んだ作品のフレームを[kind]にもう一度表示する。選んだ作品が
  /// 無ければ何もせずfalseを返す（呼び出し側が作品を選ぶ画面を開く）。
  Future<bool> showArtwork(HomeWidgetKind kind) async {
    if (!_artworks.containsKey(kind)) return false;
    if (_showingArtwork.add(kind)) {
      notifyListeners();
      await _persist();
    }
    return true;
  }

  /// [kind]の見た目を、作品のフレームから色の意匠へ戻す。前に色を選んで
  /// いればその色、選んでいなければテーマの色になる。
  Future<void> showDesign(HomeWidgetKind kind) async {
    if (!_showingArtwork.remove(kind)) return;
    notifyListeners();
    await _persist();
  }

  /// [kind]の背景色を指定する。nullを渡すと「テーマカラーに追従」へ戻す
  /// （文字色の指定も一緒に解除する。背景がテーマ追従に戻ったのに文字色
  /// だけ残っていると、意図しない組み合わせになるため）。
  ///
  /// どちらも見た目を色の意匠にする（作品のフレームの表示をやめる）。
  Future<void> setBackgroundColor(HomeWidgetKind kind, int? argb) async {
    _showingArtwork.remove(kind);
    if (argb == null) {
      _backgroundColors.remove(kind);
      _foregroundColors.remove(kind);
    } else {
      _backgroundColors[kind] = argb;
    }
    notifyListeners();
    await _persist();
  }

  /// [kind]のアイコン・文字の色を指定する。nullでテーマ追従へ戻す。
  Future<void> setForegroundColor(HomeWidgetKind kind, int? argb) async {
    if (argb == null) {
      _foregroundColors.remove(kind);
    } else {
      _foregroundColors[kind] = argb;
    }
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode({
        'artworks': {
          for (final e in _artworks.entries) e.key.name: e.value.toJson(),
        },
        'showingArtwork': [
          for (final kind in HomeWidgetKind.values)
            if (_showingArtwork.contains(kind)) kind.name,
        ],
        // 以前の版へ戻したときにも起動画面ウィジェットの作品が残るように、
        // 以前と同じ場所にも書く。
        ...?_artworks[HomeWidgetKind.artwork]?.toJson(),
        'backgroundColors': {
          for (final e in _backgroundColors.entries) e.key.name: e.value,
        },
        'foregroundColors': {
          for (final e in _foregroundColors.entries) e.key.name: e.value,
        },
      }),
    );
  }

  /// ネイティブ側が読む設定値のキー（Kotlin側と一致させること）。
  static String backgroundColorKey(HomeWidgetKind kind) =>
      'backgroundColor_${kind.name}';

  /// ネイティブ側が読むアイコン・文字色のキー（Kotlin側と一致させること）。
  static String foregroundColorKey(HomeWidgetKind kind) =>
      'foregroundColor_${kind.name}';

  /// 意匠を焼いたPNGのパスを渡すキー（Kotlin側と一致させること）。
  ///
  /// 縦横比ごとに別のキーを使う。ネイティブ側は実際に置かれたマスの
  /// 縦横比から1つを選んで読む。
  static String shortcutImageKey(
    HomeWidgetKind kind, [
    ShortcutWidgetShape shape = ShortcutWidgetShape.square,
  ]) => switch (shape) {
    ShortcutWidgetShape.square => 'shortcutImage_${kind.name}',
    ShortcutWidgetShape.wide => 'shortcutImageWide_${kind.name}',
    ShortcutWidgetShape.tall => 'shortcutImageTall_${kind.name}',
  };

  /// [kind]が作品のフレームを表示するか（`artwork`）、意匠の画像を表示するか
  /// （`design`）を渡すキー（Kotlin側と一致させること）。
  static String lookKey(HomeWidgetKind kind) => 'look_${kind.name}';

  /// 作品のフレームのウィジェット（意匠と同じ角丸のタイルにフレームと文を
  /// 置いたもの）を焼いたPNGのパスを渡すキー（Kotlin側と一致させること）。
  /// 意匠と同じく縦横比ごとに別のキー。
  static String artworkImageKey(
    HomeWidgetKind kind, [
    ShortcutWidgetShape shape = ShortcutWidgetShape.square,
  ]) => switch (shape) {
    ShortcutWidgetShape.square => 'artworkImage_${kind.name}',
    ShortcutWidgetShape.wide => 'artworkImageWide_${kind.name}',
    ShortcutWidgetShape.tall => 'artworkImageTall_${kind.name}',
  };

  /// ネイティブ側へ渡す値をまとめる。
  ///
  /// [themeColor]はアプリの現在のテーマカラー。テーマ追従の種類と作品の
  /// フレームを表示している種類はこれを背景色に使う。[themeForegroundColor]は
  /// 同じくそのときのアイコン・文字色（テーマの「ボタン内の文字・アイコン色」）。
  ///
  /// [artworkImagePaths]は作品のフレームを表示している種類の、選んだ
  /// フレームを角丸のタイルに置いて焼いたPNGのパス（呼び出し側で
  /// `shortcut_widget_renderer.dart`を使って用意する。このサービス自体は
  /// Dartの`dart:ui`合成処理へ依存させたくないため関与しない）。
  /// 意匠と同じく[ShortcutWidgetShape]の3通り。
  ///
  /// [shortcutImagePaths]は意匠（起動画面のボタンと同じデザイン）を焼いた
  /// PNGのパス（`shortcut_widget_renderer.dart`が用意する）。種類ごとに
  /// [ShortcutWidgetShape]の3通りを渡し、ネイティブ側が実際のマスの
  /// 縦横比に近いものを選ぶ。1枚も無ければアイコン＋ラベルの簡易表示へ倒す。
  Map<String, Object?> widgetPayload({
    required int themeColor,
    required int themeForegroundColor,
    Map<HomeWidgetKind, Map<ShortcutWidgetShape, String>>? artworkImagePaths,
    Map<HomeWidgetKind, Map<ShortcutWidgetShape, String>>? shortcutImagePaths,
  }) {
    // フレームを焼けなかった種類（作品がゴミ箱にある等）は、選んだ作品を
    // 覚えたまま色の意匠で表示する。
    bool framed(HomeWidgetKind kind) =>
        showsArtwork(kind) &&
        (artworkImagePaths?[kind]?[ShortcutWidgetShape.square]?.isNotEmpty ??
            false);
    return {
      for (final kind in HomeWidgetKind.values)
        backgroundColorKey(kind): framed(kind)
            ? themeColor
            : _backgroundColors[kind] ?? themeColor,
      for (final kind in HomeWidgetKind.values)
        foregroundColorKey(kind): framed(kind)
            ? themeForegroundColor
            : _foregroundColors[kind] ?? themeForegroundColor,
      for (final kind in HomeWidgetKind.values)
        for (final shape in ShortcutWidgetShape.values)
          shortcutImageKey(kind, shape):
              shortcutImagePaths?[kind]?[shape] ?? '',
      for (final kind in HomeWidgetKind.values)
        lookKey(kind): framed(kind) ? 'artwork' : 'design',
      for (final kind in HomeWidgetKind.values)
        for (final shape in ShortcutWidgetShape.values)
          artworkImageKey(kind, shape): framed(kind)
              ? artworkImagePaths![kind]![shape] ?? ''
              : '',
      'routeArtwork': homeWidgetRoute(HomeWidgetKind.artwork),
      'routeCreate': homeWidgetRoute(HomeWidgetKind.create),
      'routePlaza': homeWidgetRoute(HomeWidgetKind.plaza),
    };
  }
}
