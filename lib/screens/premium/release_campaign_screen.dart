import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/menu_surface.dart';
import '../../widgets/responsive.dart';

/// リリース記念キャンペーンの案内画面。キャンペーン中はプレミアム画面の
/// 代わりにこの画面を出し、購入ボタンは置かない（購入フロー自体も
/// PremiumService の buy がキャンペーン中は受け付けない）。
class ReleaseCampaignScreen extends StatelessWidget {
  const ReleaseCampaignScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final sheet = menuSurfaceScheme(context);
    return Scaffold(
      appBar: AppBar(title: FitOrHideTitle(l10n.releaseCampaignTitle)),
      body: desktopCentered(
        context,
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GroupedSheet(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.celebration_outlined,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: messageText(
                                l10n.releaseCampaignTitle,
                                style: TextStyle(
                                  color: sheet.onSurface,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        messageText(
                          l10n.releaseCampaignBody,
                          style: TextStyle(color: sheet.onSurface),
                        ),
                        const SizedBox(height: 12),
                        messageText(
                          l10n.releaseCampaignEndsNote,
                          style: TextStyle(color: sheet.onSurface),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
