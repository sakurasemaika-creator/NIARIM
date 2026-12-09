/// 処理中の進捗表示は100%にしない（最大99%）。
///
/// 100%と表示されたのに終わっていない状態を避けるため、処理が終わるまでは
/// バーもパーセントも99%までに抑え、完了したら100%表示を経ずに
/// 完了画面・完了表示へ移る。
double displayProgressValue(double progress) =>
    progress.clamp(0.0, 0.99).toDouble();

/// [displayProgressValue] のパーセント表示（0〜99）。
int displayProgressPercent(double progress) =>
    (displayProgressValue(progress) * 100).round().clamp(0, 99).toInt();

/// 既にパーセントで数えた進捗の表示（0〜99）。
int displayPercentValue(int percent) => percent.clamp(0, 99).toInt();
