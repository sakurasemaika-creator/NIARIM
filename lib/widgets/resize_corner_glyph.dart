import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 左上の角をつかんで大きさを変える所の印（左上と右下を指す斜めの両矢印）。
///
/// キャンバスの集中モードの窓と作品広場の浮かぶプレビューが同じ印を使う
/// （どちらも左上をつかんで左・上へ引くと大きくなり、右下の角は動かない）。
class ResizeCornerGlyph extends StatelessWidget {
  const ResizeCornerGlyph({super.key, required this.color, this.size = 18});

  final Color color;
  final double size;

  static const String _svg =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M13 19h6v-6"/><path d="M11 5H5v6"/><path d="M5 5 19 19"/></svg>';

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    _svg,
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}
