import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import 'community_thumbnail_placeholder.dart';

/// 作品の詳細の再生欄の初期表示：サムネイルと大きな再生ボタンだけを置き、
/// YouTubeのプレーヤー（WindowsはWebView2）はまだ読み込まない
/// （2026-12-25）。開いただけでプレーヤーの小さな文字やボタンが並んで
/// 押しにくく、再生しなくても読み込みが走っていた。押したときに初めて
/// 呼び出し側がプレーヤーを出して再生する。
///
/// プレーヤーを出す欄と同じ大きさ・同じ囲み（高さ[height]、幅は16:9まで、
/// 周りは面の色）にして、押したときに欄の大きさが跳ねないようにする。
class CommunityVideoPlayFacade extends StatelessWidget {
  const CommunityVideoPlayFacade({
    super.key,
    required this.thumbnailUrl,
    required this.height,
    required this.onPlay,
  });

  /// 作品のサムネイル（YouTubeの絵）。httpsでない・読めないときは
  /// 用紙の表紙（[CommunityThumbnailPlaceholder]）のままにする。
  final String thumbnailUrl;
  final double height;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      child: ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: height * (16 / 9)),
            child: Semantics(
              button: true,
              label: AppLocalizations.of(context)!.commonPlay,
              child: Material(
                color: Colors.black,
                child: InkWell(
                  key: const Key('communityDetailPlayButton'),
                  onTap: onPlay,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // 縦長の作品の絵も切り取らず全体を見せる（プレーヤー
                      // の中でYouTubeが余白を付けるのと同じ）。
                      if (thumbnailUrl.startsWith('https://'))
                        Image.network(
                          thumbnailUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stack) =>
                              const CommunityThumbnailPlaceholder(),
                        )
                      else
                        const CommunityThumbnailPlaceholder(),
                      Center(
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black38,
                                blurRadius: 12,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            size: 44,
                            color: scheme.onPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
