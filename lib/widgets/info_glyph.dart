import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 「i」だけの情報の印（点と縦の棒）。丸いボタンの中に置く。
///
/// Materialの`Icons.info_outline`は丸の中の「i」なので、丸いボタンの中に置くと
/// 丸が二重に見える。作品広場の浮かぶプレビューの「詳細へ」の丸いボタンが使う。
class InfoGlyph extends StatelessWidget {
  const InfoGlyph({super.key, required this.color, this.size = 20});

  final Color color;
  final double size;

  static const String _svg =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000000" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M12 11v7"/><path d="M10 11h2"/><path d="M10 18h4"/><circle cx="12" cy="6.5" r="0.6" fill="#000000"/></svg>';

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    _svg,
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}
