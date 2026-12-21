import 'dart:async';
import 'dart:collection';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'keep_together_text.dart';

/// Shows an action label when its long press also opens a menu or dialog.
void showIconActionDescription(BuildContext context, String label) {
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      // 220pxの幅で折れるので、語の途中・小さいかなで行を変えない
      // （「ペン（長押しでサブツ / ール）」と折れた）。
      content: wordsText(context, label, textAlign: TextAlign.center),
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
      width: 220,
    ),
  );
}

/// 自分が出した知らせ（[SnackBar.key]で見分ける）を、同じキーの前の知らせと
/// 置き換えて出す。
///
/// 出ている知らせは新しい知らせへすぐ入れ替わる（[AppToastMessenger]）ので、
/// 前の知らせを`hideCurrentSnackBar`で閉じる必要はない（閉じると、そのとき
/// 出ている他の機能の知らせの閉じた理由まで変える）。同じキーの前の知らせを
/// 取り下げてから出すので、待っている間に同じキーの知らせが重ならない。
void showOwnSnackBar(BuildContext context, SnackBar snackBar) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final key = snackBar.key;
  if (messenger is AppToastMessengerState && key != null) {
    messenger.withdrawSnackBars((shown) => shown.key == key);
  }
  messenger.showSnackBar(snackBar);
}

/// 画面下の知らせ（トースト＝SnackBar）が、初めて描かれてから消え切るまでの
/// 上限（出てくる途中で描画が止まっていた間は数えない）。
const Duration kToastMaxLifetime = Duration(seconds: 5);

/// 出てくるのにかかる時間（SnackBarの既定のまま）。
const Duration kToastEntrance = Duration(milliseconds: 250);

/// 出てくるときに少しずつ濃くなる時間（[kToastEntrance]のうち）。
///
/// Flutterの既定は250msのうち約50msで不透明度が0から1へ上がるので
/// 「突然出る」と見える（所有者の指摘、2026-12-14）。残りの50msは
/// 高さが伸び切る時間として残し、不透明度はこの時間かけて上げる
/// （[_ToastAnimation.entranceOpacity]）。
const Duration kToastFadeIn = Duration(milliseconds: 200);

/// 消えるときに少しずつ薄くなる時間。
///
/// 60Hzで24フレーム、1フレームに約4%ずつ薄くなる。Flutterの既定は
/// 250msのうち約50msで消えるので「突然消える」と見え、これより長いと
/// 5秒の中で読める時間を削り、次の知らせも待たせる。
const Duration kToastFadeOut = Duration(milliseconds: 400);

/// 新しい知らせへ入れ替えるときに、前の知らせが薄くなる時間（新しい知らせを
/// 待たせる時間を、素のメッセンジャーの入れ替えの250msに近づける）。
const Duration kToastFadeOutWhenReplaced = Duration(milliseconds: 300);

/// 出切ったまま見せておく時間の上限。出てくる250ms＋この時間＋薄くなる
/// 400msに、タイマーと描画のずれの分を足して[kToastMaxLifetime]に収まる。
const Duration kToastLongestShown = Duration(milliseconds: 4250);

/// 知らせに触れて（マウスを載せて・押さえて・キーボードのフォーカスを
/// 入れて）いた後、離してから消えるまでの最短の時間（所有者の判断、
/// 2026-11-22「触れている間は消さない」）。残りの時間がこれより長ければ
/// 残りの時間。
const Duration kToastResumeAfterHold = Duration(seconds: 1);

/// [AppToastMessenger]が出した知らせの中身（[SnackBar.content]を、触れて
/// いるかを確かめる部品で包んだもの）から、元の中身を取り出す。
@visibleForTesting
Widget toastContentOf(SnackBar snackBar) {
  final content = snackBar.content;
  return content is _ToastProbe ? content.child : content;
}

/// アプリの知らせ（SnackBar）を1か所で受ける[ScaffoldMessenger]。
///
/// `MaterialApp.builder`の中で、画面（Navigator）を包む位置に置く。画面・
/// ダイアログ・シートの`ScaffoldMessenger.of(context)`も、[key]に渡した
/// グローバルキーも、awaitの前に取っておいたメッセンジャーも、すべてこれを
/// 指すので、呼び出し側が何も書かなくても次の決まりで動く。
///
/// * 新しい知らせはすぐ出す（所有者の判断、2026-12-02「お知らせとかトースト
///   は前のものを消えるまで待たないで最新のやつ表示しちゃっていいですよ。」）。
///   出ている知らせは[kToastFadeOutWhenReplaced]かけて薄くして下げ（閉じた
///   理由はhide。まだ見えていなければその場で下げる）、その後に新しい知らせが
///   出てくる。順番を待っていた古い知らせは出さずに下げる（閉じた理由は
///   remove）。素のメッセンジャーのように前の知らせの時間が切れるまで待た
///   せない（ホームでコピーした直後にゴミ箱へ移すと、「元に戻す」が4〜5秒
///   遅れて出ていた）。
/// * ただし出ている知らせを指・ペン・マウスで押さえている間と、キーボードの
///   フォーカスが知らせの中（「元に戻す」等）にある間は、指の下で入れ替え
///   ない。離した・フォーカスが出たらすぐ入れ替える（その間に来た知らせの
///   うち、最後のものだけを出す）。押していた「元に戻す」が押されたなら、
///   その知らせは「押された」理由で閉じる。マウスを載せているだけなら待た
///   ない。入れ替えで薄くなっている途中に押さえる・フォーカスを入れると、
///   元の濃さに戻して離すまで待つ。
/// * 初めて描かれてから[kToastMaxLifetime]以内に自分で消える。ただし、
///   マウスを載せている・指やペンで押さえている・キーボードのフォーカスが
///   知らせの中にある間は時間を数えず、時間切れで薄くなり始めていても元の
///   濃さに戻す（所有者の判断、2026-11-22）。離したら残りの時間（短くても
///   [kToastResumeAfterHold]）で消える。操作ボタンがあっても
///   （[SnackBar.persist]の既定は「操作ボタンがあれば消えない」）、長い
///   [SnackBar.duration]・`persist: true`を渡しても同じ。短い指定はその
///   まま。時間は出切ったときから数えるので、出てくる前・出てくる途中に
///   アプリが裏へ回ったり描画が止まったりしても、見ないうちには消えない
///   （戻って出切ってから数える）。
/// * 出てくるときは[kToastFadeIn]かけて少しずつ濃くなる（突然出ない）。
/// * 消えるときは[kToastFadeOut]（新しい知らせへの入れ替えは
///   [kToastFadeOutWhenReplaced]）かけて少しずつ薄くなる（時間切れ・操作
///   ボタン・`hideCurrentSnackBar`・`removeCurrentSnackBar`・
///   `clearSnackBars`・入れ替え）。スワイプで払ったときは、指の動きで画面の
///   外へ出ているのでその場で消える。
/// * [withdrawSnackBars]で、自分が出した知らせだけを取り下げられる（出て
///   いるものは薄くして閉じ、順番を待っているものは出さずに下げる）。
///   入れ替える先の知らせを出る前に取り下げたら、入れ替えで薄くなっていた
///   知らせは元の濃さへ戻す。
///   `clearSnackBars`で下げた知らせも、取り下げた知らせも、入れ替えで出さず
///   に下げた知らせも、`closed`は必ず終わる（素の`clearSnackBars`は、下げた
///   知らせの`closed`を終わらせない）。
/// * 「動きを減らす」設定ではアニメーションなしで消える（入れ替えもその場
///   で）。読み上げ・スイッチ操作（accessibleNavigation）でもアニメーション
///   なしで、Flutterが残す知らせ（操作ボタン付きで`persist`を指定していない
///   もの）だけは、押す・閉じる・次の知らせが来るまで残す（ボタンへたどり
///   着くのに時間がかかるため。5秒を超えるのはこのときだけ）。
///   `persist: false`を付けた知らせは、素のメッセンジャーと同じく時間で
///   消える。
///
/// 文・書体・色・位置・操作ボタン・読み上げは、素の[ScaffoldMessenger]の
/// まま。
class AppToastMessenger extends ScaffoldMessenger {
  const AppToastMessenger({super.key, required super.child});

  @override
  ScaffoldMessengerState createState() => AppToastMessengerState();
}

class AppToastMessengerState extends ScaffoldMessengerState {
  /// 消えるときの不透明度（1.0＝出ている、0.0＝消え切った）。消えるとき
  /// だけ動かす。
  late final AnimationController _exit;

  /// 基底クラスが出すときに使うアニメーション（[SnackBar.withAnimation]で
  /// 受け取る）。値が0で止まっている＝画面に知らせが無い。
  Animation<double>? _entrance;

  /// 基底クラスの待ち行列と同じ並び（先頭が出ている知らせ）。基底クラスの
  /// 待ち行列からは先頭しか下げられない（下げると`closed`が終わる）ので、
  /// 出さずに下げる知らせは[_Queued.dropped]の印を付けて残し、前の知らせを
  /// 下げた所でその場で下げる（[_removeNow]）。
  final Queue<_Queued> _toasts = Queue<_Queued>();

  /// 消えている途中の知らせの、消える理由。
  SnackBarClosedReason? _leaving;

  /// 消えている途中の知らせが、新しい知らせへの入れ替えで下がっている
  /// （押さえる・フォーカスを入れると元に戻す。アプリが閉じた知らせは
  /// 戻さない）。
  bool _yielding = false;

  /// 新しい知らせへの入れ替えを、次のマイクロタスクで行う予定がある
  /// （[_scheduleYield]）。
  bool _yieldScheduled = false;

  /// 読み上げの利用者のために、時間が来ても残しているか。
  bool _heldForAssistiveUse = false;

  /// 出ている知らせの期限を数えるタイマー（[_tick]ごとに[_remaining]を
  /// 減らす）。出切ったフレーム（出てくるアニメーションが終わったとき）から
  /// 数える。基底クラスのタイマーは出切った後のビルドで始まり、描画が飛ぶと
  /// その分だけ遅れる。初めて描かれたフレームから数えると、出てくる途中で
  /// アプリが裏へ回った・描画が止まったとき、見ないうちに期限が来て消えて
  /// いた。知らせに触れている間は止める（基底クラスのタイマーでは止め
  /// られないので、基底クラスの時間切れは使わない）。
  Timer? _deadline;

  /// 期限を数える刻み。
  static const Duration _tick = Duration(milliseconds: 50);

  /// 出ている知らせの期限までの残り。
  Duration _remaining = Duration.zero;

  /// 自分の期限で消しているところ（基底クラスの時間切れと見分ける）。
  bool _timingOut = false;

  /// マウス・ホバーしているペンの最後の位置（機器ごと）。
  final Map<int, Offset> _hoverPositions = <int, Offset>{};

  /// 知らせの上で押したままの指・ペン・マウス。
  final Set<int> _pressing = <int>{};

  /// 知らせに触れていて、期限を数えていないか。
  bool _held = false;

  /// 知らせを押さえている・フォーカスが中にあり、新しい知らせへ入れ替えない
  /// か（マウスを載せているだけなら入れ替える）。
  bool _blocking = false;

  /// 描かれている知らせの中身（どの知らせのものかは[_ToastProbeState.snackBar]）。
  final Set<_ToastProbeState> _probes = <_ToastProbeState>{};

  bool _assistiveUse = false;
  bool _noMotion = false;

  bool get _onScreen => _entrance != null && !_entrance!.isDismissed;

  @override
  void initState() {
    super.initState();
    _exit = AnimationController(vsync: this, value: 1.0)
      ..addStatusListener(_onExitStatus);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    FocusManager.instance.addListener(_updateHold);
  }

  @override
  Widget build(BuildContext context) {
    _assistiveUse = MediaQuery.accessibleNavigationOf(context);
    _noMotion = _assistiveUse || MediaQuery.disableAnimationsOf(context);
    if (_heldForAssistiveUse && !_assistiveUse) {
      // 読み上げをやめたら、残していた知らせも時間切れとして消す。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _heldForAssistiveUse && !_assistiveUse) {
          _heldForAssistiveUse = false;
          _timeOut();
        }
      });
    }
    return super.build(context);
  }

  /// 新しい知らせを出す。出ている知らせはすぐ入れ替え、順番を待っていた古い
  /// 知らせは出さずに下げる（[AppToastMessenger]）。
  ///
  /// [snackBarAnimationStyle]は使わない（基底クラスは、指定が前と違うと
  /// 出ている知らせのアニメーションごと作り直し、その知らせが消えなくなる）。
  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    final queued = _toasts.length;
    final ScaffoldFeatureController<SnackBar, SnackBarClosedReason> controller;
    try {
      controller = super.showSnackBar(_Toast.from(snackBar, this));
    } catch (_) {
      // 組み立ての最中に呼ばれた等で基底クラスが入れなかった知らせを、
      // こちらの並びからも外す。
      while (_toasts.length > queued) {
        _toasts.removeLast();
      }
      rethrow;
    }
    if (queued > 0) {
      // 出ている知らせと新しい知らせの間で待っていた知らせは出さない。
      for (final waiting in _toasts.skip(1).take(queued - 1)) {
        waiting.dropped = true;
      }
      _yieldToNewest();
    }
    // 先頭に出す知らせなら、期限は出切ってから数える（[_onEntranceStatus]）。
    return controller;
  }

  @override
  void hideCurrentSnackBar({
    SnackBarClosedReason reason = SnackBarClosedReason.hide,
  }) {
    // 時間切れは自分の期限（[_deadline]）だけで決める。基底クラスのタイマー
    // は、知らせに触れている間も止まらない。
    if (reason == SnackBarClosedReason.timeout && !_timingOut) return;
    if (_yielding && reason != SnackBarClosedReason.timeout) {
      // 入れ替えで薄くなっている途中に、アプリ・操作ボタンが閉じた。閉じた
      // 理由はそちらにし、押さえても戻さない。
      _yielding = false;
      if (_leaving != null) _leaving = reason;
    }
    _leave(reason);
  }

  /// アプリのコードからの「すぐ消す」も、薄くして消す。スワイプと読み上げの
  /// 「閉じる」は、その場で消す。
  @override
  void removeCurrentSnackBar({
    SnackBarClosedReason reason = SnackBarClosedReason.remove,
  }) {
    if (reason == SnackBarClosedReason.remove) {
      hideCurrentSnackBar(reason: reason);
    } else if (_onScreen) {
      _removeNow(reason);
    }
  }

  /// 出ている知らせを薄くして閉じ、待っている知らせは出さずに下げる（閉じた
  /// 理由はremove）。素の`clearSnackBars`は待っている知らせを捨て、その
  /// `closed`を終わらせない。
  @override
  void clearSnackBars() {
    if (!_onScreen) return;
    for (final waiting in _toasts.skip(1)) {
      waiting.dropped = true;
    }
    hideCurrentSnackBar();
  }

  /// [test]に合う知らせを取り下げる。出ている（出てくる途中も）ものは
  /// [hideCurrentSnackBar]と同じく薄くして閉じ、順番を待っているものは出さずに
  /// 下げる（閉じた理由はremove）。合わない知らせには触れない。
  ///
  /// [ScaffoldFeatureController.close]は出ている知らせにしか使えず、
  /// `hideCurrentSnackBar`・`clearSnackBars`は他の機能の知らせまで閉じる。
  /// 自分が出した知らせだけを閉じたいときに使う（[test]は[SnackBar.key]等で
  /// 見分ける）。
  void withdrawSnackBars(bool Function(SnackBar snackBar) test) {
    // 先に印を付ける（出ている知らせがその場で消えると、次の知らせが
    // 出始めるので）。
    for (final waiting in _toasts.skip(1)) {
      if (test(waiting.toast)) waiting.dropped = true;
    }
    if (_toasts.isEmpty) return;
    if (test(_toasts.first.toast)) {
      hideCurrentSnackBar();
    } else if (_yielding && !_othersWaiting) {
      // 入れ替える先の知らせが、出る前に取り下げられた。出ている知らせは
      // 下げずに元の濃さへ戻す（両方とも消えないように）。
      _comeBack();
      if (_deadline == null && !_held && (_entrance?.isCompleted ?? false)) {
        if (_remaining < kToastResumeAfterHold) {
          _remaining = kToastResumeAfterHold;
        }
        _countDown();
      }
    }
  }

  /// 薄くなり始めた知らせを、薄くなった分だけかけて元の濃さへ戻す。
  void _comeBack() {
    _leaving = null;
    _yielding = false;
    if (_noMotion) {
      _exit.value = 1.0;
    } else {
      _exit.animateTo(1.0, duration: kToastFadeOut * (1.0 - _exit.value));
    }
  }

  /// 出ている知らせの後に出す知らせがあるか（出さずに下げる知らせは
  /// 数えない）。
  bool get _othersWaiting => _toasts.skip(1).any((waiting) => !waiting.dropped);

  /// 待っている新しい知らせがあれば、出ている知らせを下げて入れ替える。
  /// 押さえている・フォーカスが中にある間は待つ（離したときに
  /// [_updateHold]がもう一度呼ぶ）。
  void _yieldToNewest() {
    if (!mounted || !_onScreen || !_othersWaiting) return;
    if (_leaving != null) {
      // もう薄くなっている：入れ替えの速さに急がせる。
      if (_exit.isAnimating) _startExit();
      return;
    }
    if (_blocking) return;
    _leave(SnackBarClosedReason.hide);
    if (_leaving != null) _yielding = true;
  }

  /// 押さえていた指を離した・フォーカスが出たときに、[_yieldToNewest]を
  /// 次のマイクロタスクで行う。同じ指で「元に戻す」を押したなら、その
  /// 押した処理（`hideCurrentSnackBar(reason: action)`）が先に動き、閉じた
  /// 理由が「押された」になる。
  void _scheduleYield() {
    if (_yieldScheduled) return;
    _yieldScheduled = true;
    scheduleMicrotask(() {
      _yieldScheduled = false;
      if (mounted && !_blocking) _yieldToNewest();
    });
  }

  /// 出ている知らせを[reason]で下げ始める（見えていればそこから薄くし、
  /// まだ見えていなければその場で下げる）。
  void _leave(SnackBarClosedReason reason) {
    if (!_onScreen) return;
    // もう薄くなっている。
    if (_leaving != null) return;
    if (reason == SnackBarClosedReason.timeout &&
        _assistiveUse &&
        !_othersWaiting &&
        _toasts.first.toast.keptForAssistiveUse) {
      _heldForAssistiveUse = true;
      return;
    }
    if (_noMotion) {
      _removeSoon(reason);
      return;
    }
    final entrance = _entrance!;
    final shown = _ToastAnimation.entranceOpacity(entrance.value);
    if (shown <= 0.0) {
      // まだ見えていない。
      _removeSoon(reason);
      return;
    }
    _leaving = reason;
    if (shown < 1.0) {
      // 出てくる途中。いま見えている濃さから薄くする（出切るのを待つと、
      // すぐ消すはずの知らせが一度はっきり見える）。
      _exit.value = shown;
      _startExit();
    } else if (entrance.isCompleted) {
      _startExit();
    }
    // 濃さは出切っていて高さだけ伸びている途中（100ms以内）は、伸び切って
    // から薄くする（[_onEntranceStatus]）。途中で薄くし始めると高さが跳ぶ。
  }

  /// 出ている知らせをその場で下げる。ただし部品を組み立てている最中（画面の
  /// 切り替えで、Navigatorの組み立ての中から呼ばれた画面の後ろの動きの
  /// 聞き手が知らせを取り下げる等）は、このフレームの終わりに下げる（組み
  /// 立て中のsetStateは例外になる。アニメーションの値を変えても、知らせの
  /// 中の部品が組み立て直しを求める）。
  void _removeSoon(SnackBarClosedReason reason) {
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      _removeNow(reason);
      return;
    }
    final toast = _toasts.first;
    _leaving = reason;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final leaving = _leaving;
      if (!mounted || leaving == null || _toasts.isEmpty) return;
      if (identical(_toasts.first, toast)) _removeNow(leaving);
    });
  }

  void _startExit() {
    final whole = _othersWaiting ? kToastFadeOutWhenReplaced : kToastFadeOut;
    _exit.animateBack(0.0, duration: whole * _exit.value);
  }

  void _onEntranceStatus(AnimationStatus status) {
    if (!status.isCompleted) return;
    if (_leaving != null) {
      if (!_exit.isAnimating) _startExit();
      return;
    }
    _armDeadline();
  }

  void _onExitStatus(AnimationStatus status) {
    final reason = _leaving;
    if (status.isDismissed && reason != null) _removeNow(reason);
  }

  void _removeNow(SnackBarClosedReason reason) {
    _leaving = null;
    _yielding = false;
    _heldForAssistiveUse = false;
    _exit.value = 1.0;
    // 消した知らせは、画面の切り替え（Hero）の途中で残っている絵も含めて、
    // 次の知らせの出てくる動きに引きずられて濃くならないようにする。
    if (_toasts.isNotEmpty) _toasts.removeFirst().animation.retire();
    // 基底クラスは、ここで待っていた次の知らせを出し始める。
    super.removeCurrentSnackBar(reason: reason);
    // 新しい知らせに追い越された・取り下げた・clearSnackBarsで下げた知らせ
    // は、見える前にその場で下げる（素のremoveCurrentSnackBarで入れ替えた
    // ときと同じく、閉じた理由はremove）。
    while (_toasts.isNotEmpty && _toasts.first.dropped) {
      _toasts.removeFirst().animation.retire();
      super.removeCurrentSnackBar();
    }
    // 次の知らせの期限は、それが出切ってから数える（[_onEntranceStatus]）。
    _deadline?.cancel();
    _deadline = null;
    _pressing.clear();
    _held = false;
    _blocking = false;
  }

  /// 出切った先頭の知らせの期限を数え始める（触れている間は数えない）。
  void _armDeadline() {
    _deadline?.cancel();
    _deadline = null;
    if (_toasts.isEmpty) return;
    _remaining = _toasts.first.toast.duration;
    _updateHold();
    if (!_held) _countDown();
  }

  /// [_remaining]を数え、0になったら時間切れとして消す。
  void _countDown() {
    _deadline?.cancel();
    _deadline = null;
    if (_toasts.isEmpty) return;
    final toast = _toasts.first;
    _deadline = Timer.periodic(_tick, (timer) {
      if (!mounted || _toasts.isEmpty || !identical(_toasts.first, toast)) {
        timer.cancel();
        return;
      }
      _remaining -= _tick;
      if (_remaining > Duration.zero) return;
      timer.cancel();
      _deadline = null;
      _timeOut();
    });
  }

  void _timeOut() {
    _timingOut = true;
    try {
      hideCurrentSnackBar(reason: SnackBarClosedReason.timeout);
    } finally {
      _timingOut = false;
    }
  }

  void _onPointer(PointerEvent event) {
    switch (event) {
      case PointerHoverEvent():
        _hoverPositions[event.device] = event.position;
      case PointerMoveEvent(kind: PointerDeviceKind.mouse):
        _hoverPositions[event.device] = event.position;
      case PointerRemovedEvent():
        _hoverPositions.remove(event.device);
      case PointerDownEvent():
        if (event.kind == PointerDeviceKind.mouse) {
          _hoverPositions[event.device] = event.position;
        }
        if (_toastRect()?.contains(event.position) ?? false) {
          _pressing.add(event.pointer);
        }
      case PointerUpEvent():
      case PointerCancelEvent():
        if (!_pressing.remove(event.pointer)) return;
      default:
        return;
    }
    if (_onScreen) _updateHold();
  }

  /// 出ている知らせの面（画面の座標）。描かれていなければnull。
  Rect? _toastRect() {
    if (_toasts.isEmpty || !_onScreen) return null;
    final current = _toasts.first.animation;
    for (final probe in _probes) {
      if (!identical(probe.snackBar?.animation, current)) continue;
      final rect = probe.surface();
      if (rect != null) return rect;
    }
    return null;
  }

  /// キーボードのフォーカスが出ている知らせの中（操作ボタン等）にあるか。
  bool get _focusInside {
    if (_toasts.isEmpty) return false;
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null || !focused.mounted) return false;
    final snackBar = focused.findAncestorWidgetOfExactType<SnackBar>();
    return identical(snackBar?.animation, _toasts.first.animation);
  }

  /// 知らせに触れているか（マウスが上にある・押さえている・フォーカスが
  /// 中にある）を確かめ、触れ始めたら期限を止め、離したら数え直す。押さえる・
  /// フォーカスを入れるのをやめたとき、新しい知らせが待っていれば入れ替える。
  void _updateHold() {
    if (!mounted) return;
    var blocking = false;
    var held = false;
    if (_onScreen && _toasts.isNotEmpty) {
      blocking = _pressing.isNotEmpty || _focusInside;
      if (blocking) {
        held = true;
      } else if (_hoverPositions.isNotEmpty) {
        final rect = _toastRect();
        held = rect != null && _hoverPositions.values.any(rect.contains);
      }
    }
    _blocking = blocking;
    if (!blocking && _leaving == null && _othersWaiting) {
      // 押さえていた知らせを離した・フォーカスが出た（離した指の「元に
      // 戻す」を先に動かす）。
      _scheduleYield();
    }
    if (held) {
      if (!_held) {
        _held = true;
        _deadline?.cancel();
        _deadline = null;
      }
      // 薄くなり始めていたら元の濃さに戻す：時間切れ（次の知らせが待って
      // いるときは、押さえている・フォーカスが中にあるときだけ）と、新しい
      // 知らせへの入れ替え（押さえている・フォーカスが中にあるときだけ）。
      // アプリ・操作ボタンが閉じた知らせは戻さない。
      final restore = blocking
          ? _leaving == SnackBarClosedReason.timeout || _yielding
          : _leaving == SnackBarClosedReason.timeout && !_othersWaiting;
      if (_leaving != null && restore && !_noMotion) {
        _remaining = Duration.zero;
        _comeBack();
      }
      return;
    }
    if (!_held) return;
    _held = false;
    // 離した。待っている知らせがあれば入れ替える（上）。出切っていて、
    // 消える途中でなければ数え直す（出切る前なら出切ったときに数え始める）。
    if (_othersWaiting) return;
    if (_leaving != null || !(_entrance?.isCompleted ?? false)) return;
    if (_remaining < kToastResumeAfterHold) {
      _remaining = kToastResumeAfterHold;
    }
    _countDown();
  }

  /// 基底クラスが[toast]を待ち行列へ入れる直前に呼ばれる。
  Animation<double> _enqueue(_Toast toast, Animation<double> entrance) {
    if (!identical(entrance, _entrance)) {
      _entrance?.removeStatusListener(_onEntranceStatus);
      _entrance = entrance..addStatusListener(_onEntranceStatus);
    }
    final animation = _ToastAnimation(entrance, _exit);
    _toasts.addLast(_Queued(toast, animation));
    return animation;
  }

  @override
  void dispose() {
    _deadline?.cancel();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    FocusManager.instance.removeListener(_updateHold);
    _entrance?.removeStatusListener(_onEntranceStatus);
    _exit.dispose();
    super.dispose();
  }
}

/// 決まり（時間で消える・出ている時間の上限）に合わせた[SnackBar]。
///
/// [SnackBar]の引数をすべて写す。Flutterが引数を足したら、ここにも足す
/// （`test/app_toast_messenger_test.dart`が引数の一覧を見張る）。
class _Toast extends SnackBar {
  const _Toast._(
    this._messenger, {
    super.key,
    required super.content,
    super.backgroundColor,
    super.elevation,
    super.margin,
    super.padding,
    super.width,
    super.shape,
    super.hitTestBehavior,
    super.behavior,
    super.action,
    super.actionOverflowThreshold,
    super.showCloseIcon,
    super.closeIconColor,
    required super.duration,
    super.onVisible,
    super.dismissDirection,
    required super.clipBehavior,
    required this.keptForAssistiveUse,
    required this.pcEligible,
    required this.sourceBehavior,
    required this.sourcePadding,
  }) : super(persist: false);

  factory _Toast.from(SnackBar source, AppToastMessengerState messenger) {
    // PC幅では画面幅いっぱいの帯にせず、右下の最大480pxの通知にする
    // （色はテーマ由来のまま。2026-12-21 Windows監査m4）。呼び出し側が
    // 幅・余白を指定した知らせはそのまま尊重する。余白は出す瞬間の画面幅で
    // 決めず、描くときに決める（[_ResponsiveToast]。出した後に窓を狭く
    // すると、左の余白が画面幅を越えて文が幅0に潰れた）。
    return _Toast._(
      messenger,
      keptForAssistiveUse: source.persist && source.action != null,
      pcEligible: source.width == null && source.margin == null,
      sourceBehavior: source.behavior,
      sourcePadding: source.padding,
      key: source.key,
      content: _ToastProbe(messenger: messenger, child: source.content),
      backgroundColor: source.backgroundColor,
      elevation: source.elevation,
      margin: source.margin,
      padding: source.padding,
      width: source.width,
      shape: source.shape,
      hitTestBehavior: source.hitTestBehavior,
      behavior: source.behavior,
      action: source.action,
      actionOverflowThreshold: source.actionOverflowThreshold,
      showCloseIcon: source.showCloseIcon,
      closeIconColor: source.closeIconColor,
      duration: source.duration > kToastLongestShown
          ? kToastLongestShown
          : source.duration,
      onVisible: source.onVisible,
      dismissDirection: source.dismissDirection,
      clipBehavior: source.clipBehavior,
    );
  }

  final AppToastMessengerState _messenger;

  /// 読み上げ・スイッチ操作の利用者には、時間が来ても残す知らせか。
  /// Flutterが残すもの（操作ボタン付きで`persist`を指定していない、または
  /// `persist: true`）だけ。`persist: false`を付けた知らせは時間で消える。
  final bool keptForAssistiveUse;

  /// PC幅で右下の通知にしてよいか（呼び出し側が幅・余白を指定していない）。
  final bool pcEligible;
  final SnackBarBehavior? sourceBehavior;
  final EdgeInsetsGeometry? sourcePadding;

  // 基底クラスが、出す前に自分のアニメーションを渡してくる。ツリーに入る
  // のは、ここで返る素のSnackBar（PC幅の形にできるものは
  // [_ResponsiveToast]で、描くときの画面幅で余白を決める）。
  @override
  SnackBar withAnimation(Animation<double> newAnimation, {Key? fallbackKey}) {
    final animation = _messenger._enqueue(this, newAnimation);
    if (!pcEligible) {
      return super.withAnimation(animation, fallbackKey: fallbackKey);
    }
    return _ResponsiveToast(
      key: key ?? fallbackKey,
      content: content,
      backgroundColor: backgroundColor,
      elevation: elevation,
      padding: padding,
      shape: shape,
      hitTestBehavior: hitTestBehavior,
      action: action,
      actionOverflowThreshold: actionOverflowThreshold,
      showCloseIcon: showCloseIcon,
      closeIconColor: closeIconColor,
      duration: duration,
      animation: animation,
      onVisible: onVisible,
      dismissDirection: dismissDirection,
      clipBehavior: clipBehavior,
      sourceBehavior: sourceBehavior,
      sourcePadding: sourcePadding,
    );
  }
}

/// PC幅では右下の最大480px、スマホ幅では呼び出し側のままの知らせ。
/// 画面幅は描くときに読むので、出ている間に窓の大きさが変わっても
/// 文が潰れたり帯のまま残ったりしない。
class _ResponsiveToast extends SnackBar {
  const _ResponsiveToast({
    super.key,
    required super.content,
    super.backgroundColor,
    super.elevation,
    super.padding,
    super.shape,
    super.hitTestBehavior,
    super.action,
    super.actionOverflowThreshold,
    super.showCloseIcon,
    super.closeIconColor,
    required super.duration,
    required super.animation,
    super.onVisible,
    super.dismissDirection,
    required super.clipBehavior,
    required this.sourceBehavior,
    required this.sourcePadding,
  }) : super(persist: false, behavior: sourceBehavior);

  final SnackBarBehavior? sourceBehavior;
  final EdgeInsetsGeometry? sourcePadding;

  // Scaffoldは置き場所（浮かぶボタンの上か下か）をbehaviorで決める。
  // 描くときの画面幅に合わせる（出す瞬間の幅で固定しない）。
  @override
  SnackBarBehavior? get behavior {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final width = view.physicalSize.width / view.devicePixelRatio;
    return width >= 1024 ? SnackBarBehavior.floating : sourceBehavior;
  }

  @override
  State<_ResponsiveToast> createState() => _ResponsiveToastState();
}

class _ResponsiveToastState extends State<_ResponsiveToast> {
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final pc = screenWidth >= 1024;
    final toastWidth = (screenWidth - 32).clamp(0.0, 480.0);
    return SnackBar(
      content: widget.content,
      backgroundColor: widget.backgroundColor,
      elevation: widget.elevation,
      margin: pc
          ? EdgeInsets.fromLTRB(screenWidth - toastWidth - 16, 0, 16, 16)
          : null,
      padding: pc
          ? (widget.sourcePadding ??
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10))
          : widget.sourcePadding,
      shape: widget.shape,
      hitTestBehavior: widget.hitTestBehavior,
      behavior: pc ? SnackBarBehavior.floating : widget.sourceBehavior,
      action: widget.action,
      actionOverflowThreshold: widget.actionOverflowThreshold,
      showCloseIcon: widget.showCloseIcon,
      closeIconColor: widget.closeIconColor,
      duration: widget.duration,
      persist: false,
      animation: widget.animation,
      onVisible: widget.onVisible,
      dismissDirection: widget.dismissDirection,
      clipBehavior: widget.clipBehavior,
    );
  }
}

/// SnackBarへ渡すアニメーション。出てくるときは[entranceOpacity]の
/// 不透明度で描かれる値を返し、消えるときは[_exit]の値どおりの不透明度で
/// 描かれる値を返す。
///
/// Material 3の浮かぶSnackBarは、アニメーションの値を
/// `Interval(0.4, 0.6, curve: Curves.easeInCirc)`へ通した不透明度で描かれ
/// （消えるときも同じ曲線を逆にたどるので、250msのうち約50msで消え、
/// その後100msは見えないまま残る）、状態が`reverse`の間は高さを変えない。
/// 消える間は、出したい不透明度になる値をその曲線から逆算して渡す。
/// 不透明度を描くのはSnackBar自身なので、画面の切り替えの途中（Hero）でも
/// 同じ濃さで描かれる。
class _ToastAnimation extends Animation<double>
    with
        AnimationLazyListenerMixin,
        AnimationLocalListenersMixin,
        AnimationLocalStatusListenersMixin {
  _ToastAnimation(this._entrance, this._exit);

  final Animation<double> _entrance;
  final Animation<double> _exit;
  AnimationStatus? _reported;

  /// 知らせが消し終わった（以後は見えないまま）。
  bool _retired = false;

  void retire() {
    if (_retired) return;
    _retired = true;
    _changed();
  }

  /// FlutterのSnackBar（Material 3・浮かぶ）が不透明度に使う曲線の写し。
  static const Curve drawnOpacity = Interval(
    0.4,
    0.6,
    curve: Curves.easeInCirc,
  );

  /// 出てくるアニメーションの進み具合（0.0〜1.0、[kToastEntrance]）に
  /// 対して見せたい不透明度。[kToastFadeIn]かけて少しずつ濃くなり、
  /// 残りは濃いまま高さが伸び切る。
  static double entranceOpacity(double progress) {
    final fadeIn = kToastFadeIn.inMilliseconds / kToastEntrance.inMilliseconds;
    if (progress >= fadeIn) return 1.0;
    if (progress <= 0.0) return 0.0;
    return Curves.easeInOut.transform(progress / fadeIn);
  }

  /// [drawnOpacity]で[opacity]の濃さに描かれるアニメーションの値。
  static double _valueForOpacity(double opacity) {
    // 単調に増える曲線なので、二分法で逆算する。
    var low = 0.4;
    var high = 0.6;
    for (var i = 0; i < 24; i++) {
      final middle = (low + high) / 2;
      if (drawnOpacity.transform(middle) < opacity) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return high;
  }

  bool get _leaving => _exit.value < 1.0 && !_entrance.isDismissed;

  @override
  AnimationStatus get status {
    if (_retired) return AnimationStatus.dismissed;
    return _leaving ? AnimationStatus.reverse : _entrance.status;
  }

  @override
  double get value {
    if (_retired) return 0.0;
    if (_leaving) return _valueForOpacity(_exit.value);
    final progress = _entrance.value;
    if (progress <= 0.0 || progress >= 1.0) return progress;
    final fadeIn = kToastFadeIn.inMilliseconds / kToastEntrance.inMilliseconds;
    if (progress < fadeIn) {
      // 薄いうちは、不透明度が[entranceOpacity]どおりになる値を渡す
      // （素の値のままだと、約50msで一気に濃くなる）。
      return _valueForOpacity(entranceOpacity(progress));
    }
    // 濃くなり切った後は、高さが伸び切るまで値を1.0へ進める
    // （不透明度は0.6以上で1.0のまま）。
    return 0.6 + 0.4 * (progress - fadeIn) / (1.0 - fadeIn);
  }

  void _changed() {
    _statusChanged(status);
    notifyListeners();
  }

  void _statusChanged(AnimationStatus _) {
    final now = status;
    if (now == _reported) return;
    _reported = now;
    notifyStatusListeners(now);
  }

  @override
  void didStartListening() {
    _reported = status;
    _entrance
      ..addListener(_changed)
      ..addStatusListener(_statusChanged);
    _exit.addListener(_changed);
  }

  @override
  void didStopListening() {
    _entrance
      ..removeListener(_changed)
      ..removeStatusListener(_statusChanged);
    _exit.removeListener(_changed);
  }
}

/// 待ち行列の1件：知らせと、それを描くアニメーション。
class _Queued {
  _Queued(this.toast, this.animation);

  final _Toast toast;
  final _ToastAnimation animation;

  /// 出さずに下げる：新しい知らせに追い越された・取り下げられた
  /// （[AppToastMessengerState.withdrawSnackBars]）・`clearSnackBars`で
  /// 下げた。前の知らせを下げた所で、閉じた理由removeで下げる。
  bool dropped = false;
}

/// 知らせの中身を包み、知らせの面の位置を[AppToastMessengerState]へ
/// 教える（マウスが載っているか・押さえているかを確かめるため）。
///
/// [SnackBar.action]は[SnackBarAction]しか置けないので、中身に置く。面は
/// 中身を包む[Material]（知らせのカード、操作ボタンも含む）。
class _ToastProbe extends StatefulWidget {
  const _ToastProbe({required this.messenger, required this.child});

  final AppToastMessengerState messenger;
  final Widget child;

  @override
  State<_ToastProbe> createState() => _ToastProbeState();

  // SnackBarは中身の文字列を画面の切り替え（Hero）の印に使うので、包む前と
  // 同じにする。
  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      child.toString(minLevel: minLevel);
}

class _ToastProbeState extends State<_ToastProbe> {
  @override
  void initState() {
    super.initState();
    widget.messenger._probes.add(this);
  }

  @override
  void dispose() {
    widget.messenger._probes.remove(this);
    super.dispose();
  }

  /// この中身を描いている知らせ。
  SnackBar? get snackBar =>
      mounted ? context.findAncestorWidgetOfExactType<SnackBar>() : null;

  /// 知らせのカードの面（画面の座標）。
  Rect? surface() {
    if (!mounted) return null;
    final Object? ink = Material.maybeOf(context);
    if (ink is! RenderBox || !ink.attached || !ink.hasSize) return null;
    return MatrixUtils.transformRect(
      ink.getTransformTo(null),
      Offset.zero & ink.size,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
