import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'stepped_slider.dart';
import 'typing_dialog_inset.dart';

/// スライダーの数値表示部分をタップすると、直接テキスト入力で値を変更
/// できるようにする共通ウィジェット。既存のSlider横に置いているTextを
/// これに差し替えるだけで使える。
class EditableSliderValue extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final num value;
  final num min;
  final num max;
  final String? title;
  final String? unit;
  // trueの場合は整数入力（小数点キーボードを出さない・int.tryParseで検証）。
  final bool isInt;
  final ValueChanged<num> onChanged;
  final TextAlign? textAlign;

  const EditableSliderValue({
    super.key,
    required this.text,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.style,
    this.title,
    this.unit,
    this.isInt = true,
    this.textAlign,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showInputDialog(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: textAlign == TextAlign.right
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          Flexible(
            child: Text(text, style: style, textAlign: textAlign),
          ),
          const SizedBox(width: 2),
          Icon(
            Icons.edit,
            size: 9,
            color:
                (style?.color ?? Theme.of(context).colorScheme.onSurfaceVariant)
                    .withValues(alpha: 0.7),
          ),
        ],
      ),
    );
  }

  Future<void> _showInputDialog(BuildContext context) async {
    final result = await showDialog<num>(
      context: context,
      builder: (ctx) => _NumberInputDialog(
        title: title,
        unit: unit,
        initialValue: value,
        isInt: isInt,
        signed: min < 0,
        min: min,
        max: max,
      ),
    );
    if (result != null && result.isFinite) onChanged(result.clamp(min, max));
  }
}

/// 入力欄のTextEditingControllerを自身のStateで管理するダイアログ本体。
/// ダイアログの呼び出し元（EditableSliderValue._showInputDialog）で
/// controllerを生成してshowDialog完了直後にdispose()すると、閉じる
/// トランジションアニメーション中にまだTextFieldがcontrollerを参照して
/// おり「TextEditingController was used after being disposed」になる
/// （アニメーション完了はshowDialogのFuture解決より後）。Stateのdispose()
/// はウィジェットが実際にツリーから外れるタイミング（アニメーション完了後）
/// まで呼ばれないため、ここへ持たせることでこの競合を避けられる。
class _NumberInputDialog extends StatefulWidget {
  final String? title;
  final String? unit;
  final num initialValue;
  final bool isInt;
  final bool signed;

  const _NumberInputDialog({
    required this.title,
    required this.unit,
    required this.initialValue,
    required this.isInt,
    required this.signed,
    required this.min,
    required this.max,
  });

  final num min;
  final num max;

  @override
  State<_NumberInputDialog> createState() => _NumberInputDialogState();
}

class _NumberInputDialogState extends State<_NumberInputDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.isInt
          ? widget.initialValue.round().toString()
          : _trimZeros(widget.initialValue.toDouble()),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // 打った文字のうち、範囲の中の有限の数だけを受け付ける（「NaN」
  // 「Infinity」も数として読めるので、そのまま渡すと太さが数でなくなった）。
  // 全角の数字・記号は半角へ寄せる。
  num? _parse(String s) {
    var text = s.trim().replaceAllMapped(
      RegExp('[０-９．－，]'),
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xFEE0),
    );
    // 小数点をコンマで書く言語（フランス語・スペイン語）の「0,5」も読む。
    if (!widget.isInt) text = text.replaceAll(',', '.');
    final value = widget.isInt ? int.tryParse(text) : double.tryParse(text);
    if (value == null || !value.isFinite) return null;
    if (value < widget.min || value > widget.max) return null;
    return value;
  }

  String? _error;

  /// 範囲の中の数なら閉じて返す。そうでなければ開いたまま範囲を知らせる
  /// （以前は黙って閉じる・黙って範囲へ丸めていた）。
  void _submit(String text) {
    final value = _parse(text);
    if (value == null) {
      setState(() => _error = _rangeText());
      return;
    }
    Navigator.pop(context, value);
  }

  String _format(num v) =>
      widget.isInt ? v.round().toString() : _trimZeros(v.toDouble());

  String _rangeText() => AppLocalizations.of(
    context,
  )!.numberInputRangeError(_format(widget.min), _format(widget.max));

  String _trimZeros(double v) {
    var s = v.toStringAsFixed(2);
    s = s.replaceFirst(RegExp(r'0+$'), '');
    s = s.replaceFirst(RegExp(r'\.$'), '');
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      insetPadding: typingDialogInsetPadding(context),
      title: widget.title != null ? Text(widget.title!) : null,
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.numberWithOptions(
          decimal: !widget.isInt,
          signed: widget.signed,
        ),
        decoration: InputDecoration(
          suffixText: widget.unit,
          helperText: _error == null ? _rangeText() : null,
          errorText: _error,
        ),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        // 確定できなかったときに欄からフォーカスが外れないように。
        onEditingComplete: () {},
        onSubmitted: _submit,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => _submit(_controller.text),
          child: Text(l10n.commonOk),
        ),
      ],
    );
  }
}

/// 範囲スライダー（開始と終了の2つのつまみ）の値。押すと開始と終了を打てる。
/// 打つ数は画面に出す数（スライダーの値＋[shownOffset]）。
/// 範囲のスライダーの［－］［＋］の間の値（「F3」）とペンの印。押すと開始と
/// 終了を打つダイアログが開く（[focusEnd]なら終了の欄から）。押せる所は高さ
/// [SteppedSlider.buttonExtent]で、隣の［－］［＋］と同じ高さ。
class EditableRangeValue extends StatelessWidget {
  const EditableRangeValue({
    super.key,
    required this.text,
    required this.values,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.startLabel,
    required this.endLabel,
    required this.orderError,
    this.title,
    this.style,
    this.shownOffset = 0,
    this.textKey,
    this.focusEnd = false,
    this.semanticsLabel,
  });

  /// 値の文（「F3」）。
  final String text;
  final RangeValues values;
  final double min;
  final double max;
  final ValueChanged<RangeValues> onChanged;

  /// 開始・終了の欄の名前。
  final String startLabel;
  final String endLabel;

  /// 終了が開始より前のときの文。
  final String orderError;
  final String? title;
  final TextStyle? style;

  /// 画面に出す数とスライダーの値の差（0から数えるコマを1から出すなら1）。
  final int shownOffset;

  /// 値の文（[Text]）に付けるキー。
  final Key? textKey;

  /// 開いたダイアログで終了の欄から打つ。
  final bool focusEnd;

  /// 読み上げる名前（「開始 F3」）。
  final String? semanticsLabel;

  /// ペンの印の大きさ。
  static const double pencilSize = 14;

  /// 値の文の右にペンの印を置くのに要る幅（文との間を含む）。
  static const double pencilRoom = 3 + pencilSize;

  Future<void> _open(BuildContext context) async {
    final result = await showDialog<RangeValues>(
      context: context,
      builder: (_) => _RangeInputDialog(
        title: title,
        startLabel: startLabel,
        endLabel: endLabel,
        orderError: orderError,
        initial: values,
        min: min,
        max: max,
        shownOffset: shownOffset,
        focusEnd: focusEnd,
      ),
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final ink = style?.color ?? DefaultTextStyle.of(context).style.color;
    return Semantics(
      button: true,
      label: semanticsLabel,
      excludeSemantics: semanticsLabel != null,
      // 押した色はこの値の所だけに描く（パネルの面へはみ出さない）。
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _open(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: SteppedSlider.buttonExtent,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    text,
                    key: textKey,
                    style: style,
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
                const SizedBox(width: 3),
                Icon(
                  Icons.edit,
                  size: pencilSize,
                  color: ink?.withValues(alpha: 0.75),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RangeInputDialog extends StatefulWidget {
  const _RangeInputDialog({
    required this.title,
    required this.startLabel,
    required this.endLabel,
    required this.orderError,
    required this.initial,
    required this.min,
    required this.max,
    required this.shownOffset,
    this.focusEnd = false,
  });

  final String? title;
  final String startLabel;
  final String endLabel;
  final String orderError;
  final RangeValues initial;
  final double min;
  final double max;
  final int shownOffset;
  final bool focusEnd;

  @override
  State<_RangeInputDialog> createState() => _RangeInputDialogState();
}

class _RangeInputDialogState extends State<_RangeInputDialog> {
  late final TextEditingController _start;
  late final TextEditingController _end;
  final FocusNode _endFocus = FocusNode();
  String? _startError;
  String? _endError;

  int get _lowest => widget.min.round() + widget.shownOffset;
  int get _highest => widget.max.round() + widget.shownOffset;

  @override
  void initState() {
    super.initState();
    _start = TextEditingController(
      text: '${widget.initial.start.round() + widget.shownOffset}',
    );
    _end = TextEditingController(
      text: '${widget.initial.end.round() + widget.shownOffset}',
    );
  }

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    _endFocus.dispose();
    super.dispose();
  }

  int? _parse(String s) {
    final text = s.trim().replaceAllMapped(
      RegExp('[０-９－]'),
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xFEE0),
    );
    final value = int.tryParse(text);
    if (value == null || value < _lowest || value > _highest) return null;
    return value;
  }

  String _rangeText() => AppLocalizations.of(
    context,
  )!.numberInputRangeError('$_lowest', '$_highest');

  void _submit() {
    final start = _parse(_start.text);
    final end = _parse(_end.text);
    setState(() {
      _startError = start == null ? _rangeText() : null;
      _endError = end == null
          ? _rangeText()
          : start != null && end < start
          ? widget.orderError
          : null;
    });
    if (start == null || end == null || end < start) return;
    Navigator.pop(
      context,
      RangeValues(
        (start - widget.shownOffset).toDouble(),
        (end - widget.shownOffset).toDouble(),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String? error, {
    FocusNode? focusNode,
    bool autofocus = false,
    bool last = false,
  }) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      decoration: InputDecoration(labelText: label, errorText: error),
      onChanged: (_) {
        if (_startError != null || _endError != null) {
          setState(() => _startError = _endError = null);
        }
      },
      // 確定できなかったときに欄からフォーカスが外れないように。
      onEditingComplete: () {},
      onSubmitted: (_) => last ? _submit() : _endFocus.requestFocus(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      insetPadding: typingDialogInsetPadding(context),
      title: widget.title != null ? Text(widget.title!) : null,
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(
              _start,
              widget.startLabel,
              _startError,
              autofocus: !widget.focusEnd,
            ),
            const SizedBox(height: 12),
            _field(
              _end,
              widget.endLabel,
              _endError,
              focusNode: _endFocus,
              autofocus: widget.focusEnd,
              last: true,
            ),
            if (_startError == null && _endError == null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _rangeText(),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.commonOk)),
      ],
    );
  }
}
