import 'dart:async';

import 'package:flutter/material.dart';

import '../services/review_prompt_service.dart';

/// 作品広場（広場の一覧・作品の詳細・縦画面モード）を見ている時間を
/// 数え、[ReviewPromptService.recordPlazaViewing] へ渡す。
///
/// 数えるのは、この画面が最前面にありアプリが前面にある間だけ。
/// 上に別の画面やダイアログが開いている間、アプリが背面にある間は
/// 数えない。画面を閉じるときと背面へ移るときは、そこまでの端数を
/// 記録してから止めるので、短い訪問も累計に残る。
///
/// 広場の画面が重なっているとき（詳細の上に縦画面モード等）は最前面
/// の1つだけが数えるので、二重にたまらない。
class PlazaReviewViewingTracker extends StatefulWidget {
  const PlazaReviewViewingTracker({
    super.key,
    required this.child,
    this.service,
    this.tickInterval = const Duration(seconds: 10),
    this.now,
  });

  final Widget child;

  /// テスト用の差し替え。省略時は [ReviewPromptService.instance]。
  final ReviewPromptService? service;

  /// 累計へ渡す間隔。依頼はこの間隔の切れ目で起きる。
  final Duration tickInterval;

  /// テスト用の時計。省略時は [DateTime.now]。
  final DateTime Function()? now;

  @override
  State<PlazaReviewViewingTracker> createState() =>
      _PlazaReviewViewingTrackerState();
}

class _PlazaReviewViewingTrackerState extends State<PlazaReviewViewingTracker>
    with WidgetsBindingObserver {
  Timer? _timer;
  DateTime? _countingSince;
  bool _inForeground = true;

  /// 自分の経路。閉じるとき（dispose）は context から辿れないため、
  /// 表示中に覚えておく。
  ModalRoute<dynamic>? _route;

  ReviewPromptService get _service =>
      widget.service ?? ReviewPromptService.instance;

  DateTime _now() => (widget.now ?? DateTime.now)();

  bool get _isCurrentRoute => _route?.isCurrent ?? true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _countingSince = _now();
    _timer = Timer.periodic(widget.tickInterval, (_) => _flush());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _inForeground = true;
      _countingSince = _now();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      // 背面へ移る直前までの分を記録する。以後は前面に戻るまで数えない。
      _flush();
      _inForeground = false;
      _countingSince = null;
    }
  }

  /// 前回から今までのうち、数えてよい分だけを記録する。
  void _flush() {
    final since = _countingSince;
    final now = _now();
    _countingSince = _inForeground ? now : null;
    if (since == null || !_inForeground || !_isCurrentRoute) return;
    final elapsed = now.difference(since);
    if (elapsed <= Duration.zero) return;
    unawaited(_service.recordPlazaViewing(elapsed));
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    // 閉じる直前までの端数も累計に残す。
    _flush();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
