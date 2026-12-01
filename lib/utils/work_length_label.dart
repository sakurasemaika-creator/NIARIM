import 'package:intl/intl.dart';

import '../models/project.dart';
import '../services/project_service.dart';

/// 作品の長さ（秒）の数を、表示の言語の書き方で返す。
///
/// 実際のコマの数（全シーン）をfpsで割った値で、割り切れれば整数、
/// 割り切れなければ小数1桁（作品詳細の再生の時間と同じ値）。以前は
/// 一覧のカードが切り上げた整数（121コマ・12fpsで「11秒」）を出し、
/// 作品詳細の「10.1s」と食い違っていた。コマの数がまだ分からない作品
/// （読めなかった作品）は、保存された長さの秒を使う。
String workLengthSeconds(
  ProjectService projects,
  Project project,
  String localeName,
) => formatWorkLength(
  frames: projects.totalFrameCount(project.id),
  fps: project.fps,
  savedSeconds: project.durationSeconds,
  localeName: localeName,
);

/// [workLengthSeconds]の数の作り方（コマの数が0なら[savedSeconds]）。
String formatWorkLength({
  required int frames,
  required int fps,
  required int savedSeconds,
  required String localeName,
}) {
  final rate = fps > 0 ? fps : 24;
  // 丸めは作品詳細と同じtoStringAsFixed（intlは0.15を0.2へ丸め、0.1と
  // 食い違う）。丸めた数を言語の小数点で書く。
  final seconds = frames > 0
      ? double.parse((frames / rate).toStringAsFixed(1))
      : savedSeconds;
  final format = NumberFormat.decimalPattern(localeName)
    ..minimumFractionDigits = 0
    ..maximumFractionDigits = 1;
  return format.format(seconds);
}
