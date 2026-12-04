import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show SingleActivator;

/// キーボード・左手デバイス用ショートカットに割り当てられる、
/// ツール選択・カスタム自動操作以外の主要操作。
enum ShortcutCommand {
  undo,
  redo,
  toggleLayerPanel,
  playPause,
  previousFrame,
  nextFrame,
  selectAll,
  copy,
  cut,
  paste,
  canvasFit,
  canvasActualPixels,
  canvasZoomIn,
  canvasZoomOut,
  canvasRotateLeft,
  canvasRotateRight,
  canvasResetRotation,
  // 表示だけの左右・上下の反転（キャンバス。既定のキーは無い）。
  canvasFlipHorizontal,
  canvasFlipVertical,
}

/// キーボード・左手デバイス用ショートカットの1件分の割り当て。
/// 割り当て先は次のいずれか1つ：
/// - ツール選択 → [toolKey]（必須）・[brushId]・[sizeOverride]
/// - 主要操作 → [command]
/// - Premiumのカスタム自動操作 → [automationId]
class ShortcutBinding {
  final String id;

  /// 足したときの名前（足したときの表示言語の文。既定のものは英語）。
  /// 画面ではこれを出さず、表示のたびに名前を作る（`shortcutDisplayLabel`）：
  /// 操作と消しゴム・スポイト・バケツは種類から今の言語で、ブラシは
  /// [brushId]のブラシの今の名前と[sizeOverride]の太さで（ブラシが無ければ
  /// この名前）。保存の形を変えないよう（前の版・引き継ぎで読めるよう）
  /// 残している。
  final String label;
  final int keyId; // LogicalKeyboardKey.keyId
  final bool control;
  final bool shift;
  final bool alt;
  final bool meta;
  final String? toolKey;
  final String? brushId;
  final double? sizeOverride;
  final ShortcutCommand? command;
  final String? automationId;

  const ShortcutBinding({
    required this.id,
    required this.label,
    required this.keyId,
    this.control = false,
    this.shift = false,
    this.alt = false,
    this.meta = false,
    this.toolKey,
    this.brushId,
    this.sizeOverride,
    this.command,
    this.automationId,
  });

  LogicalKeyboardKey get key => LogicalKeyboardKey(keyId);

  bool get isToolAction => toolKey != null;

  /// キーを押し続けたときの繰り返しで、もう一度実行してよい操作。
  /// 取り消し・やり直しとコマ送りだけ。貼り付け・全選択・表示の切り替え・
  /// ツール選択・自動操作は、押し続けると何十回も実行されてしまう
  /// （ホームでCtrl+Vを押し続けると作品の複製が次々にできていた）。
  static const repeatableCommands = {
    ShortcutCommand.undo,
    ShortcutCommand.redo,
    ShortcutCommand.previousFrame,
    ShortcutCommand.nextFrame,
  };

  SingleActivator get activator => SingleActivator(
    key,
    control: control,
    shift: shift,
    alt: alt,
    meta: meta,
    includeRepeats: repeatableCommands.contains(command),
  );

  /// 同じキー＋修飾キーの組み合わせかどうか（重複登録の検出に使用）。
  bool sameKeyCombo(ShortcutBinding other) =>
      keyId == other.keyId &&
      control == other.control &&
      shift == other.shift &&
      alt == other.alt &&
      meta == other.meta;

  String get comboLabel {
    final parts = <String>[
      if (control) 'Ctrl',
      if (shift) 'Shift',
      if (alt) 'Alt',
      if (meta) 'Meta',
      _keyName(key),
    ];
    return parts.join('+');
  }

  /// キーの名前。スペースのように見える字の無いキーは名前で出す（以前は
  /// keyLabelの「 」のままで、再生・一時停止のキーの欄が空に見えた）。
  static String _keyName(LogicalKeyboardKey key) {
    final label = key.keyLabel;
    if (label.trim().isNotEmpty) return label;
    if (key == LogicalKeyboardKey.space) return 'Space';
    final debug = key.debugName;
    if (debug != null && debug.isNotEmpty) return debug;
    return label;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'keyId': keyId,
    'control': control,
    'shift': shift,
    'alt': alt,
    'meta': meta,
    'toolKey': toolKey,
    'brushId': brushId,
    'sizeOverride': sizeOverride,
    'command': command?.name,
    'automationId': automationId,
  };

  factory ShortcutBinding.fromJson(Map<String, dynamic> json) =>
      ShortcutBinding(
        id: json['id'] as String,
        label: json['label'] as String,
        keyId: json['keyId'] as int,
        control: json['control'] as bool? ?? false,
        shift: json['shift'] as bool? ?? false,
        alt: json['alt'] as bool? ?? false,
        meta: json['meta'] as bool? ?? false,
        toolKey: json['toolKey'] as String?,
        brushId: json['brushId'] as String?,
        sizeOverride: (json['sizeOverride'] as num?)?.toDouble(),
        command: (json['command'] as String?) == null
            ? null
            : ShortcutCommand.values.byName(json['command'] as String),
        automationId: json['automationId'] as String?,
      );
}
