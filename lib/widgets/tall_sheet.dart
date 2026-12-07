import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../config/font_fallback.dart';
import '../l10n/app_localizations.dart';
import 'drag_handle_bar.dart';
import 'fit_or_hide_title.dart';
import 'list_ink_clip.dart';

/// 縦に長い一覧（項目の多いメニュー・設定の並び）を、下から出るシート
/// （[TallSheet]）で開く。[builder]の中身（`Column(mainAxisSize: min)`など、
/// スクロールしない並び）はシートがスクロールの中に置く。
///
/// `showModalBottomSheet(isScrollControlled: true)`の中身を`SafeArea`で
/// 包むだけでは、シートの道は上の余白を外してから中身を作るので、中身の
/// `SafeArea`は通知の帯（ステータスバー）を知らず、項目が多いとシートが画面の
/// 上まで伸びて、最初の見出しが時計・通知の印の下に描かれた（キャンバスの
/// 「設定/編集」）。ここでは道に`useSafeArea`を渡し、シートを通知の帯・画面の
/// 切り欠きの下に出す。
Future<T?> showTallSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String? title,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  // シートを動かすのは見出しのつまみ（大きさを変える）と、一覧の一番上から
  // さらに下へ引く操作（閉じる）だけ。シートの面のどこからでも滑らせて
  // 閉じる既定のドラッグは、この2つと取り合うので使わない。
  enableDrag: false,
  builder: (sheetContext) =>
      TallSheet(title: title, child: builder(sheetContext)),
);

/// [showTallSheet]のシートの中身。
///
/// * 見出しの行（高さ48px）：真ん中に題（入らなければ出さない）とつまみ、
///   右端に閉じる（×、押せる所48×48）。浮かぶ窓の見出し
///   （`FloatingWindowHeader`）と同じ並び。
/// * 見出しの行を上下にドラッグすると、シートの高さが変わる（上は通知の帯の
///   少し下まで）。[closeShare]より低い所で離す・下へはじくと閉じる。
/// * 一覧を一番上まで送った後、さらに下へ引くとシートの上の縁が指に付いて
///   下がり、[pullToClose]以上引いて離すと閉じる（一番上から引き始めた指は
///   下へはじいても閉じる。引き足りなければ元の高さへ戻る）。一覧の中の普通の
///   スクロールはそのまま。
/// * 開いたときの高さは、通知の帯の下の高さの[initialShare]。中身が低ければ
///   中身の高さ。
/// * 行を押したときの色はスクロールの中に限る（[ListInkClip]）。下の
///   ナビゲーションバーの分は空ける。
class TallSheet extends StatefulWidget {
  const TallSheet({super.key, required this.child, this.title});

  /// スクロールの中に置く中身。
  final Widget child;

  /// 見出しの行の題（null：題を出さない）。
  final String? title;

  /// 見出しの真ん中（ドラッグで高さを変える所）。
  static const handleKey = ValueKey('tallSheetHandle');

  /// 閉じるボタン。
  static const closeKey = ValueKey('tallSheetClose');

  /// 開いたときの高さ：通知の帯の下の高さに対する割合。
  static const double initialShare = 0.75;

  /// つまみをこの割合の高さより低い所で離すと閉じる。
  static const double closeShare = 0.25;

  /// 一番高くしたときに、シートの上と通知の帯の間に空ける高さ。
  static const double topGap = 8;

  /// 一覧の一番上からこれ以上引いて離すと閉じる。
  static const double pullToClose = 72;

  /// 下へはじいたとみなす速さ（BottomSheetの閉じる速さと同じ）。
  static const double flingVelocity = 700;

  /// 見出しの行の高さ（閉じるボタンの押せる所と同じ）。
  static const double headerHeight = 48;

  @override
  State<TallSheet> createState() => _TallSheetState();
}

class _TallSheetState extends State<TallSheet>
    with SingleTickerProviderStateMixin {
  late final _PullToCloseController _scroll = _PullToCloseController(this);
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  )..addListener(_onSettle);
  final _bodyKey = GlobalKey();
  final _headerKey = GlobalKey();

  /// つまみで決めた高さ（null：開いたときの高さ）。
  double? _height;

  /// つまみをドラッグしている間、指に付いていく高さ（低い方へは見える高さより
  /// 下まで数え、離した所で閉じるかを決める）。
  double? _dragHeight;

  /// つまみをこの高さより低い所で離すと閉じる。
  double _least = 0;

  /// 一覧の一番上から下へ引いている長さ。
  double _pull = 0;

  /// 指で引いている間（離したときに閉じるか戻すかを決める）。
  bool _pulling = false;

  /// 今のドラッグを一覧の一番上から始めたか（途中から一番上へ戻ってきた
  /// 指は、はじいただけでは閉じない。一番上へ急いで戻っただけのことがある）。
  bool _dragBeganAtTop = false;
  double _settleFrom = 0;

  /// 見出しの行と下の余白の高さ（これより低くは描かない）。
  double? _floor;

  /// 通知の帯の下の高さ（最後に並べたとき）。
  double _room = 0;
  bool _closing = false;

  @override
  void dispose() {
    _settle.dispose();
    _scroll.dispose();
    super.dispose();
  }

  double get _tallest => math.max(0.0, _room - TallSheet.topGap);

  /// 今見えているシートの高さ。
  double? _shownHeight() {
    final box = _bodyKey.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size.height : null;
  }

  double _measureFloor() {
    final header = _headerKey.currentContext?.findRenderObject();
    final headerHeight = header is RenderBox && header.hasSize
        ? header.size.height
        : TallSheet.headerHeight;
    return headerHeight + MediaQuery.paddingOf(context).bottom;
  }

  void _close() {
    if (_closing || !mounted) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  void _resizeStart(DragStartDetails details) {
    if (_closing) return;
    _settle.stop();
    final shown = _shownHeight() ?? _room * TallSheet.initialShare;
    setState(() {
      _pull = 0;
      _pulling = false;
      _dragHeight = shown;
      _floor = _measureFloor();
      _least = math.min(_room * TallSheet.closeShare, shown);
    });
  }

  void _resizeUpdate(DragUpdateDetails details) {
    final height = _dragHeight;
    if (height == null || _closing) return;
    // 中身が低くて求めた高さまで伸びていないときは、見えている高さから
    // 動かす（伸びない分を下りるときに指と離れないように）。
    final shown = _shownHeight();
    final from = shown != null && shown < height ? shown : height;
    setState(
      () => _dragHeight = (from - details.delta.dy).clamp(0.0, _tallest),
    );
  }

  void _resizeEnd(DragEndDetails details) {
    final height = _dragHeight;
    if (height == null) return;
    final downward = details.primaryVelocity ?? 0;
    if (height < _least || downward >= TallSheet.flingVelocity) {
      _close();
      return;
    }
    setState(() {
      _height = math.min(height, _tallest);
      _dragHeight = null;
    });
  }

  void _resizeCancel() {
    if (_dragHeight == null) return;
    setState(() => _dragHeight = null);
  }

  /// 一覧の一番上から指が[delta]（下が正）動いた。一覧がスクロールする分を
  /// 返す（引いていた分を戻し切って、さらに上へ動いたとき）。
  double _addPull(double delta) {
    if (_closing) return 0;
    if (_settle.isAnimating) _settle.stop();
    if (_pull <= 0) {
      if (delta <= 0) return delta;
      // 引き始め：シートの上の縁を、今見えている所から指に付けて下ろす。
      _height = _shownHeight() ?? _height;
      _floor = _measureFloor();
    }
    final pull = _pull + delta;
    if (pull <= 0) {
      setState(() {
        _pull = 0;
        _pulling = false;
      });
      return pull;
    }
    setState(() {
      _pull = pull;
      _pulling = true;
    });
    return 0;
  }

  /// 引いていた指を離した（[downward]は下向きの速さ）。
  void _releasePull(double downward) {
    _pulling = false;
    if (_pull <= 0) return;
    if (_pull >= TallSheet.pullToClose ||
        (_dragBeganAtTop &&
            _pull >= 16 &&
            downward >= TallSheet.flingVelocity)) {
      _close();
      return;
    }
    _settleFrom = _pull;
    _settle.forward(from: 0);
  }

  void _onSettle() {
    setState(
      () => _pull = _settleFrom * (1 - Curves.easeOut.transform(_settle.value)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, constraints) {
        _room = constraints.maxHeight;
        final tallest = _tallest;
        final floor = math.min(
          _floor ?? TallSheet.headerHeight + bottomPadding,
          tallest,
        );
        final wanted =
            (_dragHeight ?? _height ?? _room * TallSheet.initialShare) - _pull;
        return ConstrainedBox(
          key: _bodyKey,
          constraints: BoxConstraints(maxHeight: wanted.clamp(floor, tallest)),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context),
                Flexible(
                  child: SingleChildScrollView(
                    controller: _scroll,
                    // 中身が低くてスクロールしないときも、上から引いて閉じる。
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: widget.child,
                  ).clipListInk(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final title = widget.title;
    return GestureDetector(
      key: _headerKey,
      behavior: HitTestBehavior.opaque,
      // 押した所から指に付いていく。
      dragStartBehavior: DragStartBehavior.down,
      onVerticalDragStart: _resizeStart,
      onVerticalDragUpdate: _resizeUpdate,
      onVerticalDragEnd: _resizeEnd,
      onVerticalDragCancel: _resizeCancel,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: TallSheet.headerHeight),
        child: Row(
          children: [
            // 閉じるボタンと同じ幅を左にも空け、題とつまみをシートの真ん中に置く。
            const SizedBox(width: TallSheet.headerHeight),
            Expanded(
              child: MouseRegion(
                key: TallSheet.handleKey,
                cursor: SystemMouseCursors.resizeUpDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (title != null) ...[
                      // 入らない題は出さない（省略記号で切らない）。
                      DefaultTextStyle.merge(
                        textAlign: TextAlign.center,
                        style: localizedHeadingStyle(
                          context,
                          TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface,
                          ),
                        ),
                        child: FitOrHideTitle(title),
                      ),
                      const SizedBox(height: 2),
                      const Center(
                        child: SizedBox(
                          width: DragHandleBar.barWidth,
                          height: 6,
                          child: DragHandleBar(gap: 1),
                        ),
                      ),
                    ] else
                      const DragHandleBar(gap: DragHandleBar.resizeGap),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: TallSheet.headerHeight,
              height: TallSheet.headerHeight,
              child: IconButton(
                key: TallSheet.closeKey,
                tooltip: l10n.commonClose,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: TallSheet.headerHeight,
                  height: TallSheet.headerHeight,
                ),
                icon: const Icon(Icons.close, size: 18),
                onPressed: _close,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 一覧の一番上から下へ引く指を、スクロールではなくシートへ渡す。
class _PullToCloseController extends ScrollController {
  _PullToCloseController(this._sheet);

  final _TallSheetState _sheet;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _PullToClosePosition(
    physics: physics,
    context: context,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    oldPosition: oldPosition,
    debugLabel: debugLabel,
    sheet: _sheet,
  );
}

class _PullToClosePosition extends ScrollPositionWithSingleContext {
  _PullToClosePosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
    required this.sheet,
  });

  final _TallSheetState sheet;

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    sheet._dragBeganAtTop = pixels <= minScrollExtent;
    return super.drag(details, dragCancelCallback);
  }

  @override
  void applyUserOffset(double delta) {
    // delta > 0：指が下へ動いた（一覧は上の方へ戻る）。
    if (sheet._pull > 0 || (delta > 0 && pixels <= minScrollExtent)) {
      final rest = sheet._addPull(delta);
      if (rest != 0) super.applyUserOffset(rest);
      return;
    }
    super.applyUserOffset(delta);
  }

  @override
  void goBallistic(double velocity) {
    if (sheet._pulling) {
      // 指を離した（velocityは一覧の進む向きの速さなので、下向きは負）。
      sheet._releasePull(-velocity);
      super.goBallistic(0);
      return;
    }
    super.goBallistic(velocity);
  }
}
