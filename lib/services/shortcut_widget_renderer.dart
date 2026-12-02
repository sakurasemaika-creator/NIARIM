import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:path_provider/path_provider.dart';

import '../config/font_fallback.dart';
import '../engine/corner_logo.dart';
import '../utils/line_break.dart';
import '../widgets/action_beside_or_below.dart';
import 'home_widget_service.dart';

/// 「作品をつくる」「作品広場」のショートカットウィジェットの見た目を、
/// 起動画面（`splash_screen.dart`の`_SplashActionButton`）の2つの大きな
/// 導線ボタンと**同じデザイン**でPNGへ焼くレンダラー。
///
/// ## なぜネイティブのレイアウトではなく画像なのか
///
/// ホーム画面ウィジェットは`RemoteViews`で描画され、使えるのは
/// ImageView/TextView等の限られた部品だけで、
/// - 任意の2色グラデーション背景
/// - 角丸＋影
/// - アプリ同梱フォント（見出し用のKuramubon）
/// - Materialアイコンのグリフ
/// のいずれも指定できない（`GradientDrawable`はリソースとして静的に
/// 用意した色しか使えず、`setTypeface`はassetのフォントを受け付けない）。
/// 起動画面のボタンと**同じ**デザインにするには、アプリ側で1枚の画像として
/// 描いて渡すのが唯一の方法になる。ネイティブ側は受け取った画像を
/// `fitCenter`で表示するだけにしてある。
///
/// 画像が無い場合（アプリを一度も起動せずにウィジェットを置いた等）は、
/// ネイティブ側がアイコン＋ラベルの簡易表示へフォールバックする。
///
/// ## 起動画面と揃えている値
///
/// `_SplashActionButton`の実装と1対1で対応する。片方を変えたらもう片方も
/// 変えること。
/// - タイル幅150・最低高さ150、角丸24、内側余白 横14／縦16
/// - 背景はcolors[0]→colors[1]の左上→右下グラデーション
/// - 影はelevation 4相当（影色はcolors[0]の50%）
/// - アイコン60px、ラベル18px太字、サブラベル12px（どちらもKuramubon）。
///   文言が入らない言語では[ShortcutWidgetFit]がアイコン・文字を小さくする
///
/// ## 縦横比
///
/// ホーム画面のマス目は正方形とは限らないため、[ShortcutWidgetShape]の
/// 3通り（正方形・横長・縦長）を焼いておき、ネイティブ側が実際のマスに
/// 近いものを選ぶ。横長だけはアイコンと文字を横並びにする。
class ShortcutWidgetDesign {
  /// 起動画面のボタンと同じ論理サイズ（正方形のときの一辺）。
  static const double tileSize = 150;
  static const double cornerRadius = 24;
  static const double horizontalPadding = 14;
  static const double iconSize = 60;
  static const double labelSize = 18;
  static const double subLabelSize = 12;
  static const double gapAfterIcon = 12;

  /// 横長・縦長のときの長辺（短辺は[tileSize]のまま）。
  static const double longSide = 300;

  /// 影がにじむぶんの余白（この幅だけ画像の外周を空ける）。
  static const double shadowMargin = 10;

  const ShortcutWidgetDesign._();

  /// 上下の内側余白（起動画面のボタンの`_padding`の縦）。
  static const double verticalPadding = 16;

  /// 文言が入らないときに、アイコンをここまで小さくしてよい。
  static const double minIconSize = 40;

  /// アイコンを小さくしても入らないときに、文字をここまで小さくしてよい
  /// （元の大きさに対する割合）。
  static const double minTextScale = 0.6;

  /// [shape]のタイルの論理サイズ。
  static Size tileSizeOf(ShortcutWidgetShape shape) => switch (shape) {
    ShortcutWidgetShape.square => const Size(tileSize, tileSize),
    ShortcutWidgetShape.wide => const Size(longSide, tileSize),
    ShortcutWidgetShape.tall => const Size(tileSize, longSide),
  };
}

/// ショートカットウィジェットの文言の書式（見出しの書体、[size]の大きさ）。
TextStyle shortcutWidgetTextStyle({
  required Locale? locale,
  required Color color,
  required double size,
  required bool bold,
}) => TextStyle(
  color: color,
  fontSize: size,
  fontWeight: bold ? FontWeight.bold : FontWeight.normal,
  fontFamily: headingFontFamilyFor(locale),
  fontFamilyFallback: headingFontFallbackFor(locale),
);

/// ショートカットウィジェットの1枚に、アイコン・文言をどの大きさで並べるか。
///
/// ウィジェットの画像は大きさが決まっていて（ランチャーがマスの大きさを
/// 決める）、起動画面のボタンのように縦に伸ばせない。文言は省略記号で
/// 切らず、語の途中でも折らない（「Plaza de O…」「Browse posted …」、
/// 韓国語の「만들｜기」になっていた）。入らないときは、まずアイコンを
/// [ShortcutWidgetDesign.minIconSize]まで小さくし、それでも入らなければ
/// 文字を[ShortcutWidgetDesign.minTextScale]まで小さくする。
class ShortcutWidgetFit {
  /// 描く文言（韓国語は語の中を語結合子でつないだもの）。
  final String label;
  final String? subLabel;
  final double iconSize;
  final double labelSize;
  final double subLabelSize;

  const ShortcutWidgetFit._({
    required this.label,
    required this.subLabel,
    required this.iconSize,
    required this.labelSize,
    required this.subLabelSize,
  });

  /// アイコンの右に文言を置く形か（横長）。
  static bool sideBySide(ShortcutWidgetShape shape) =>
      shape == ShortcutWidgetShape.wide;

  /// アイコンが[iconSize]のとき、文言に使える幅。
  static double textWidthFor(ShortcutWidgetShape shape, double iconSize) {
    final size = ShortcutWidgetDesign.tileSizeOf(shape);
    final inner = size.width - ShortcutWidgetDesign.horizontalPadding * 2;
    return sideBySide(shape)
        ? inner - iconSize - ShortcutWidgetDesign.gapAfterIcon
        : inner;
  }

  factory ShortcutWidgetFit.of({
    required String label,
    String? subLabel,
    Locale? locale,
    ShortcutWidgetShape shape = ShortcutWidgetShape.square,
  }) {
    final korean = locale?.languageCode == 'ko';
    final shownLabel = korean ? keepKoreanWordsTogether(label) : label;
    final shownSub = subLabel == null || !korean
        ? subLabel
        : keepKoreanWordsTogether(subLabel);
    final size = ShortcutWidgetDesign.tileSizeOf(shape);
    final height = size.height - ShortcutWidgetDesign.verticalPadding * 2;

    // 文言の高さ。語がその幅に入らないときはnull。
    double? textHeight(String text, double fontSize, bool bold, double width) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: shortcutWidgetTextStyle(
            locale: locale,
            color: const Color(0xFF000000),
            size: fontSize,
            bold: bold,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: width);
      final widest = widestUnbreakableWidth(
        painter,
        reported: painter.minIntrinsicWidth,
      );
      painter.layout(maxWidth: width);
      final result = widest <= width + 0.01 ? painter.height : null;
      painter.dispose();
      return result;
    }

    bool fits(double icon, double scale) {
      final width = textWidthFor(shape, icon);
      final labelHeight = textHeight(
        shownLabel,
        ShortcutWidgetDesign.labelSize * scale,
        true,
        width,
      );
      if (labelHeight == null) return false;
      var text = labelHeight;
      if (shownSub != null) {
        final subHeight = textHeight(
          shownSub,
          ShortcutWidgetDesign.subLabelSize * scale,
          false,
          width,
        );
        if (subHeight == null) return false;
        text += subHeight;
      }
      final needed = sideBySide(shape)
          ? math.max(icon, text)
          : icon + ShortcutWidgetDesign.gapAfterIcon + text;
      return needed <= height + 0.01;
    }

    ShortcutWidgetFit result(double icon, double scale) => ShortcutWidgetFit._(
      label: shownLabel,
      subLabel: shownSub,
      iconSize: icon,
      labelSize: ShortcutWidgetDesign.labelSize * scale,
      subLabelSize: ShortcutWidgetDesign.subLabelSize * scale,
    );

    const icons = [
      ShortcutWidgetDesign.iconSize,
      52.0,
      46.0,
      ShortcutWidgetDesign.minIconSize,
    ];
    for (final icon in icons) {
      if (fits(icon, 1)) return result(icon, 1);
    }
    for (
      var scale = 0.95;
      scale > ShortcutWidgetDesign.minTextScale - 0.001;
      scale -= 0.05
    ) {
      if (fits(ShortcutWidgetDesign.minIconSize, scale)) {
        return result(ShortcutWidgetDesign.minIconSize, scale);
      }
    }
    return result(
      ShortcutWidgetDesign.minIconSize,
      ShortcutWidgetDesign.minTextScale,
    );
  }
}

/// 起動画面ウィジェットの意匠に描くアプリのロゴ（アプリアイコンの
/// モノグラムとアプリ名の書き文字。起動画面のロゴと同じ絵）。
///
/// 作品をつくる・作品広場のアイコンと文言の代わりに、同じ大きさ・同じ
/// 文字色で描く（所有者の指定、2026-12-02「起動画面の色指定のみの時の
/// 絵柄はアプリアイコンと同じでOK」）。
class ShortcutWidgetLogo {
  final PictureInfo monogram;
  final PictureInfo wordmark;

  const ShortcutWidgetLogo._(this.monogram, this.wordmark);

  static Future<ShortcutWidgetLogo> load() async => ShortcutWidgetLogo._(
    await loadNiarimMonogram(),
    await loadNiarimWordmark(),
  );

  /// アプリ名の書き文字の幅（モノグラムの幅に対する割合）。起動画面の
  /// ロゴ（モノグラム0.6・アプリ名0.9）と同じ釣り合い。
  static const double wordmarkWidthRatio = 1.5;

  /// モノグラムを描く大きさ（アイコンの枠に対する割合）。Materialの
  /// アイコンの字形が枠の内側に余白を持つのに合わせる。
  static const double monogramInset = 0.84;

  void dispose() {
    monogram.picture.dispose();
    wordmark.picture.dispose();
  }
}

/// 1色の[picture]を[rect]へ[color]で描く（モノグラム・アプリ名のロゴ）。
void _paintTinted(Canvas canvas, Rect rect, PictureInfo picture, Color color) {
  canvas.save();
  canvas.saveLayer(
    rect,
    Paint()..colorFilter = ColorFilter.mode(color, BlendMode.srcIn),
  );
  canvas.translate(rect.left, rect.top);
  final scale = rect.width / picture.size.width;
  canvas.scale(scale, scale);
  canvas.drawPicture(picture.picture);
  canvas.restore();
  canvas.restore();
}

/// [kind]のショートカットウィジェット画像を描いてPNGのパスを返す。
///
/// [colors]はグラデーションの2色（起動画面と同じく`[primary,
/// primaryContainer]`・`[secondary, secondaryContainer]`、または
/// ユーザーが色を指定した場合はその色から作った2色）。
/// [foreground]はアイコン・文字の色。
///
/// 端末やランチャーによってはウィジェットが数百px四方で置かれるため、
/// 論理150pxの意匠を[scale]倍（既定3倍＝450px相当）で焼く。
Future<String?> saveShortcutWidgetImage({
  required HomeWidgetKind kind,
  required IconData icon,
  ShortcutWidgetLogo? logo,
  required String label,
  String? subLabel,
  Locale? locale,
  required List<Color> colors,
  required Color foreground,
  ShortcutWidgetShape shape = ShortcutWidgetShape.square,
  double scale = 3,
}) async {
  final dir = await getTemporaryDirectory();
  // 種類・縦横比ごとに固定のファイル名へ上書きするので、古い画像が
  // 溜まらない。
  final file = File(
    '${dir.path}/home_widget_shortcut_${kind.name}_${shape.name}.png',
  );
  // 書き出し直すたびに全部の種類を焼き直さない（1つのウィジェットの色を
  // 変えただけで、ほかの種類の画像まで作っていた）。この起動の中で同じ
  // 中身を焼いたファイルが残っていれば、それを使う。
  final signature = [
    shape.name,
    scale,
    icon.codePoint,
    icon.fontFamily,
    icon.fontPackage,
    logo != null,
    label,
    subLabel,
    locale?.toLanguageTag(),
    for (final color in colors) color.toARGB32(),
    foreground.toARGB32(),
  ].join('\u0000');
  if (_bakedSignatures[file.path] == signature && file.existsSync()) {
    return file.path;
  }
  final image = await renderShortcutWidgetImage(
    icon: icon,
    logo: logo,
    label: label,
    subLabel: subLabel,
    locale: locale,
    colors: colors,
    foreground: foreground,
    shape: shape,
    scale: scale,
  );
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  final bytes = byteData?.buffer.asUint8List();
  if (bytes == null) return null;

  _bakedSignatures.remove(file.path);
  await file.writeAsBytes(bytes, flush: true);
  _bakedSignatures[file.path] = signature;
  return file.path;
}

/// この起動の中で焼いた画像のファイルと、その中身を決めた値。アプリを
/// 入れ替えた後は描き方が変わりうるので、起動をまたいでは覚えない。
final Map<String, String> _bakedSignatures = {};

/// [saveShortcutWidgetImage]の描画本体。テストから画素を直接検証できるよう
/// ファイル保存とは分けてある。
///
/// [logo]を渡すと、[icon]・[label]・[subLabel]の代わりにアプリのロゴ
/// （モノグラムとアプリ名）を描く（起動画面ウィジェット）。
Future<ui.Image> renderShortcutWidgetImage({
  required IconData icon,
  ShortcutWidgetLogo? logo,
  required String label,
  String? subLabel,
  Locale? locale,
  required List<Color> colors,
  required Color foreground,
  ShortcutWidgetShape shape = ShortcutWidgetShape.square,
  double scale = 3,
}) async {
  const margin = ShortcutWidgetDesign.shadowMargin;
  final size = ShortcutWidgetDesign.tileSizeOf(shape);
  final horizontal = shape == ShortcutWidgetShape.wide;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(scale);

  final tile = Rect.fromLTWH(margin, margin, size.width, size.height);
  _paintTile(canvas, tile, colors);

  if (logo != null) {
    _paintLogo(canvas, tile, logo, foreground, horizontal: horizontal);
    return _finish(recorder, size, scale);
  }

  final fit = ShortcutWidgetFit.of(
    label: label,
    subLabel: subLabel,
    locale: locale,
    shape: shape,
  );
  final iconPainter = _painter(
    String.fromCharCode(icon.codePoint),
    TextStyle(
      fontSize: fit.iconSize,
      fontFamily: icon.fontFamily,
      package: icon.fontPackage,
      color: foreground,
      height: 1,
    ),
  );

  // 横並びのときは、アイコンと余白を引いた残りが文字の使える幅になる。
  final textWidth = ShortcutWidgetFit.textWidthFor(shape, fit.iconSize);

  final labelPainter = _painter(
    fit.label,
    shortcutWidgetTextStyle(
      locale: locale,
      color: foreground,
      size: fit.labelSize,
      bold: true,
    ),
    maxWidth: textWidth,
  );
  final subPainter = fit.subLabel == null
      ? null
      : _painter(
          fit.subLabel!,
          shortcutWidgetTextStyle(
            locale: locale,
            color: foreground,
            size: fit.subLabelSize,
            bold: false,
          ),
          maxWidth: textWidth,
        );

  final textPainters = [labelPainter, ?subPainter];
  final textHeight = textPainters.fold<double>(0, (a, p) => a + p.height);

  if (horizontal) {
    // アイコン｜文字（縦積み）を横に並べ、まとめてタイルの中央へ置く。
    // **折り返した行の`TextPainter.width`は`maxWidth`そのもの**になるため、
    // それを文字の幅として使うと（実際の字面より広いぶん）アイコンが左へ
    // 押し出され、アイコンと文字の間に大きな隙間が空く。実際に描かれる
    // 行の幅（`computeLineMetrics`）で測る。
    final textBlockWidth = textPainters.fold<double>(
      0,
      (a, p) => math.max(a, _inkWidth(p)),
    );
    final groupWidth =
        iconPainter.width + ShortcutWidgetDesign.gapAfterIcon + textBlockWidth;
    final left = tile.left + (size.width - groupWidth) / 2;
    iconPainter.paint(
      canvas,
      Offset(left, tile.top + (size.height - iconPainter.height) / 2),
    );
    final textLeft =
        left + iconPainter.width + ShortcutWidgetDesign.gapAfterIcon;
    var y = tile.top + (size.height - textHeight) / 2;
    for (final painter in textPainters) {
      painter.paint(
        canvas,
        Offset(textLeft + (textBlockWidth - painter.width) / 2, y),
      );
      y += painter.height;
    }
  } else {
    // アイコン・ラベル・サブラベルを縦に積んで、タイルの中央へ置く。
    final totalHeight =
        iconPainter.height + ShortcutWidgetDesign.gapAfterIcon + textHeight;
    var y = tile.top + (size.height - totalHeight) / 2;
    for (final painter in [iconPainter, ...textPainters]) {
      painter.paint(
        canvas,
        Offset(tile.left + (size.width - painter.width) / 2, y),
      );
      y +=
          painter.height +
          (painter == iconPainter ? ShortcutWidgetDesign.gapAfterIcon : 0);
    }
  }

  return _finish(recorder, size, scale);
}

Future<ui.Image> _finish(
  ui.PictureRecorder recorder,
  Size size,
  double scale,
) async {
  const margin = ShortcutWidgetDesign.shadowMargin;
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    ((size.width + margin * 2) * scale).round(),
    ((size.height + margin * 2) * scale).round(),
  );
  picture.dispose();
  return image;
}

/// アプリのロゴ（モノグラムとアプリ名）を[tile]の中央へ描く。横長は
/// モノグラム｜アプリ名を横に、ほかは縦に並べる（アイコンと文言と同じ
/// 置き方）。
void _paintLogo(
  Canvas canvas,
  Rect tile,
  ShortcutWidgetLogo logo,
  Color color, {
  required bool horizontal,
}) {
  const box = ShortcutWidgetDesign.iconSize;
  const mark = box * ShortcutWidgetLogo.monogramInset;
  const nameWidth = box * ShortcutWidgetLogo.wordmarkWidthRatio;
  const nameHeight = nameWidth / niarimWordmarkAspect;
  const gap = ShortcutWidgetDesign.gapAfterIcon;
  final Offset boxTopLeft;
  final Offset nameTopLeft;
  if (horizontal) {
    const groupWidth = box + gap + nameWidth;
    final left = tile.left + (tile.width - groupWidth) / 2;
    boxTopLeft = Offset(left, tile.top + (tile.height - box) / 2);
    nameTopLeft = Offset(
      left + box + gap,
      tile.top + (tile.height - nameHeight) / 2,
    );
  } else {
    const groupHeight = box + gap + nameHeight;
    final top = tile.top + (tile.height - groupHeight) / 2;
    boxTopLeft = Offset(tile.left + (tile.width - box) / 2, top);
    nameTopLeft = Offset(
      tile.left + (tile.width - nameWidth) / 2,
      top + box + gap,
    );
  }
  const inset = (box - mark) / 2;
  _paintTinted(
    canvas,
    Rect.fromLTWH(boxTopLeft.dx + inset, boxTopLeft.dy + inset, mark, mark),
    logo.monogram,
    color,
  );
  _paintTinted(
    canvas,
    nameTopLeft & const Size(nameWidth, nameHeight),
    logo.wordmark,
    color,
  );
}

/// 作品のフレームを表示するウィジェット（「作品を選ぶ」）の並び。意匠と
/// 同じ角丸・影のタイルいっぱいにフレームを敷き、下の左右の真ん中に縁取りした
/// 文を置く（所有者の依頼、2026-12-02「ウィジェットの領域いっぱいにその画像を
/// 表示するようにしてください。文字は左右中央下側に縁取り付きで表示して、
/// 起動画面のウィジェットはアイコンを表示するのでなくNIARIMという文字を
/// 下側に表示してください」）。起動画面はアプリ名の書き文字、作品をつくる・
/// 作品広場はタップで開くものの印と名前。
class ArtworkWidgetDesign {
  /// 文の左右と下の余白。
  static const double padding = 12;

  /// 文の大きさ。入らないときは[minCaptionScale]まで小さくする。
  static const double captionSize = 15;
  static const double minCaptionScale = 0.7;

  /// 文の前の印（作品をつくる・作品広場）の大きさと間。
  static const double iconSize = 18;
  static const double iconGap = 4;

  /// 起動画面ウィジェットのアプリ名の書き文字の幅。
  static const double wordmarkWidth = 84;

  /// 縁取りの太さ（文の外側へ出る幅）。
  static const double outline = 1.6;

  const ArtworkWidgetDesign._();

  /// 文・印・書き文字の縁取りの色。文字色が明るければ暗く、暗ければ明るく
  /// する（どの絵の上でも読めるように）。
  static Color outlineFor(Color foreground) =>
      foreground.computeLuminance() > 0.4
      ? const Color(0xCC000000)
      : const Color(0xCCFFFFFF);
}

/// 作品のフレームのウィジェットの下の文（文が入らなければ字を小さくし、
/// それでも入らなければ「…」で切る）。[stroke]を渡すと縁取りを描く書式。
TextPainter _captionPainter(
  String caption,
  Locale? locale,
  Color color,
  double maxWidth, {
  Paint? stroke,
  double? fixedSize,
}) {
  TextPainter make(double size) {
    // 縁取りは同じ書式で、色の代わりに線の塗りを渡す（TextStyleは色と
    // foregroundを一緒に持てない）。
    final style = stroke == null
        ? shortcutWidgetTextStyle(
            locale: locale,
            color: color,
            size: size,
            bold: true,
          )
        : TextStyle(
            fontSize: size,
            fontWeight: FontWeight.bold,
            fontFamily: headingFontFamilyFor(locale),
            fontFamilyFallback: headingFontFallbackFor(locale),
            foreground: stroke,
          );
    return TextPainter(
      text: TextSpan(text: caption, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
  }

  if (fixedSize != null) return make(fixedSize);
  for (
    var scale = 1.0;
    scale > ArtworkWidgetDesign.minCaptionScale - 0.001;
    scale -= 0.05
  ) {
    final painter = make(ArtworkWidgetDesign.captionSize * scale);
    if (!painter.didExceedMaxLines) return painter;
    painter.dispose();
  }
  return make(
    ArtworkWidgetDesign.captionSize * ArtworkWidgetDesign.minCaptionScale,
  );
}

/// 作品のフレームのウィジェットを描く。[frame]は選んだフレームを合成した
/// 絵（作品の紙の色を敷いたもの）で、タイルいっぱいに縦横比のまま敷く
/// （はみ出す所は切る）。下の文は[logo]を渡すとアプリ名の書き文字（起動画面）、
/// 渡さなければ[icon]と[caption]。
Future<ui.Image> renderArtworkWidgetImage({
  required ui.Image frame,
  required String caption,
  IconData? icon,
  ShortcutWidgetLogo? logo,
  Locale? locale,
  required List<Color> colors,
  required Color foreground,
  ShortcutWidgetShape shape = ShortcutWidgetShape.square,
  double scale = 3,
}) async {
  const margin = ShortcutWidgetDesign.shadowMargin;
  final size = ShortcutWidgetDesign.tileSizeOf(shape);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(scale);
  final tile = Rect.fromLTWH(margin, margin, size.width, size.height);
  // 影と下地は意匠と同じ（フレームの紙が透明な所があっても下地が見える）。
  _paintTile(canvas, tile, colors);

  canvas.save();
  canvas.clipRRect(
    RRect.fromRectAndRadius(
      tile,
      const Radius.circular(ShortcutWidgetDesign.cornerRadius),
    ),
  );
  final source = Rect.fromLTWH(
    0,
    0,
    frame.width.toDouble(),
    frame.height.toDouble(),
  );
  final fitted = applyBoxFit(BoxFit.cover, source.size, tile.size);
  canvas.drawImageRect(
    frame,
    Alignment.center.inscribe(fitted.source, source),
    tile,
    Paint()..filterQuality = FilterQuality.medium,
  );
  canvas.restore();

  const pad = ArtworkWidgetDesign.padding;
  final outline = ArtworkWidgetDesign.outlineFor(foreground);
  if (logo != null) {
    const width = ArtworkWidgetDesign.wordmarkWidth;
    const height = width / niarimWordmarkAspect;
    final rect = Rect.fromLTWH(
      tile.center.dx - width / 2,
      tile.bottom - pad - height,
      width,
      height,
    );
    _paintOutlined(
      (offset, color) =>
          _paintTinted(canvas, rect.shift(offset), logo.wordmark, color),
      outline,
      foreground,
    );
    return _finish(recorder, size, scale);
  }

  final iconRoom = icon == null
      ? 0.0
      : ArtworkWidgetDesign.iconSize + ArtworkWidgetDesign.iconGap;
  final maxWidth = size.width - pad * 2 - iconRoom;
  final fill = _captionPainter(caption, locale, foreground, maxWidth);
  final fontSize = (fill.text!.style!.fontSize)!;
  final stroke = _captionPainter(
    caption,
    locale,
    foreground,
    maxWidth,
    fixedSize: fontSize,
    stroke: Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ArtworkWidgetDesign.outline * 2
      ..strokeJoin = StrokeJoin.round
      ..color = outline,
  );
  final rowHeight = math.max(
    fill.height,
    icon == null ? 0.0 : ArtworkWidgetDesign.iconSize,
  );
  final rowWidth = iconRoom + _inkWidth(fill);
  var x = tile.left + (size.width - rowWidth) / 2;
  final rowTop = tile.bottom - pad - rowHeight;
  if (icon != null) {
    final glyph = String.fromCharCode(icon.codePoint);
    TextPainter iconPainter(Color color) => _painter(
      glyph,
      TextStyle(
        fontSize: ArtworkWidgetDesign.iconSize,
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        color: color,
        height: 1,
      ),
    );
    final iconFill = iconPainter(foreground);
    final iconOutline = iconPainter(outline);
    final at = Offset(x, rowTop + (rowHeight - iconFill.height) / 2);
    _paintOutlined(
      (offset, color) => (color == foreground ? iconFill : iconOutline).paint(
        canvas,
        at + offset,
      ),
      outline,
      foreground,
    );
    iconFill.dispose();
    iconOutline.dispose();
    x += iconRoom;
  }
  final at = Offset(x, rowTop + (rowHeight - fill.height) / 2);
  stroke.paint(canvas, at);
  fill.paint(canvas, at);
  stroke.dispose();
  fill.dispose();
  return _finish(recorder, size, scale);
}

/// 印・書き文字のように1色の絵の縁取りを、[outline]の色で周りの8方向に
/// ずらして描いてから、[fill]の色で本体を描く。
void _paintOutlined(
  void Function(Offset offset, Color color) paint,
  Color outline,
  Color fill,
) {
  const d = ArtworkWidgetDesign.outline;
  const diagonal = d * 0.7071;
  for (final offset in const [
    Offset(d, 0),
    Offset(-d, 0),
    Offset(0, d),
    Offset(0, -d),
    Offset(diagonal, diagonal),
    Offset(-diagonal, diagonal),
    Offset(diagonal, -diagonal),
    Offset(-diagonal, -diagonal),
  ]) {
    paint(offset, outline);
  }
  paint(Offset.zero, fill);
}

/// [renderArtworkWidgetImage]で描いてPNGのパスを返す（種類・縦横比ごとに
/// 固定のファイル名）。
Future<String?> saveArtworkWidgetImage({
  required HomeWidgetKind kind,
  required ui.Image frame,
  required String caption,
  IconData? icon,
  ShortcutWidgetLogo? logo,
  Locale? locale,
  required List<Color> colors,
  required Color foreground,
  ShortcutWidgetShape shape = ShortcutWidgetShape.square,
  double scale = 3,
}) async {
  final image = await renderArtworkWidgetImage(
    frame: frame,
    caption: caption,
    icon: icon,
    logo: logo,
    locale: locale,
    colors: colors,
    foreground: foreground,
    shape: shape,
    scale: scale,
  );
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  final bytes = byteData?.buffer.asUint8List();
  if (bytes == null) return null;
  final dir = await getTemporaryDirectory();
  final file = File(
    '${dir.path}/home_widget_artwork_${kind.name}_${shape.name}.png',
  );
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

/// 意匠と作品のフレームのウィジェットに共通のタイル（影・角丸・
/// グラデーション。起動画面のボタンと同じ）。
void _paintTile(Canvas canvas, Rect tile, List<Color> colors) {
  final rrect = RRect.fromRectAndRadius(
    tile,
    const Radius.circular(ShortcutWidgetDesign.cornerRadius),
  );
  // Material elevation 4相当の影（`_SplashActionButton`の
  // `Material(elevation: 4, shadowColor: colors.first * 0.5)`に相当）。
  canvas.drawRRect(
    rrect.shift(const Offset(0, 2)),
    Paint()
      ..color = colors.first.withValues(alpha: 0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
  );
  canvas.drawRRect(
    rrect,
    Paint()
      ..shader = ui.Gradient.linear(tile.topLeft, tile.bottomRight, [
        colors.first,
        colors.last,
      ]),
  );
}

/// [painter]が実際に描く行のうち、いちばん広い行の幅。
///
/// 折り返しが起きると`TextPainter.width`は`layout`へ渡した`maxWidth`を
/// そのまま返すので、字面の幅を知りたいときはこちらを使う。
double _inkWidth(TextPainter painter) {
  final lines = painter.computeLineMetrics();
  if (lines.isEmpty) return painter.width;
  return lines.fold<double>(0, (a, l) => math.max(a, l.width));
}

TextPainter _painter(
  String text,
  TextStyle style, {
  double maxWidth = double.infinity,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
  )..layout(maxWidth: maxWidth);
  return painter;
}
