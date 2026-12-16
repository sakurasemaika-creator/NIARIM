import 'package:flutter/material.dart';

/// 区画同士に余白のある切り替えボタン。
///
/// Materialの[SegmentedButton]は区画が1pxも空かずに接して並ぶため、
/// ボタン同士がぴっちりくっついて見えた。こちらは同じ使い方
/// （[segments]・[selected]・[onSelectionChanged]）のまま、区画の間に
/// [gap]の余白を入れ、各区画を独立した丸いボタンとして描く。
/// 色・文字はテーマの`segmentedButtonTheme`を引き継ぐので、
/// 選択中／未選択の見分け方は従来どおり。
class SpacedSegmentedButton<T> extends StatefulWidget {
  const SpacedSegmentedButton({
    super.key,
    required this.segments,
    required this.selected,
    this.onSelectionChanged,
    this.multiSelectionEnabled = false,
    this.emptySelectionAllowed = false,
    this.expandedInsets,
    this.style,
    this.showSelectedIcon = true,
    this.selectedIcon,
    this.direction = Axis.horizontal,
    this.gap = 6,
  }) : assert(segments.length > 0),
       assert(selected.length > 0 || emptySelectionAllowed),
       assert(selected.length < 2 || multiSelectionEnabled);

  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;
  final bool multiSelectionEnabled;
  final bool emptySelectionAllowed;

  /// 従来の[SegmentedButton]互換のため受け取る。余白方式では
  /// 与えられた幅いっぱいに区画を等分するかどうかだけに使う
  /// （nullでも幅が決まっていれば等分し、決まっていなければ
  /// 一番広い区画にそろえる）。
  final EdgeInsets? expandedInsets;
  final ButtonStyle? style;
  final bool showSelectedIcon;
  final Widget? selectedIcon;
  final Axis direction;

  /// 区画同士の余白。
  final double gap;

  @override
  State<SpacedSegmentedButton<T>> createState() =>
      _SpacedSegmentedButtonState<T>();
}

class _SpacedSegmentedButtonState<T> extends State<SpacedSegmentedButton<T>> {
  // 区画ごとの状態（フォーカス・ホバー・選択）。押せる場所が見えるよう、
  // フォーカス色の解決とテストからの状態確認に使う。
  final _controllers = <T, WidgetStatesController>{};

  WidgetStatesController _controllerFor(ButtonSegment<T> segment) =>
      _controllers.putIfAbsent(segment.value, WidgetStatesController.new);

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _press(ButtonSegment<T> segment) {
    final callback = widget.onSelectionChanged;
    if (callback == null || !segment.enabled) return;
    final next = {...widget.selected};
    if (next.contains(segment.value)) {
      if (!widget.emptySelectionAllowed && next.length == 1) return;
      next.remove(segment.value);
    } else {
      if (!widget.multiSelectionEnabled) next.clear();
      next.add(segment.value);
    }
    callback(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final merged = (theme.segmentedButtonTheme.style ?? const ButtonStyle())
        .merge(widget.style);
    final buttonStyle = merged.copyWith(
      shape:
          merged.shape ??
          const WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder()),
      side:
          merged.side ??
          WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: theme.colorScheme.outlineVariant),
          ),
      padding:
          merged.padding ??
          const WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
      minimumSize:
          merged.minimumSize ??
          const WidgetStatePropertyAll<Size>(Size(48, 40)),
      tapTargetSize: merged.tapTargetSize ?? MaterialTapTargetSize.padded,
    );

    Widget segmentButton(ButtonSegment<T> segment) {
      final isSelected = widget.selected.contains(segment.value);
      final enabled = segment.enabled && widget.onSelectionChanged != null;
      final children = <Widget>[
        if (widget.showSelectedIcon && isSelected)
          widget.selectedIcon ?? const Icon(Icons.check, size: 18),
        ?segment.icon,
        ?segment.label,
      ];
      final content = children.length == 1
          ? children.single
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Flexible(child: children[i]),
                ],
              ],
            );
      Widget button = FilledButton(
        statesController: _controllerFor(segment),
        // 選択状態をButtonStyleの解決に渡すため、選択中は
        // FilledButtonの既定ではなくテーマの色をそのまま使う。
        style: buttonStyle.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => buttonStyle.backgroundColor?.resolve({
              ...states,
              if (isSelected) WidgetState.selected,
            }),
          ),
          foregroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => buttonStyle.foregroundColor?.resolve({
              ...states,
              if (isSelected) WidgetState.selected,
            }),
          ),
          iconColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => buttonStyle.iconColor?.resolve({
              ...states,
              if (isSelected) WidgetState.selected,
            }),
          ),
          side: WidgetStateProperty.resolveWith<BorderSide?>(
            (states) => buttonStyle.side?.resolve({
              ...states,
              if (isSelected) WidgetState.selected,
            }),
          ),
        ),
        onPressed: enabled ? () => _press(segment) : null,
        child: content,
      );
      button = Semantics(
        button: true,
        selected: isSelected,
        enabled: enabled,
        child: button,
      );
      if (segment.tooltip != null) {
        button = Tooltip(message: segment.tooltip!, child: button);
      }
      return button;
    }

    final buttons = [
      for (final segment in widget.segments) segmentButton(segment),
    ];

    if (widget.direction == Axis.vertical) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final column = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: widget.gap,
            children: [
              for (final button in buttons)
                if (constraints.hasBoundedHeight)
                  Expanded(child: button)
                else
                  button,
            ],
          );
          return constraints.hasBoundedWidth
              ? column
              : IntrinsicWidth(child: column);
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final row = Row(
          mainAxisSize: MainAxisSize.min,
          spacing: widget.gap,
          children: [for (final button in buttons) Expanded(child: button)],
        );
        // 幅が決まっていない場所（横スクロールの中など）では、
        // 一番広い区画にそろえた等幅で並べる。
        return constraints.hasBoundedWidth ? row : IntrinsicWidth(child: row);
      },
    );
  }
}
