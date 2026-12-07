import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/community_work.dart';

/// 自分の投稿の一覧（作品を管理する画面）の「動画の種類」絞り込み。
/// 「総合」「縦画面のみ」「横画面のみ」の3択。作品広場の一覧（新着・
/// ランキング・フォロー中・検索・ブックマーク・投稿者のページ）は横画面と
/// 縦画面に分かれていて、こちらは使わない（[CommunityOrientationSwitch]）。
/// 自分の投稿は既定ですべてを出す（投稿した作品が見えずに戸惑わない）。
enum VideoTypeFilter { all, shortOnly, longOnly }

extension VideoTypeFilterX on VideoTypeFilter {
  List<CommunityWork> apply(List<CommunityWork> works) {
    return switch (this) {
      VideoTypeFilter.all => works,
      VideoTypeFilter.shortOnly => works.where((w) => w.isShort).toList(),
      VideoTypeFilter.longOnly => works.where((w) => !w.isShort).toList(),
    };
  }

  String label(AppLocalizations l10n) => switch (this) {
    VideoTypeFilter.all => l10n.communityVideoTypeFilterAll,
    VideoTypeFilter.shortOnly => l10n.communityVideoTypeFilterShortOnly,
    VideoTypeFilter.longOnly => l10n.communityVideoTypeFilterLongOnly,
  };
}

/// 動画の種類（総合／縦画面のみ／横画面のみ）を切り替えるプルダウン。
/// 選択中の項目にはチェックマークを付ける（`CheckedPopupMenuItem`）。
class VideoTypeFilterButton extends StatelessWidget {
  final VideoTypeFilter value;
  final ValueChanged<VideoTypeFilter> onChanged;
  final bool compact;

  const VideoTypeFilterButton({
    super.key,
    required this.value,
    required this.onChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopupMenuButton<VideoTypeFilter>(
      tooltip: l10n.communityVideoTypeFilterTooltip,
      onSelected: onChanged,
      icon: compact
          ? Icon(
              value == VideoTypeFilter.all
                  ? Icons.filter_alt_outlined
                  : Icons.filter_alt,
            )
          : null,
      itemBuilder: (_) => [
        for (final type in VideoTypeFilter.values)
          CheckedPopupMenuItem<VideoTypeFilter>(
            value: type,
            checked: value == type,
            child: Text(type.label(l10n)),
          ),
      ],
      child: compact
          ? null
          : ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.filter_alt_outlined, size: 18),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        value.label(l10n),
                        style: const TextStyle(fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down, size: 18),
                  ],
                ),
              ),
            ),
    );
  }
}
