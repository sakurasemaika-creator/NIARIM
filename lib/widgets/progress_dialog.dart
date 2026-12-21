import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../screens/tips/tips_screen.dart' show allTipEntries;
import '../config/font_fallback.dart';
import 'ad_banner_mock_widget.dart';
import 'ad_processing_scope.dart';
import '../config/accent_text_theme.dart';
import '../utils/progress_display.dart';
import 'pc_density.dart';

/// 処理中ダイアログ（フィルター適用／動画書き出し／GIF生成／
/// 透過WebM生成／大量処理実行時に表示、プログレスバー下部に中型広告）。
/// 会員種別に関わらず、Tipsを最初はランダムな位置から表示し、10秒おきに
/// 一覧の順で次のTipsへ自動で切り替える。左右の＜＞で手動でも前後のTipsへ
/// 移動でき、カードを左右へスワイプしても同じ順で切り替えられる。
/// 手動で選んだTipsから自動切り替えも続く（手動操作のたびに
/// 自動切り替えまでの10秒を数え直すので、選んだ直後に切り替わらない）。
/// 無料会員には
/// ダイアログ下部に中型レクタングル広告（[AdMediumRectangleMockWidget]、
/// テストではモック）を出し、画面の上のバナーも隠さない（広告を中間に
/// 挟むと視線の邪魔になりやすいため、プログレスバー→Tips→広告の順に配置。
/// 縦に並ぶ分、内容全体をスクロール可能にしている）。
class ProgressDialog extends StatefulWidget {
  final String title;
  final double progress;
  final String? subtitle;
  // キャンセルボタン（誤タップ対応）。nullの場合は非表示
  // （キャンセルに対応していない処理からの呼び出しとの後方互換のため）。
  final VoidCallback? onCancel;
  // キャンセル要求後、実際に中断できないフェーズ（例：最終エンコード中）
  // であることをユーザーに伝えるための注記。
  final String? cancelHint;

  const ProgressDialog({
    super.key,
    required this.title,
    required this.progress,
    this.subtitle,
    this.onCancel,
    this.cancelHint,
  });

  @override
  State<ProgressDialog> createState() => _ProgressDialogState();
}

class _ProgressDialogState extends State<ProgressDialog> {
  Timer? _tipTimer;
  // Tips一覧はl10nに依存するがダイアログ表示中に言語が変わることはないため、
  // 毎buildで再構築せず一度だけ計算してキャッシュする（進捗更新のたびに
  // 高頻度で呼ばれるbuild()の負荷を抑える）。
  List<(String, String)>? _tips;
  int? _tipIndex;
  final _random = Random();
  // スワイプ中の横移動量。ゆっくりしたスワイプでも切り替えるために使う。
  double _tipDragDx = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startTipRotation();
    });
  }

  /// 自動切り替えまでの間隔。手動でTipsを変えたときもこの間隔を
  /// 最初から数え直す。
  static const _tipAutoAdvanceInterval = Duration(seconds: 10);

  void _startTipRotation() {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final tips = allTipEntries(l10n);
    if (tips.isEmpty) return;
    setState(() {
      _tips = tips;
      _tipIndex = _random.nextInt(tips.length);
    });
    _scheduleTipAutoAdvance();
  }

  /// 次の自動切り替えを予約する。自動切り替えは常に「現在表示中の
  /// Tipsの次」を開くので、手動で表示を変えたあとに来た自動切り替えも
  /// ユーザーが選んだTipsの次へ進む。
  void _scheduleTipAutoAdvance() {
    _tipTimer?.cancel();
    _tipTimer = Timer(_tipAutoAdvanceInterval, () {
      if (!mounted) return;
      _advanceTip(1, reschedule: true);
    });
  }

  /// [delta]分だけTipsを前後に動かす（一覧の端では反対側へ回る）。
  /// 右（次）へ行くほど自動切り替えと同じ順で進む。
  void _advanceTip(int delta, {bool reschedule = false}) {
    final tips = _tips;
    final tipIndex = _tipIndex;
    if (tips == null || tips.isEmpty || tipIndex == null) return;
    setState(() {
      _tipIndex = (tipIndex + delta) % tips.length;
    });
    if (reschedule) {
      _scheduleTipAutoAdvance();
    }
  }

  /// 手動で前後のTipsへ移動する。選んだTipsを最後まで読めるよう、
  /// 自動切り替えまでの10秒をここから数え直す。
  void _moveTipManually(int delta) {
    _advanceTip(delta);
    _scheduleTipAutoAdvance();
  }

  /// カードの左右スワイプでTipsを切り替える。左へ払うと次（＞と同じ）、
  /// 右へ払うと前（＜と同じ）。速いフリックは速度で、ゆっくりした
  /// スワイプは移動量で判定する。ボタンと同じく自動切り替えまでの
  /// 10秒を数え直す。
  void _onTipSwipeEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final dx = _tipDragDx;
    _tipDragDx = 0;
    if (velocity <= -50 || dx <= -40) {
      _moveTipManually(1);
    } else if (velocity >= 50 || dx >= 40) {
      _moveTipManually(-1);
    }
  }

  @override
  void dispose() {
    _tipTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tips = _tips;
    final tipIndex = _tipIndex;
    final tip = (tips != null && tipIndex != null && tipIndex < tips.length)
        ? tips[tipIndex]
        : null;

    // 無料会員には、待っている間も画面の上のバナーを出したままにする
    // （ほかのダイアログはリリースのビルドでバナーを隠す）。
    return AdProcessingScope(child: _dialog(context, l10n, tip, tipIndex));
  }

  Widget _dialog(
    BuildContext context,
    AppLocalizations l10n,
    (String, String)? tip,
    int? tipIndex,
  ) {
    return AlertDialog(
      // 320dp幅の端末でも左右6dpずつの内容余白を残して、AdMob標準の
      // 300×250dpを縮小せず収める。
      insetPadding: EdgeInsets.symmetric(
        horizontal: isPcDensityContext(context) ? 24 : 4,
        vertical: 24,
      ),
      contentPadding: EdgeInsets.fromLTRB(
        isPcDensityContext(context) ? 20 : 6,
        20,
        isPcDensityContext(context) ? 20 : 6,
        0,
      ),
      // 無料会員は広告＋Tipsカードが縦に並び内容が長くなるため、画面が
      // 小さい端末でもオーバーフローしないようスクロール可能にする。
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              style: localizedHeadingStyle(
                context,
                TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: isPcDensityContext(context) ? 16 : null,
                ),
              ),
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: displayProgressValue(widget.progress),
            ),
            const SizedBox(height: 8),
            Text('${displayProgressPercent(widget.progress)}%'),
            if (widget.subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                widget.subtitle!,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            // 処理中プログレスバー→Tips→広告の順に並べる（広告を中間に
            // 挟むと視線の邪魔になりやすいため、最後に配置する）。
            if (tip != null) ...[
              const SizedBox(height: 16),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: const Key('progress-tip-previous'),
                    tooltip: l10n.progressDialogPreviousTip,
                    onPressed: (_tips?.length ?? 0) > 1
                        ? () => _moveTipManually(-1)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                    color: AccentTextTheme.of(context),
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                  ),
                  Flexible(
                    child: GestureDetector(
                      key: const Key('progress-tip-swipe-area'),
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragStart: (_) => _tipDragDx = 0,
                      onHorizontalDragUpdate: (details) =>
                          _tipDragDx += details.delta.dx,
                      onHorizontalDragEnd: _onTipSwipeEnd,
                      onHorizontalDragCancel: () => _tipDragDx = 0,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: Container(
                          key: Key('progress-tip-card-$tipIndex'),
                          width: isPcDensityContext(context) ? 260 : 204,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.lightbulb_outline,
                                    size: 14,
                                    color: AccentTextTheme.of(context),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    l10n.progressDialogTipLabel,
                                    style: localizedHeadingStyle(
                                      context,
                                      TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: AccentTextTheme.of(context),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                tip.$1,
                                style: localizedHeadingStyle(
                                  context,
                                  const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tip.$2,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                                maxLines: isPcDensityContext(context) ? 6 : 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('progress-tip-next'),
                    tooltip: l10n.progressDialogNextTip,
                    onPressed: (_tips?.length ?? 0) > 1
                        ? () => _moveTipManually(1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                    color: AccentTextTheme.of(context),
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                  ),
                ],
              ),
            ],
            if (widget.cancelHint != null) ...[
              const SizedBox(height: 8),
              Text(
                widget.cancelHint!,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            // 注記を含む処理情報のさらに下へ広告を置き、ダイアログ内でも
            // できるだけ下側に配置する。前後に余白を確保し、キャンセル等の
            // 操作項目と広告が近接しないようにする。
            const SizedBox(height: 20),
            const AdMediumRectangleMockWidget(),
            const SizedBox(height: 16),
          ],
        ),
      ),
      actions: widget.onCancel == null
          ? null
          : [
              TextButton(
                onPressed: widget.onCancel,
                child: Text(l10n.commonCancel),
              ),
            ],
    );
  }
}
