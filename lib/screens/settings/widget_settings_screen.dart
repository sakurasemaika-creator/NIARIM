import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../engine/corner_logo.dart';
import '../../l10n/app_localizations.dart';
import '../../services/home_widget_refresh.dart';
import '../../services/shortcut_widget_renderer.dart';
import '../../services/home_widget_service.dart';
import '../../services/project_service.dart';
import '../../services/theme_service.dart';
import '../../widgets/menu_surface.dart';
import '../../widgets/responsive.dart';
import '../canvas/widgets/color_picker_panel.dart';
import 'widget_artwork_picker_screen.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/typing_dialog_inset.dart';
import '../../widgets/grouped_sheet.dart';

/// ホーム画面ウィジェットの設定画面。
///
/// 置けるウィジェットは3種類（起動画面／作品をつくる／作品広場）で、
/// **ウィジェット1種類につき1つの欄**という構成にしてある。
///
/// 3種類とも見た目を同じ3つのラジオボタン（[HomeWidgetLook]）から選ぶ
/// （所有者の依頼、2026-12-02）。
/// - 「アプリのテーマに合わせる」：テーマの色で、印（起動画面はアプリ
///   アイコンとアプリ名、ほかはアイコンと名前）を描く。
/// - 「色を選ぶ」：**背景色と文字・アイコンの色の2つ**を個別に指定できる
///   行が出る（背景だけ変えられると、濃い背景に濃い文字といった読めない
///   組み合わせになりうるため）。
/// - 「作品を選ぶ」：選んだ作品のフレーム1枚を表示する。選ぶ行から
///   作品→フレームの選択（`WidgetArtworkPickerScreen`→
///   `WidgetArtworkFramePickerScreen`）へ進む。
///
/// 色と作品は種類ごとに独立して持つ。3種を並べて置いたとき見た目を
/// 変えて見分けたい、という使い方ができるようにするため。
///
/// ウィジェットの追加そのものはホーム画面の長押しから行う（アプリからは
/// 追加できない）ため、その旨を画面上に書いてある。
class WidgetSettingsScreen extends StatelessWidget {
  const WidgetSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final widgets = context.watch<HomeWidgetService>();

    return Scaffold(
      appBar: AppBar(title: FitOrHideTitle(l10n.widgetSettingsTitle)),
      body: desktopCentered(
        context,
        ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // 画面の説明は1つにする（動画を出せない旨は、起動画面ウィジェットの
            // 面の下の「フレーム1枚を表示します」と重なっていた）。
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _note(context, l10n.widgetSettingsDescription),
            ),
            const SizedBox(height: 24),

            // ウィジェット1種類につき1つの欄（題は欄の上の見出し、説明は
            // 欄の下）。3種類とも同じ選び方。
            _widgetCard(
              context,
              widgets,
              HomeWidgetKind.artwork,
              l10n.widgetSectionArtwork,
              l10n.widgetSectionArtworkDesc,
            ),
            const SizedBox(height: 24),

            _widgetCard(
              context,
              widgets,
              HomeWidgetKind.create,
              l10n.widgetSectionCreate,
              l10n.widgetSectionCreateDesc,
            ),
            const SizedBox(height: 24),

            _widgetCard(
              context,
              widgets,
              HomeWidgetKind.plaza,
              l10n.widgetSectionPlaza,
              l10n.widgetSectionPlazaDesc,
            ),
          ],
        ),
      ),
    );
  }

  /// [kind]に表示する作品の行（「作品を選ぶ」を選んでいるときだけ出す）。
  ///
  /// 選んだフレームの小さな絵・作品名・フレーム番号を出し、押すと
  /// 作品→フレームの選択へ進む。
  Widget _artworkRow(
    BuildContext context,
    HomeWidgetService widgets,
    HomeWidgetKind kind,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final selected = widgets.artworkOf(kind);
    final artwork = homeWidgetArtworkState(
      context.watch<ProjectService>(),
      selected?.projectId,
    );
    return ListTile(
      // 色見本の行と同じく、40pxの幅の真ん中に32pxの絵を置く（名前の
      // 書き始めを上の選択肢とそろえる）。
      leading: SizedBox(
        width: _leadingWidth,
        child: Center(
          child: SizedBox.square(
            dimension: 32,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: selected == null || artwork.name == null
                  ? Icon(
                      Icons.image_outlined,
                      color: menuSurfaceScheme(context).onSurfaceVariant,
                    )
                  : ArtworkFrameThumbnail(
                      projectId: selected.projectId,
                      sceneId: selected.sceneId,
                      frameIndex: selected.frameIndex,
                    ),
            ),
          ),
        ),
      ),
      title: Text(artwork.name ?? l10n.widgetArtworkPickButton),
      subtitle: artwork.inTrash
          ? Text(l10n.widgetArtworkInTrash)
          : artwork.name == null
          ? null
          : Text(
              l10n.widgetArtworkFrameNumberLabel(
                (selected?.frameIndex ?? 0) + 1,
              ),
            ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _openArtworkPicker(context, kind),
    );
  }

  static void _openArtworkPicker(BuildContext context, HomeWidgetKind kind) =>
      context.push('/settings/widget/artwork?kind=${kind.name}');

  /// 1種類ぶんの見た目の設定（テーマに合わせる／色を選ぶ／作品を選ぶの
  /// ラジオボタンと見本。「色を選ぶ」のときは背景色・文字色の2行、
  /// 「作品を選ぶ」のときは表示する作品の行を出す）。
  Widget _widgetCard(
    BuildContext context,
    HomeWidgetService widgets,
    HomeWidgetKind kind,
    String title,
    String description,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final look = widgets.lookOf(kind);

    Future<void> choose(HomeWidgetLook? value) async {
      switch (value) {
        case HomeWidgetLook.theme:
          await widgets.setBackgroundColor(kind, null);
          if (context.mounted) await _push(context);
        case HomeWidgetLook.custom:
          // 「色を選ぶ」は選ぶたび（既に選んでいる状態からの再タップも
          // 含め）背景色の選択ダイアログを開く。前に選んだ色があればその
          // 色ですぐ表示し、まだ指定していなければ現在のテーマカラーを
          // 初期値にする。ダイアログをそのまま閉じた場合は何も変更されず、
          // 選択は元のまま（＝ラジオも戻る）。
          if (!widgets.followsTheme(kind)) {
            await widgets.showDesign(kind);
            if (context.mounted) await _push(context);
          }
          if (context.mounted) {
            _pickColor(context, widgets, kind, foreground: false);
          }
        case HomeWidgetLook.artwork:
          // 前に選んだ作品があればすぐそのフレームを表示し、無ければ作品を
          // 選ぶ画面を開く（選ばずに戻ったら見た目は元のまま）。
          if (await widgets.showArtwork(kind)) {
            if (context.mounted) await _push(context);
          } else if (context.mounted) {
            _openArtworkPicker(context, kind);
          }
        case null:
          break;
      }
    }

    Widget option(HomeWidgetLook value, String label) =>
        RadioListTile<HomeWidgetLook>(value: value, title: Text(label));

    // 選択肢の間にも、ほかの設定の面と同じ線を名前の書き始めから引く
    // （見本を横に並べるときは見本の16px手前まで）。
    Widget radios({required double dividerEnd}) {
      final rule = Divider(
        height: 1,
        thickness: 1,
        indent: _tileTextStart,
        endIndent: dividerEnd,
      );
      return RadioGroup<HomeWidgetLook>(
        groupValue: look,
        onChanged: choose,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            option(HomeWidgetLook.theme, l10n.widgetColorFollowTheme),
            rule,
            option(HomeWidgetLook.custom, l10n.widgetColorCustom),
            rule,
            option(HomeWidgetLook.artwork, l10n.widgetArtworkPickButton),
          ],
        ),
      );
    }

    final preview = _WidgetPreview(kind: kind, widgets: widgets);
    return GroupedSheet(
      title: title,
      footer: description,
      dividerIndent: _tileTextStart,
      children: [
        // 選択肢の横に、ホーム画面に置いたときの見た目をその場で出す
        // （色を選んでも、ホーム画面へ戻るまで結果が分からなかった）。
        // 並べると選択肢の名前が狭くなる幅・文字の大きさでは見本を下へ。
        LayoutBuilder(
          builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
            if (box.maxWidth - _previewSize - 16 >= 200 * scale) {
              return Row(
                children: [
                  Expanded(child: radios(dividerEnd: 16)),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 16),
                    child: preview,
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                radios(dividerEnd: 0),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 12),
                  child: Center(child: preview),
                ),
              ],
            );
          },
        ),
        // 色を選んでいるときだけ、背景色と文字・アイコンの色を個別に
        // 出す。文字色まで選べないと、濃い背景に濃い文字といった読めない
        // 組み合わせになりうるため。
        if (look == HomeWidgetLook.custom) ...[
          _swatchTile(
            context,
            label: l10n.widgetColorBase,
            color: Color(
              widgets.backgroundColorOf(kind) ?? _themeColor(context),
            ),
            onTap: () => _pickColor(context, widgets, kind, foreground: false),
          ),
          _swatchTile(
            context,
            label: l10n.widgetColorForeground,
            color: Color(
              widgets.foregroundColorOf(kind) ?? _themeForegroundColor(context),
            ),
            onTap: () => _pickColor(context, widgets, kind, foreground: true),
          ),
        ],
        if (look == HomeWidgetLook.artwork) _artworkRow(context, widgets, kind),
      ],
    );
  }

  /// 色見本つきの1行（タップで色選択ダイアログを開く）。
  Widget _swatchTile(
    BuildContext context, {
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      // 見本はラジオの丸と同じ40pxの幅の真ん中に置き、名前の書き始めを
      // 上の選択肢の名前とそろえる。
      leading: SizedBox(
        width: _leadingWidth,
        child: Center(
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: scheme.outlineVariant),
            ),
          ),
        ),
      ),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }

  /// 画面の説明（欄の外、13px・薄い文字色）。
  Widget _note(BuildContext context, String text) => messageText(
    text,
    style: TextStyle(
      fontSize: 13,
      height: 1.45,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );

  /// 面の中の行（ラジオ・色見本）の先頭の部品の幅。
  static const double _leadingWidth = 40;

  /// 面の中の行の名前の書き始め（行の余白16px＋先頭の部品40px＋間16px）。
  /// 区切りの線はここから引く。
  static const double _tileTextStart =
      GroupedSheet.rowInset + _leadingWidth + 16;

  static int _themeColor(BuildContext context) =>
      Theme.of(context).colorScheme.primary.toARGB32();

  /// テーマ追従時のアイコン・文字色。起動画面の導線ボタンと
  /// 同じ「ボタン内の文字・アイコン色」を使用する。
  static int _themeForegroundColor(BuildContext context) =>
      context.read<ThemeService>().current.buttonTextColor.toARGB32();

  /// 設定変更のたびにウィジェットへ反映する。
  static Future<void> _push(BuildContext context) async {
    await refreshHomeWidgets(
      widgets: context.read<HomeWidgetService>(),
      projects: context.read<ProjectService>(),
      theme: context.read<ThemeService>(),
      l10n: AppLocalizations.of(context)!,
    );
  }

  /// 色選択ダイアログ。[foreground]がtrueなら文字・アイコンの色、
  /// falseなら背景色を選ぶ。
  void _pickColor(
    BuildContext context,
    HomeWidgetService widgets,
    HomeWidgetKind kind, {
    required bool foreground,
  }) {
    final current = foreground
        ? (widgets.foregroundColorOf(kind) ?? _themeForegroundColor(context))
        : (widgets.backgroundColorOf(kind) ?? _themeColor(context));
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: typingDialogInsetPadding(
          ctx,
          usual: const EdgeInsets.all(16),
        ),
        child: ColorPickerPanel(
          currentColor: Color(current),
          onColorChanged: (c) => foreground
              ? widgets.setForegroundColor(kind, c.toARGB32())
              : widgets.setBackgroundColor(kind, c.toARGB32()),
          onClose: () async {
            Navigator.pop(ctx);
            if (context.mounted) await _push(context);
          },
        ),
      ),
    );
  }
}

/// 見本の大きさ（ホーム画面のウィジェットを縮めて出す）。
const double _previewSize = 96;

/// ウィジェットの見本。ホーム画面へ焼く画像（`renderShortcutWidgetImage`・
/// `renderArtworkWidgetImage`の正方形）と同じ寸法・色・文言で組み、
/// [_previewSize]へ縮めて出す。
class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview({required this.kind, required this.widgets});

  final HomeWidgetKind kind;
  final HomeWidgetService widgets;

  @override
  Widget build(BuildContext context) {
    final selected = widgets.artworkOf(kind);
    final framed =
        widgets.showsArtwork(kind) &&
        selected != null &&
        homeWidgetArtworkState(
              context.watch<ProjectService>(),
              selected.projectId,
            ).name !=
            null;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: _previewSize,
        child: FittedBox(
          child: SizedBox.square(
            dimension: ShortcutWidgetDesign.tileSize,
            child: MediaQuery.withNoTextScaling(
              child: framed
                  ? _ArtworkLook(
                      kind: kind,
                      widgets: widgets,
                      artwork: selected,
                    )
                  : _DesignLook(kind: kind, widgets: widgets),
            ),
          ),
        ),
      ),
    );
  }
}

/// 作品のフレームを表示するときの見本（`renderArtworkWidgetImage`と同じ
/// 並び：意匠と同じ角丸のタイルいっぱいにフレーム、下の左右の真ん中に縁取りした
/// 文〔起動画面はアプリ名の書き文字、ほかはタップで開くものの印と名前〕）。
class _ArtworkLook extends StatelessWidget {
  const _ArtworkLook({
    required this.kind,
    required this.widgets,
    required this.artwork,
  });

  final HomeWidgetKind kind;
  final HomeWidgetService widgets;
  final HomeWidgetArtwork artwork;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = context.watch<ThemeService>();
    final foreground = theme.current.buttonTextColor;
    final outline = ArtworkWidgetDesign.outlineFor(foreground);
    final colors = shortcutWidgetColors(widgets, kind, themeOnly: true);
    final locale = Localizations.localeOf(context);

    // 1色の絵（印・書き文字）の縁取り：周りの8方向に縁の色で描いてから本体。
    Widget outlined(Widget Function(Color color) draw) {
      const d = ArtworkWidgetDesign.outline;
      const k = d * 0.7071;
      return Stack(
        children: [
          for (final offset in const [
            Offset(d, 0),
            Offset(-d, 0),
            Offset(0, d),
            Offset(0, -d),
            Offset(k, k),
            Offset(-k, k),
            Offset(k, -k),
            Offset(-k, -k),
          ])
            Transform.translate(offset: offset, child: draw(outline)),
          draw(foreground),
        ],
      );
    }

    final Widget label;
    if (kind == HomeWidgetKind.artwork) {
      const width = ArtworkWidgetDesign.wordmarkWidth;
      label = outlined(
        (color) => SvgPicture.asset(
          'assets/logo/title_logo.svg',
          width: width,
          height: width / niarimWordmarkAspect,
          colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        ),
      );
    } else {
      final text = shortcutWidgetLabel(l10n, kind);
      final style = shortcutWidgetTextStyle(
        locale: locale,
        color: foreground,
        size: ArtworkWidgetDesign.captionSize,
        bold: true,
      );
      label = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          outlined(
            (color) => Icon(
              shortcutWidgetIcon(kind),
              size: ArtworkWidgetDesign.iconSize,
              color: color,
            ),
          ),
          const SizedBox(width: ArtworkWidgetDesign.iconGap),
          Flexible(
            child: Stack(
              children: [
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: style.fontSize,
                    fontWeight: style.fontWeight,
                    fontFamily: style.fontFamily,
                    fontFamilyFallback: style.fontFamilyFallback,
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = ArtworkWidgetDesign.outline * 2
                      ..strokeJoin = StrokeJoin.round
                      ..color = outline,
                  ),
                ),
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
              ],
            ),
          ),
        ],
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(ShortcutWidgetDesign.cornerRadius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.first, colors.last],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ArtworkFrameThumbnail(
              projectId: artwork.projectId,
              sceneId: artwork.sceneId,
              frameIndex: artwork.frameIndex,
            ),
            Padding(
              padding: const EdgeInsets.all(ArtworkWidgetDesign.padding),
              child: Align(alignment: Alignment.bottomCenter, child: label),
            ),
          ],
        ),
      ),
    );
  }
}

/// 色の意匠の見本（起動画面のボタンと同じデザイン。起動画面ウィジェットは
/// アプリアイコンのモノグラムとアプリ名）。
class _DesignLook extends StatelessWidget {
  const _DesignLook({required this.kind, required this.widgets});

  final HomeWidgetKind kind;
  final HomeWidgetService widgets;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = context.watch<ThemeService>();
    final colors = shortcutWidgetColors(widgets, kind);
    final foreground = shortcutWidgetForeground(widgets, theme, kind);
    final locale = Localizations.localeOf(context);
    final Widget content;
    if (kind == HomeWidgetKind.artwork) {
      const box = ShortcutWidgetDesign.iconSize;
      const nameWidth = box * ShortcutWidgetLogo.wordmarkWidthRatio;
      final tint = ColorFilter.mode(foreground, BlendMode.srcIn);
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox.square(
            dimension: box,
            child: Center(
              child: SvgPicture.asset(
                'assets/logo/app_logo.svg',
                width: box * ShortcutWidgetLogo.monogramInset,
                height: box * ShortcutWidgetLogo.monogramInset,
                colorFilter: tint,
              ),
            ),
          ),
          const SizedBox(height: ShortcutWidgetDesign.gapAfterIcon),
          SvgPicture.asset(
            'assets/logo/title_logo.svg',
            width: nameWidth,
            height: nameWidth / niarimWordmarkAspect,
            colorFilter: tint,
          ),
        ],
      );
    } else {
      // ホーム画面へ焼く画像と同じく、入らない文言はアイコン・文字を
      // 小さくして収める（省略記号で切らない・語の途中で折らない）。
      final fit = ShortcutWidgetFit.of(
        label: shortcutWidgetLabel(l10n, kind),
        subLabel: shortcutWidgetSubLabel(l10n, kind),
        locale: locale,
      );
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(shortcutWidgetIcon(kind), size: fit.iconSize, color: foreground),
          const SizedBox(height: ShortcutWidgetDesign.gapAfterIcon),
          Text(
            fit.label,
            textAlign: TextAlign.center,
            style: shortcutWidgetTextStyle(
              locale: locale,
              color: foreground,
              size: fit.labelSize,
              bold: true,
            ),
          ),
          if (fit.subLabel != null)
            Text(
              fit.subLabel!,
              textAlign: TextAlign.center,
              style: shortcutWidgetTextStyle(
                locale: locale,
                color: foreground,
                size: fit.subLabelSize,
                bold: false,
              ),
            ),
        ],
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ShortcutWidgetDesign.cornerRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.first, colors.last],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ShortcutWidgetDesign.horizontalPadding,
        ),
        child: content,
      ),
    );
  }
}
