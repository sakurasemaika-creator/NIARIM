import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../services/community_notice.dart';
import '../../services/settings_service.dart';
import '../../utils/runtime_platform.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/responsive.dart';
import '../../widgets/grouped_sheet.dart';

class CommunityNotificationSettingsScreen extends StatelessWidget {
  const CommunityNotificationSettingsScreen({
    super.key,
    this.pushNotificationsSupported,
  });

  /// プッシュ通知のスイッチを出すか。省略時はWindows版で出さず、それ以外
  /// （Android）で出す。Windows版はプッシュ通知自体が無く、スイッチを
  /// 出しても何も起きないため、利用できない旨だけを表示する。
  final bool? pushNotificationsSupported;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsService>();
    final pushSupported = pushNotificationsSupported ?? !isWindowsDesktop;
    return Scaffold(
      // 画面名は短い名前にする（以前は1つ目のスイッチの名前「この端末の
      // プッシュ通知」を使い、英語では戻るボタンの横の412pxに2px入らず、
      // 西・仏語ではもっと広い画面まで隠れていた）。
      appBar: AppBar(
        title: FitOrHideTitle(l10n.communityNotificationSettingsTitle),
      ),
      body: desktopCentered(
        context,
        ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // ほかの設定の画面と同じ欄に収める（以前は欄が無く、1つ目の
            // スイッチが上部バーのすぐ下に詰まっていた）。種類ごとの通知は
            // この端末の通知がオンのときだけ切り替えられる。
            if (!pushSupported)
              GroupedSheet(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.communityNotificationSettingsUnavailable,
                      key: const Key(
                        'communityNotificationSettingsUnavailable',
                      ),
                      style: const TextStyle(fontSize: 14, height: 1.6),
                    ),
                  ),
                ],
              )
            else
              GroupedSheet(
                children: [
                  SheetSwitchRow(
                    tileKey: const Key('pushNotificationsOnDevice'),
                    title: devicePushLabel(l10n),
                    subtitle: devicePushDescription(l10n),
                    value: settings.pushNotificationsEnabled,
                    onChanged: settings.setPushNotificationsEnabled,
                  ),
                  SheetSwitchRow(
                    tileKey: ValueKey(
                      CommunityPushCategory.publication.preferenceKey,
                    ),
                    title: publicationPushLabel(l10n),
                    value: settings.pushEnabledFor(
                      CommunityPushCategory.publication,
                    ),
                    onChanged: settings.pushNotificationsEnabled
                        ? (value) => settings.setPushCategory(
                            CommunityPushCategory.publication,
                            value,
                          )
                        : null,
                  ),
                  SheetSwitchRow(
                    tileKey: ValueKey(
                      CommunityPushCategory.ranking.preferenceKey,
                    ),
                    title: rankingPushLabel(l10n),
                    value: settings.pushEnabledFor(
                      CommunityPushCategory.ranking,
                    ),
                    onChanged: settings.pushNotificationsEnabled
                        ? (value) => settings.setPushCategory(
                            CommunityPushCategory.ranking,
                            value,
                          )
                        : null,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
