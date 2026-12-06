import 'dart:io';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'frame_thumbnail_renderer.dart';
import 'home_widget_bridge.dart';
import 'home_widget_service.dart';
import 'project_service.dart';
import 'shortcut_widget_renderer.dart';
import 'theme_service.dart';
import '../utils/splash_gradient.dart';

({String? name, bool inTrash, bool removed}) homeWidgetArtworkState(
  ProjectService projects,
  String? id,
) {
  if (id == null) return (name: null, inTrash: false, removed: false);
  final project = projects.projects.where((p) => p.id == id).firstOrNull;
  if (project != null) {
    return (name: project.name, inTrash: false, removed: false);
  }
  final inTrash = projects.trash.any((p) => p.id == id);
  return (
    name: null,
    inTrash: inTrash,
    removed: !inTrash && !projects.projectsLoadFailed,
  );
}

final _widgetUpdates = Expando<Future<void>>();

/// テーマ変更・作品選択変更・フレーム選択変更のいずれでも、ホーム画面
/// ウィジェットの表示内容を実際に書き出し直すための共通処理。
///
/// `ThemeService`が変わったタイミングでも呼ぶ想定（テーマ追従設定の種類
/// だけ色が変わるが、追従していない種類でも作品名・サムネイルの更新は
/// 要るので常に書き出す）。起動画面ウィジェットの
/// 作品のフレームを表示している種類は、選んだフレームを実際に合成し、
/// 意匠と同じ角丸のタイルに置いたPNGを都度焼き直して渡す
/// （`saveArtworkWidgetImage`。プロジェクトの既定サムネイルではなく、
/// ユーザーが選んだそのフレームを出すため）。
///
/// あわせて「作品をつくる」「作品広場」ウィジェットの意匠も、起動画面の
/// 2つの導線ボタンと同じデザインでPNGへ焼き直す
/// （`shortcut_widget_renderer.dart`。正方形・横長・縦長の3通り）。文言・アイコン・配色は
/// `splash_screen.dart`の`_SplashActionButton`の呼び出し側と1対1で
/// 対応させてあるので、片方を変えたらもう片方も変えること。
///
/// UI層（`widget_settings_screen.dart`・`widget_artwork_picker_screen.dart`）
/// の両方から呼ばれるため、それらのどちらにも依存しない独立ファイルに
/// してある（UI側どうしを互いにimportし合う循環を避けるため）。
Future<void> refreshHomeWidgets({
  required HomeWidgetService widgets,
  required ProjectService projects,
  required ThemeService theme,
  required AppLocalizations l10n,
}) {
  // Refreshes share the same output files and native preference keys.
  Future<void> update() => _writeWidgetContent(widgets, projects, theme, l10n);
  final previous = _widgetUpdates[widgets];
  final current = previous == null
      ? update()
      : previous.then<void>((_) => update(), onError: (Object _) => update());
  _widgetUpdates[widgets] = current;
  return current;
}

Future<void> _writeWidgetContent(
  HomeWidgetService widgets,
  ProjectService projects,
  ThemeService theme,
  AppLocalizations l10n,
) async {
  final artworkImagePaths =
      <HomeWidgetKind, Map<ShortcutWidgetShape, String>>{};
  final shortcutImagePaths =
      <HomeWidgetKind, Map<ShortcutWidgetShape, String>>{};
  final locale = Locale(l10n.localeName.split('_').first);
  // アプリのロゴ（起動画面ウィジェットの意匠と、作品のフレームの上の
  // アプリ名）は、要るときに1回だけ読む。
  ShortcutWidgetLogo? logo;
  Future<ShortcutWidgetLogo> loadLogo() async =>
      logo ??= await ShortcutWidgetLogo.load();
  try {
    for (final kind in HomeWidgetKind.values) {
      final selected = widgets.artworkOf(kind);
      final artwork = homeWidgetArtworkState(projects, selected?.projectId);
      // 消した作品は選び直してもらう（見た目は色の意匠へ戻る）。ゴミ箱の
      // 作品は選んだまま残し、戻したらまた表示する。
      if (artwork.removed) await widgets.selectArtwork(kind: kind);
      if (!widgets.showsArtwork(kind) || artwork.name == null) continue;
      final frame = await compositeFrameThumbnail(
        projects,
        projectId: selected!.projectId,
        sceneId: selected.sceneId,
        frameIndex: selected.frameIndex,
        // 横長・縦長のタイル（論理300px）を3倍で焼くので、引き伸ばさずに
        // 済む大きさで合成する。
        maxSize: 900,
        // The widget shows this picture by itself: without the background
        // the work's paper was transparent.
        bakeBackground: true,
        // The widget shows the work as exported (the owner's choice for the
        // widget: the tile is filled with it).
        wholeCanvas: false,
      );
      if (frame == null) continue;
      try {
        // 意匠と同じ角丸のタイルいっぱいにフレームを敷き、下に影を付けた
        // 文を置く。起動画面はアプリ名の書き文字、ほかはタップで開くものの
        // 印と名前。
        final name = kind == HomeWidgetKind.artwork ? await loadLogo() : null;
        for (final shape in ShortcutWidgetShape.values) {
          final path = await saveArtworkWidgetImage(
            kind: kind,
            frame: frame,
            caption: shortcutWidgetLabel(l10n, kind),
            icon: kind == HomeWidgetKind.artwork
                ? null
                : shortcutWidgetIcon(kind),
            logo: name,
            locale: locale,
            colors: shortcutWidgetColors(widgets, kind, themeOnly: true),
            foreground: theme.current.buttonTextColor,
            shadow: ArtworkWidgetDesign.shadowColorFor(
              theme.current.buttonTextColor,
              theme.themeData.colorScheme,
            ),
            shape: shape,
          );
          if (path != null) (artworkImagePaths[kind] ??= {})[shape] = path;
        }
      } on FileSystemException {
        // この種類の画像を書けなかった（一時ディレクトリが消えた等）。
        // 残りの種類は続ける。
      } finally {
        frame.dispose();
      }
    }

    // 置かれたマスの縦横比はユーザーが自由に変えられるので、3通りを焼いて
    // 渡し、ネイティブ側に選ばせる（`NiarimWidgetProviders.kt`）。作品の
    // フレームを表示する種類の意匠は焼かない（書き出し直すたびに画像を
    // 作る数を減らす。フレームを読めなかった種類は意匠で表示するので焼く）。
    for (final kind in HomeWidgetKind.values) {
      if (artworkImagePaths.containsKey(kind)) continue;
      try {
        for (final shape in ShortcutWidgetShape.values) {
          final path = await saveShortcutWidgetImage(
            kind: kind,
            icon: shortcutWidgetIcon(kind),
            logo: kind == HomeWidgetKind.artwork ? await loadLogo() : null,
            label: shortcutWidgetLabel(l10n, kind),
            subLabel: shortcutWidgetSubLabel(l10n, kind),
            locale: locale,
            colors: shortcutWidgetColors(widgets, kind),
            foreground: shortcutWidgetForeground(widgets, theme, kind),
            shape: shape,
          );
          if (path != null) (shortcutImagePaths[kind] ??= {})[shape] = path;
        }
      } on FileSystemException {
        // この種類の画像を書けなかった（一時ディレクトリが消えた等）。
        // 残りの種類は続ける。
      }
    }
  } finally {
    logo?.dispose();
  }

  await HomeWidgetBridge().update(
    widgets,
    themeColor: theme.current.accentColor.toARGB32(),
    themeForegroundColor: theme.current.buttonTextColor.toARGB32(),
    artworkImagePaths: artworkImagePaths,
    shortcutImagePaths: shortcutImagePaths,
  );
}

/// ショートカットウィジェットのアイコン（起動画面のボタンと同じもの）。
IconData shortcutWidgetIcon(HomeWidgetKind kind) => switch (kind) {
  HomeWidgetKind.create => Icons.brush_outlined,
  HomeWidgetKind.plaza => Icons.movie_filter_outlined,
  HomeWidgetKind.artwork => Icons.image_outlined,
};

/// ショートカットウィジェットの1行目（起動画面のボタンと同じ文言）。
/// 起動画面ウィジェットはこの文の代わりにアプリ名のロゴを描くので、
/// この文は読み上げの名前にだけ使う。
String shortcutWidgetLabel(AppLocalizations l10n, HomeWidgetKind kind) =>
    switch (kind) {
      HomeWidgetKind.create => l10n.splashCreateButton,
      HomeWidgetKind.plaza => l10n.splashCommunityButtonTitle,
      HomeWidgetKind.artwork => 'NIARIM',
    };

/// ショートカットウィジェットの2行目。起動画面と同じく、作品広場だけが
/// 2行構成（「作品広場」＋「投稿作品をみる」）になる。
String? shortcutWidgetSubLabel(AppLocalizations l10n, HomeWidgetKind kind) =>
    kind == HomeWidgetKind.plaza ? l10n.splashCommunityButtonSubtitle : null;

/// ショートカットウィジェットのグラデーション2色。
///
/// 「テーマに合わせる」ときは起動画面のボタンとまったく同じ組み合わせ
/// （作品をつくる・起動画面＝primary→primaryContainer〔起動画面のアプリ
/// アイコンの下地と同じ差し色〕、作品広場＝secondary→secondaryContainer）。ユーザーが色を指定しているときは、その色を起点に
/// 白へ寄せた色を終点にして、同じグラデーションの見え方を保つ。
///
/// [themeOnly]は選んだ色を見ずにテーマの組み合わせを返す（作品のフレームを
/// 表示するウィジェットのタイル）。
List<Color> shortcutWidgetColors(
  HomeWidgetService widgets,
  HomeWidgetKind kind, {
  bool themeOnly = false,
}) {
  final custom = themeOnly ? null : widgets.backgroundColorOf(kind);
  if (custom != null) {
    final base = Color(custom);
    return [base, Color.lerp(base, Colors.white, 0.35)!];
  }
  final scheme = ThemeService.activeColorScheme;
  return kind == HomeWidgetKind.plaza
      ? splashGradientColors(
          scheme.secondary,
          scheme.secondaryContainer,
          scheme.onPrimary,
        )
      : splashGradientColors(
          scheme.primary,
          scheme.primaryContainer,
          scheme.onPrimary,
        );
}

/// ショートカットウィジェットのアイコン・文字の色。
///
/// 既定はテーマの「メニュー背景色」（起動画面の導線ボタンと同じ）。
/// 背景色を自分で選んだ種類では、文字色も個別に指定できる
/// （濃い背景に濃い文字、という読めない組み合わせを避けるため）。
Color shortcutWidgetForeground(
  HomeWidgetService widgets,
  ThemeService theme,
  HomeWidgetKind kind,
) {
  final custom = widgets.foregroundColorOf(kind);
  return custom != null ? Color(custom) : theme.current.buttonTextColor;
}
