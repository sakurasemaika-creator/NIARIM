import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/text_object.dart';

/// ルビ注釈の記法：`{漢字|かんじ}`。縦書き・横書きの両方に対応する。
/// ルビを含まない場合は通常のParagraphBuilder一括レイアウト
/// （自動折り返し対応）を使い、ルビを含む場合のみ実行単位ごとの手動配置
/// （自動折り返し非対応）へ切り替える。
final RegExp _rubyPattern = RegExp(r'\{([^{}|]+)\|([^{}|]+)\}');

/// テキストレイヤーのラスタライズ。
/// TextObjectをキャンバスサイズのRGBAバッファへ焼き込む。編集時のみ文字情報を
/// 保持し、表示・書き出し時はこの結果（キャッシュ画像）を使うというラスター専用
/// アプリの方針に沿う。横書き・縦書きの両方に対応する。
///
/// [family]を描くときに使う書体へ読み替える。同梱をやめた源ノ明朝
/// （'NotoSerifJP'、太さ200のExtraLight）は、収録文字が白光明朝と完全に
/// 一致するため、白光明朝で描く。以前の作品で源ノ明朝を選んだ文字も、
/// 同じ字が出る（太さだけ白光明朝の600になる。まったく同じ太さで描き
/// たいときは、カタログの「Noto Serif JP ExtraLight」をダウンロードして
/// 選び直す）。それ以外の書体はそのまま返す。
String _renderFontFamily(String family) =>
    family == 'NotoSerifJP' ? 'HakkouMincho' : family;

/// [pixelMode]がtrueの場合、ラスタライズ後にアンチエイリアスを除去する
/// （呼び出し元でFontService.pixelModeForFamily(text.fontFamily)の結果を
/// 渡す想定。ドットフォントをにじませずくっきり表示するための設定で、
/// ブラシのdotPenModeと同じ考え方）。
///
/// [center]を渡すと、[TextObject.position]（左上）の代わりに文字の塊の
/// 中心をその点へ置く（タイムラインのテキスト素材はキャンバスの中心に
/// 置き、移動・回転はキーフレームで行う）。
Future<Uint8List?> rasterizeTextObject(
  TextObject text,
  int canvasWidth,
  int canvasHeight, {
  bool pixelMode = false,
  ui.Offset? center,
}) async {
  final data = text.direction == TextWritingDirection.vertical
      ? await _rasterizeVertical(text, canvasWidth, canvasHeight, center)
      : await _rasterizeHorizontal(text, canvasWidth, canvasHeight, center);
  if (data == null || !pixelMode) return data;
  return _applyPixelModeThreshold(data, text);
}

/// ピクセルモード：各画素のアルファをテキストの意図した最大アルファ
/// （文字色のアルファ×レイヤー不透明度）か0かの二値へスナップし、
/// フォントの輪郭のアンチエイリアスを除去する（RGB値は元々straight
/// alphaで文字色そのものが入っているため変更不要。ブラシの
/// `dotPenMode`（`dist <= radius ? 1.0 : 0.0`）と同じ「境界で完全に
/// 切り替える」考え方の文字版）。
Uint8List _applyPixelModeThreshold(Uint8List data, TextObject text) {
  final maxAlpha = (text.color.a * text.opacity * 255).round().clamp(0, 255);
  if (maxAlpha <= 0) return data;
  final result = Uint8List.fromList(data);
  final threshold = maxAlpha / 2;
  for (int i = 3; i < result.length; i += 4) {
    result[i] = result[i] >= threshold ? maxAlpha : 0;
  }
  return result;
}

/// 縁取りを描く絵の具：縁取りの幅の2倍の線（角は丸）と、文字そのものの
/// 塗り。どちらも縁取りの色（不透明）で描くと、文字から縁取りの幅以内の所が
/// ちょうど塗られ、縁はなめらかにアンチエイリアスされる。
///
/// 以前は文字を8方向へ縁取りの幅だけずらして8回重ねていたので、方向の
/// 間の所（斜め）で縁取りが内側へ欠け、角やカーブの外側の縁がぎざぎざに
/// なった（太い縁取りほど目立つ）。
List<ui.Paint> _outlinePaints(TextOutline outline) {
  final opaque = outline.color.withValues(alpha: 1);
  return [
    ui.Paint()
      ..color = opaque
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = outline.width * 2
      ..strokeJoin = ui.StrokeJoin.round
      ..strokeCap = ui.StrokeCap.round,
    ui.Paint()..color = opaque,
  ];
}

/// 縁取りの色の不透明度は、線と塗りを重ねた全体へ1回だけかける（線と塗りが
/// 重なる所・字どうしの縁取りが重なる所だけ濃くならないように）。
void _paintOutline(
  ui.Canvas canvas,
  TextOutline outline,
  void Function(ui.Paint paint) draw,
) {
  final alpha = outline.color.a;
  if (alpha <= 0) return;
  final layered = alpha < 1;
  if (layered) {
    canvas.saveLayer(
      null,
      ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, alpha),
    );
  }
  for (final paint in _outlinePaints(outline)) {
    draw(paint);
  }
  if (layered) canvas.restore();
}

Future<Uint8List?> _rasterizeHorizontal(
  TextObject text,
  int canvasWidth,
  int canvasHeight,
  ui.Offset? center,
) {
  if (_rubyPattern.hasMatch(text.text)) {
    return _rasterizeHorizontalWithRuby(
      text,
      canvasWidth,
      canvasHeight,
      center,
    );
  }
  return _rasterizeHorizontalSimple(text, canvasWidth, canvasHeight, center);
}

/// ルビを含まない横書き（従来実装）。ParagraphBuilder一括レイアウトのため
/// 自動折り返し（幅制約超過時の改行）に対応する。
Future<Uint8List?> _rasterizeHorizontalSimple(
  TextObject text,
  int canvasWidth,
  int canvasHeight,
  ui.Offset? center,
) async {
  final fontStyle = text.isItalic ? ui.FontStyle.italic : ui.FontStyle.normal;
  final fontWeight = text.isBold ? ui.FontWeight.bold : ui.FontWeight.normal;

  final style = ui.TextStyle(
    color: text.color.withValues(alpha: text.color.a * text.opacity),
    fontSize: text.fontSize,
    fontFamily: _renderFontFamily(text.fontFamily),
    fontStyle: fontStyle,
    fontWeight: fontWeight,
    letterSpacing: text.letterSpacing,
    height: text.lineHeight,
  );

  final paragraphStyle = ui.ParagraphStyle(textAlign: text.align);
  final builder = ui.ParagraphBuilder(paragraphStyle)
    ..pushStyle(style)
    ..addText(text.text);
  final paragraph = builder.build()
    ..layout(const ui.ParagraphConstraints(width: 2000));
  // Lay out again as wide as the longest line: centred and right-aligned
  // lines then line up inside the text block, not across the 2000 px box
  // (which put them far to the right of where the text was placed).
  final blockWidth = paragraph.longestLine.ceilToDouble() + 1;
  paragraph.layout(ui.ParagraphConstraints(width: blockWidth));

  final textWidth = paragraph.longestLine;
  final textHeight = paragraph.height;

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.save();
  // position（レイヤー上の配置基準点）を中心に回転・拡大を適用する
  final centerX = center?.dx ?? text.position.dx + textWidth / 2;
  final centerY = center?.dy ?? text.position.dy + textHeight / 2;
  canvas.translate(centerX, centerY);
  canvas.rotate(text.rotation * math.pi / 180);
  canvas.scale(text.scale);
  canvas.translate(-textWidth / 2, -textHeight / 2);

  // アウトライン（縁取り）：本文の下に、縁取りの色の太い線と塗りで描く。
  final outline = text.outline;
  if (outline != null && outline.enabled && outline.width > 0) {
    _paintOutline(canvas, outline, (paint) {
      final outlineStyle = ui.TextStyle(
        foreground: paint,
        fontSize: text.fontSize,
        fontFamily: _renderFontFamily(text.fontFamily),
        fontStyle: fontStyle,
        fontWeight: fontWeight,
        letterSpacing: text.letterSpacing,
        height: text.lineHeight,
      );
      final outlineBuilder = ui.ParagraphBuilder(paragraphStyle)
        ..pushStyle(outlineStyle)
        ..addText(text.text);
      final outlineParagraph = outlineBuilder.build()
        ..layout(ui.ParagraphConstraints(width: blockWidth));
      canvas.drawParagraph(outlineParagraph, ui.Offset.zero);
    });
  }

  canvas.drawParagraph(paragraph, ui.Offset.zero);
  canvas.restore();

  final picture = recorder.endRecording();
  final image = await picture.toImage(canvasWidth, canvasHeight);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return byteData?.buffer.asUint8List();
}

/// 横書きの1レイアウト実行単位（ルビなしの地の文、またはルビ付き基底文字列）。
class _HRun {
  final String text;
  final String? ruby;
  const _HRun({required this.text, this.ruby});
}

/// 1行分のテキストを、ルビ記法（{base|ruby}）の有無で実行単位へ分解する。
List<_HRun> _parseRubyRuns(String line) {
  final runs = <_HRun>[];
  int cursor = 0;
  for (final match in _rubyPattern.allMatches(line)) {
    if (match.start > cursor) {
      runs.add(_HRun(text: line.substring(cursor, match.start)));
    }
    runs.add(_HRun(text: match.group(1)!, ruby: match.group(2)!));
    cursor = match.end;
  }
  if (cursor < line.length) {
    runs.add(_HRun(text: line.substring(cursor)));
  }
  return runs;
}

/// ルビ（{base|ruby}記法）を含む横書き。実行単位ごとに個別レイアウトして
/// 左→右に手動配置するため、ParagraphBuilder一括レイアウトの自動折り返し
/// （幅制約超過時の改行）には対応しない（既知の簡略化。手動改行\nのみ対応）。
/// ルビは各基底実行の直上に、基底の幅へ収まるよう小さいフォントサイズで
/// 中央揃えに表示する（縦書きのルビは列の右側、横書きのルビは行の上側という
/// 一般的な配置慣習に合わせる）。
Future<Uint8List?> _rasterizeHorizontalWithRuby(
  TextObject text,
  int canvasWidth,
  int canvasHeight,
  ui.Offset? center,
) async {
  final fontStyle = text.isItalic ? ui.FontStyle.italic : ui.FontStyle.normal;
  final fontWeight = text.isBold ? ui.FontWeight.bold : ui.FontWeight.normal;

  ui.TextStyle styleFor(ui.Color? color, {ui.Paint? paint, double? size}) =>
      ui.TextStyle(
        color: paint == null ? color : null,
        foreground: paint,
        fontSize: size ?? text.fontSize,
        fontFamily: _renderFontFamily(text.fontFamily),
        fontStyle: fontStyle,
        fontWeight: fontWeight,
      );

  ui.Paragraph buildRun(String s, ui.TextStyle style) {
    final builder =
        ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: ui.TextAlign.left))
          ..pushStyle(style)
          ..addText(s);
    return builder.build()..layout(const ui.ParagraphConstraints(width: 4000));
  }

  final lines = text.text.split('\n').map(_parseRubyRuns).toList();
  final hasAnyRuby = lines.any((runs) => runs.any((r) => r.ruby != null));
  final lineAdvance = text.fontSize * text.lineHeight;
  // ルビ用の上部余白（そのテキストにルビが1つでもあれば全行分を確保し、
  // 行ごとの高さのばらつきを避けて見た目の行間を揃える）。
  final rubyReserve = hasAnyRuby ? text.fontSize * 0.6 : 0.0;
  final lineSlot = lineAdvance + rubyReserve;

  // 各行・各実行のレイアウト結果（幅）を先に計算し、行全体の幅・全体の
  // 幅（揃え計算用）を求める。
  final mainStyle = styleFor(
    text.color.withValues(alpha: text.color.a * text.opacity),
  );
  final lineWidths = <double>[];
  final lineRunWidths = <List<double>>[];
  for (final runs in lines) {
    final widths = runs
        .map((r) => buildRun(r.text, mainStyle).longestLine)
        .toList();
    lineRunWidths.add(widths);
    lineWidths.add(widths.fold<double>(0, (sum, w) => sum + w));
  }
  final totalWidth = lineWidths.isEmpty ? 0.0 : lineWidths.reduce(math.max);
  final totalHeight = lines.length * lineSlot;
  if (totalWidth <= 0 || totalHeight <= 0) return null;

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.save();
  final centerX = center?.dx ?? text.position.dx + totalWidth / 2;
  final centerY = center?.dy ?? text.position.dy + totalHeight / 2;
  canvas.translate(centerX, centerY);
  canvas.rotate(text.rotation * math.pi / 180);
  canvas.scale(text.scale);
  canvas.translate(-totalWidth / 2, -totalHeight / 2);

  final outline = text.outline;
  final hasOutline = outline != null && outline.enabled && outline.width > 0;

  void drawRuby(
    String ruby,
    double runX,
    double runWidth,
    double baseY,
    ui.Color color,
  ) {
    final rubySize = text.fontSize * 0.5;
    final rubyStyle = styleFor(color, size: rubySize);
    final paragraph = buildRun(ruby, rubyStyle);
    final rx = runX + (runWidth - paragraph.longestLine) / 2;
    final ry = baseY - rubyReserve + (rubyReserve - rubySize) / 2;
    canvas.drawParagraph(paragraph, ui.Offset(rx, ry.clamp(0.0, baseY)));
  }

  void drawLines(ui.TextStyle style, ui.Color color, {required bool withRuby}) {
    for (int lineIdx = 0; lineIdx < lines.length; lineIdx++) {
      final runs = lines[lineIdx];
      final widths = lineRunWidths[lineIdx];
      final lineWidth = lineWidths[lineIdx];
      final startX = switch (text.align) {
        ui.TextAlign.center => (totalWidth - lineWidth) / 2,
        ui.TextAlign.right => totalWidth - lineWidth,
        _ => 0.0,
      };
      final y = lineIdx * lineSlot + rubyReserve;

      double x = startX;
      for (int i = 0; i < runs.length; i++) {
        final run = runs[i];
        final width = widths[i];
        final paragraph = buildRun(run.text, style);
        canvas.drawParagraph(paragraph, ui.Offset(x, y));
        if (withRuby && run.ruby != null) {
          drawRuby(run.ruby!, x, width, y, color);
        }
        x += width;
      }
    }
  }

  if (hasOutline) {
    // ルビは縁取りせず、本文のみに縁取りを適用する
    _paintOutline(
      canvas,
      outline,
      (paint) => drawLines(
        styleFor(null, paint: paint),
        outline.color,
        withRuby: false,
      ),
    );
  }
  final mainColor = text.color.withValues(alpha: text.color.a * text.opacity);
  drawLines(mainStyle, mainColor, withRuby: true);

  canvas.restore();

  final picture = recorder.endRecording();
  final image = await picture.toImage(canvasWidth, canvasHeight);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return byteData?.buffer.asUint8List();
}

// ─── 縦書き ───────────────────────────────────────────────────────────────

enum _VKind {
  upright, // 全角文字・ルビ基底文字など、正立のまま縦に積む
  rotated, // 半角英字・記号など、単独文字を90°回転して配置
  tateChuYoko, // 半角数字2桁を1文字分の高さへ横並びで収める（縦中横）
}

/// 縦書きの1レイアウト単位（1文字〜ルビ基底文字列）。
class _VUnit {
  final String text;
  final _VKind kind;
  final String? ruby; // ルビ注釈（{base|ruby}のruby部分）。null=ルビなし
  const _VUnit({required this.text, required this.kind, this.ruby});

  /// この単位が占める「1文字分の高さ」の個数（upright/ルビ基底は文字数分、
  /// 回転・縦中横は常に1）。
  int get slotCount => kind == _VKind.upright ? text.characters.length : 1;
}

extension on String {
  /// 簡易的なUTF-16コードユニット単位の文字分割（絵文字等のサロゲートペアは
  /// 本アプリのテキストツールの想定利用範囲外として厳密対応しない）。
  List<String> get characters => split('');
}

bool _isHalfWidth(String ch) => ch.isNotEmpty && ch.codeUnitAt(0) <= 0x7F;
bool _isDigit(String ch) => RegExp(r'^[0-9]$').hasMatch(ch);

/// ルビ記法を含む1列分のテキストを、レイアウト単位の列へ分解する
/// （縦書き・ルビ・縦中横・半角英数字回転に対応）。
List<_VUnit> _parseColumnUnits(String column) {
  final units = <_VUnit>[];
  int cursor = 0;
  for (final match in _rubyPattern.allMatches(column)) {
    if (match.start > cursor) {
      units.addAll(_parsePlainRun(column.substring(cursor, match.start)));
    }
    final base = match.group(1)!;
    final ruby = match.group(2)!;
    units.add(_VUnit(text: base, kind: _VKind.upright, ruby: ruby));
    cursor = match.end;
  }
  if (cursor < column.length) {
    units.addAll(_parsePlainRun(column.substring(cursor)));
  }
  return units;
}

/// ルビ記法を含まないプレーンな文字列を、半角/全角・数字連続を判定しながら
/// レイアウト単位へ分解する。
/// - 全角文字：そのまま正立で縦に積む
/// - 半角数字が2つ連続：縦中横として1文字分の高さへ横並びで収める
/// - それ以外の半角文字（英字・記号・単独の数字）：90°回転して配置
List<_VUnit> _parsePlainRun(String text) {
  final units = <_VUnit>[];
  final chars = text.characters;
  int i = 0;
  while (i < chars.length) {
    final ch = chars[i];
    if (!_isHalfWidth(ch)) {
      units.add(_VUnit(text: ch, kind: _VKind.upright));
      i++;
      continue;
    }
    if (_isDigit(ch) && i + 1 < chars.length && _isDigit(chars[i + 1])) {
      units.add(_VUnit(text: ch + chars[i + 1], kind: _VKind.tateChuYoko));
      i += 2;
      continue;
    }
    units.add(_VUnit(text: ch, kind: _VKind.rotated));
    i++;
  }
  return units;
}

/// 縦書きラスタライズ。FlutterのParagraphBuilder/TextPainterは縦書きを直接
/// サポートしないため、1レイアウト単位ずつ個別にレイアウトして上→下・列は
/// 右→左の順に配置する自前実装。半角英数字の回転・縦中横・ルビ注釈
/// （{base|ruby}記法）に対応する。手動改行（\n）は列の区切りとして扱う。
Future<Uint8List?> _rasterizeVertical(
  TextObject text,
  int canvasWidth,
  int canvasHeight,
  ui.Offset? center,
) async {
  final fontStyle = text.isItalic ? ui.FontStyle.italic : ui.FontStyle.normal;
  final fontWeight = text.isBold ? ui.FontWeight.bold : ui.FontWeight.normal;

  // [paint]を渡すと色の代わりにその絵の具で描く（縁取り）。
  ui.TextStyle styleFor(ui.Color? color, {ui.Paint? paint, double? size}) =>
      ui.TextStyle(
        color: paint == null ? color : null,
        foreground: paint,
        fontSize: size ?? text.fontSize,
        fontFamily: _renderFontFamily(text.fontFamily),
        fontStyle: fontStyle,
        fontWeight: fontWeight,
      );

  // 手動改行で列を分割する（縦書きでは列は右から左へ進む）
  final rawColumns = text.text.split('\n');
  final columns = rawColumns.map(_parseColumnUnits).toList();
  final charAdvance = text.fontSize * text.lineHeight; // 1文字分の縦送り量
  final columnAdvance = text.fontSize * 1.15 + text.letterSpacing; // 列の間隔
  // ルビは列の右隣の空き（ルビの幅ぶん）に置く。以前は列の中（基底文字の
  // 右半分の上）に重ねていた。
  final rubySize = text.fontSize * 0.48;
  final hasRuby = columns.any((units) => units.any((u) => u.ruby != null));
  final rubyRoom = hasRuby ? rubySize * 1.2 : 0.0;
  final columnPitch = columnAdvance + rubyRoom;

  final slotsPerColumn = columns
      .map((units) => units.fold<int>(0, (sum, u) => sum + u.slotCount))
      .toList();
  final maxSlots = slotsPerColumn.isEmpty ? 0 : slotsPerColumn.reduce(math.max);
  if (maxSlots == 0) return null;

  final totalHeight = maxSlots * charAdvance;
  final totalWidth = columns.length * columnPitch;

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.save();
  final centerX = center?.dx ?? text.position.dx + totalWidth / 2;
  final centerY = center?.dy ?? text.position.dy + totalHeight / 2;
  canvas.translate(centerX, centerY);
  canvas.rotate(text.rotation * math.pi / 180);
  canvas.scale(text.scale);
  canvas.translate(-totalWidth / 2, -totalHeight / 2);

  final outline = text.outline;
  final hasOutline = outline != null && outline.enabled && outline.width > 0;

  void drawUprightChars(
    String s,
    ui.TextStyle style,
    double columnX,
    double y,
  ) {
    final chars = s.characters;
    for (int i = 0; i < chars.length; i++) {
      final builder =
          ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: ui.TextAlign.center))
            ..pushStyle(style)
            ..addText(chars[i]);
      final paragraph = builder.build()
        ..layout(ui.ParagraphConstraints(width: columnAdvance));
      canvas.drawParagraph(paragraph, ui.Offset(columnX, y + i * charAdvance));
    }
  }

  // 半角英数字の回転：文字を90°回転し、1文字分の高さのマス内に収める。
  void drawRotatedChar(
    String ch,
    ui.TextStyle style,
    double columnX,
    double y,
  ) {
    final builder =
        ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: ui.TextAlign.center))
          ..pushStyle(style)
          ..addText(ch);
    final paragraph = builder.build()
      ..layout(ui.ParagraphConstraints(width: charAdvance));
    canvas.save();
    canvas.translate(columnX + columnAdvance / 2, y + charAdvance / 2);
    canvas.rotate(math.pi / 2);
    canvas.translate(-charAdvance / 2, -charAdvance / 2);
    canvas.drawParagraph(paragraph, ui.Offset.zero);
    canvas.restore();
  }

  // 縦中横：半角数字2桁を正立のまま横並びで1文字分の高さに収める。
  void drawTateChuYoko(
    String pair,
    ui.Color color,
    ui.Paint? paint,
    double columnX,
    double y,
  ) {
    final miniSize = text.fontSize * 0.55;
    final miniStyle = styleFor(color, paint: paint, size: miniSize);
    final builder =
        ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: ui.TextAlign.center))
          ..pushStyle(miniStyle)
          ..addText(pair);
    final paragraph = builder.build()
      ..layout(ui.ParagraphConstraints(width: columnAdvance));
    final yOffset = (charAdvance - miniSize * text.lineHeight) / 2;
    canvas.drawParagraph(
      paragraph,
      ui.Offset(columnX, y + yOffset.clamp(0, charAdvance)),
    );
  }

  // ルビ（{base|ruby}記法）：基底文字の列の右に取った空き（[rubyRoom]）へ、
  // 基底が占める高さへ均等配置した小さな縦書きで表示する。
  void drawRuby(
    String ruby,
    double columnX,
    double y,
    double slotHeight,
    ui.Color color,
  ) {
    final chars = ruby.characters;
    if (chars.isEmpty) return;
    final rubyStyle = styleFor(color, size: rubySize);
    final step = slotHeight / chars.length;
    for (int i = 0; i < chars.length; i++) {
      final builder =
          ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: ui.TextAlign.center))
            ..pushStyle(rubyStyle)
            ..addText(chars[i]);
      final paragraph = builder.build()
        ..layout(ui.ParagraphConstraints(width: rubyRoom));
      final ry = y + i * step + (step - rubySize) / 2;
      canvas.drawParagraph(
        paragraph,
        ui.Offset(columnX + columnAdvance, ry.clamp(y, y + slotHeight)),
      );
    }
  }

  void drawColumns(ui.Color color, {ui.Paint? paint, required bool withRuby}) {
    final style = styleFor(color, paint: paint);
    for (int colIdx = 0; colIdx < columns.length; colIdx++) {
      // 列は右から左へ進む（縦書きの伝統的な配置）
      final columnX = totalWidth - (colIdx + 1) * columnPitch;
      final units = columns[colIdx];
      final columnSlots = units.fold<int>(0, (sum, u) => sum + u.slotCount);
      final columnHeight = columnSlots * charAdvance;
      // 揃え（左/中央/右）は縦書きでは列全体の縦方向の開始位置に読み替える
      final startY = switch (text.align) {
        ui.TextAlign.center => (totalHeight - columnHeight) / 2,
        ui.TextAlign.right => totalHeight - columnHeight,
        _ => 0.0,
      };

      double y = startY;
      for (final unit in units) {
        final slotHeight = unit.slotCount * charAdvance;
        switch (unit.kind) {
          case _VKind.upright:
            drawUprightChars(unit.text, style, columnX, y);
          case _VKind.rotated:
            drawRotatedChar(unit.text, style, columnX, y);
          case _VKind.tateChuYoko:
            drawTateChuYoko(unit.text, color, paint, columnX, y);
        }
        if (withRuby && unit.ruby != null) {
          drawRuby(unit.ruby!, columnX, y, slotHeight, color);
        }
        y += slotHeight;
      }
    }
  }

  if (hasOutline) {
    // ルビは縁取りせず、本文のみに縁取りを適用する
    _paintOutline(
      canvas,
      outline,
      (paint) => drawColumns(outline.color, paint: paint, withRuby: false),
    );
  }
  final mainColor = text.color.withValues(alpha: text.color.a * text.opacity);
  drawColumns(mainColor, withRuby: true);

  canvas.restore();

  final picture = recorder.endRecording();
  final image = await picture.toImage(canvasWidth, canvasHeight);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return byteData?.buffer.asUint8List();
}
