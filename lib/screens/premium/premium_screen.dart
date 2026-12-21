import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../services/premium_service.dart';
import '../../widgets/menu_surface.dart';
import '../../widgets/responsive.dart';
import '../../widgets/pc_layout.dart';
import '../../widgets/pc_density.dart';
import '../../widgets/fallback_back_button.dart';
import '../../widgets/help_button.dart';
import '../../config/font_fallback.dart';
import '../../config/accent_text_theme.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/menu_card.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/legal_consent.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../utils/line_break.dart';
import '../../utils/yearly_plan_value.dart';
import '../../utils/runtime_platform.dart';

/// プレミアム画面。ユーザー作品そのものを除くUI色はColorSchemeへ集約する。
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  final _planHeading = FocusNode(skipTraversal: true);

  /// One dialog / external page / restore at a time: a second
  /// activation in the same frame must not stack a second cancel
  /// confirmation (confirming both reported a failure after the
  /// first had already cancelled), open the subscription page
  /// twice, or restore twice and report twice.
  bool _cancelDialogOpen = false;
  bool _manageOpen = false;
  bool _restoreBusy = false;

  @override
  void dispose() {
    _planHeading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final premium = context.watch<PremiumService>();
    final scheme = Theme.of(context).colorScheme;
    // The words on the sheets (the menu background).
    final sheet = menuSurfaceScheme(context);

    final monthlyProduct = premium.storeAvailable
        ? premium.products
              .where((product) => product.id == PremiumService.monthlyProductId)
              .firstOrNull
        : null;
    final yearlyProduct = premium.storeAvailable
        ? premium.products
              .where((product) => product.id == PremiumService.yearlyProductId)
              .firstOrNull
        : null;
    final monthlyPrice = monthlyProduct?.price;
    final yearlyPrice = yearlyProduct?.price;
    // 年額プランの1か月あたりの額と、月額プランの12か月分より安い額。
    // 店の価格から計算し、読めていなければ出さない。
    final yearlyValue = YearlyPlanValue.of(
      yearly: yearlyProduct,
      monthly: monthlyProduct,
      locale: Localizations.localeOf(context),
    );

    final introSection = <Widget>[
      if (premium.hasPurchasedPremium) ...[
        // 加入中は面の1行で示し、差し色は加入中の印だけ（面ごと差し色で
        // 塗らない）。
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
                        Icons.check_circle,
                        color: AccentTextTheme.of(context),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: messageText(
                          l10n.premiumActiveLabel,
                          style: localizedHeadingStyle(
                            context,
                            TextStyle(
                              color: sheet.onSurface,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (premium.purchaseDate != null) ...[
                    const SizedBox(height: 8),
                    messageText(
                      l10n.premiumRegisteredDateLabel(
                        _formatDate(l10n, premium.purchaseDate!),
                      ),
                      style: TextStyle(
                        color: sheet.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  if (premium.nextRenewalDate != null) ...[
                    const SizedBox(height: 2),
                    // 解約済み（自動更新が止まっている）なら、更新日では
                    // なく利用期限。
                    messageText(
                      (premium.verifiedAutoRenewing == false
                          ? l10n.premiumEndsDateLabel
                          : l10n.premiumNextRenewalDateLabel)(
                        _formatDate(l10n, premium.nextRenewalDate!),
                      ),
                      style: TextStyle(
                        color: sheet.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  // 解約はこの画面からもできる（サーバー経由でGoogle
                  // Playへ伝える）。支払い方法の変更・再加入はGoogle
                  // Playの定期購入のページで行う。加入中の人にもその
                  // 道を出す（以前は加入すると自動更新の注記ごと消え、
                  // 解約の道が無かった）。
                  const SizedBox(height: 12),
                  messageText(
                    premium.premiumSource == 'microsoftStore'
                        ? l10n.premiumAutoRenewNoteMicrosoft
                        : l10n.premiumAutoRenewNote,
                    style: menuSurfaceThemeData(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('premiumManageSubscriptionButton'),
                    onPressed: () => _openSubscriptionCenter(
                      context,
                      premium.verifiedSubscriptionProductId,
                      microsoftStore: premium.premiumSource == 'microsoftStore',
                    ),
                    icon: const Icon(Icons.open_in_new),
                    // 韓国語の語の途中で折らない（「관 / 리」と折れた）。
                    label: messageText(
                      premium.premiumSource == 'microsoftStore'
                          ? l10n.premiumManageSubscriptionMicrosoft
                          : l10n.premiumManageSubscription,
                    ),
                  ),
                  // 自動更新が続いている間だけ、この画面から解約
                  // できる。解約済みなら上の利用期限の表示がその
                  // 知らせになるので、ボタンは出さない。
                  if (premium.verifiedAutoRenewing == true) ...[
                    const SizedBox(height: 4),
                    TextButton(
                      key: const Key('premiumCancelSubscriptionButton'),
                      onPressed: premium.cancelPending
                          ? null
                          : () => _confirmCancelSubscription(context, premium),
                      child: messageText(l10n.premiumCancelSubscription),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
      if (!premium.hasPurchasedPremium) ...[
        _heroSection(context, l10n),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('premiumSeePlansButton'),
          onPressed: () {
            final target = _planHeading.context;
            if (target != null) {
              _planHeading.requestFocus();
              Scrollable.ensureVisible(
                target,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            }
          },
          icon: const Icon(Icons.workspace_premium_outlined),
          label: Text(l10n.rewardNavigationPremiumPlans),
        ),
        const SizedBox(height: 24),
      ],
    ];
    final comparisonSection = <Widget>[
      messageText(
        l10n.premiumVsTitle,
        style: localizedHeadingStyle(
          context,
          TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: scheme.onSurface,
          ),
        ),
      ),
      const SizedBox(height: 16),
      _comparisonTable(context, l10n),
      const SizedBox(height: 8),
      messageText(
        l10n.premiumDurationExportNote,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
    final planSection = <Widget>[
      if (!premium.hasPurchasedPremium) ...[
        Focus(
          focusNode: _planHeading,
          child: Semantics(
            header: true,
            child: messageText(
              l10n.premiumPlanSectionTitle,
              style: localizedHeadingStyle(
                context,
                TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (yearlyPrice == null || monthlyPrice == null) ...[
          // 韓国語の語は、1行に入れば途中で折らない（「다시 시 / 도해」と
          // 折れた）。この画面の文はどれも同じ。
          messageText(
            l10n.premiumStoreUnavailable,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          // 文の左端にそろえる（ボタンの内側の余白のぶん12px右に
          // ずれていた）。押せる所の高さは48pxのまま。
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: premium.refreshStoreProducts,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.communityRetry),
            ),
          ),
          const SizedBox(height: 12),
        ],
        // オパールで交換したプレミアムがある人へ、買う前に知らせる：
        // Google Playの間はオパールのプレミアムが進まず、後で戻る。
        if (premium.activeCoinPremiumExpiry != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IconNotice(
              l10n.premiumCoinPremiumPausesNotice(
                premium.activeCoinPremiumExpiry!.toLocal(),
              ),
              key: const Key('premiumCoinPremiumPausesNotice'),
              icon: Icons.info_outline,
              fontSize: 12,
            ),
          ),
        if (premium.purchasePending)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  const ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: messageText(l10n.premiumCheckoutPending)),
                ],
              ),
            ),
          ),
        if (premium.purchaseError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IconNotice.caution(
              _purchaseErrorText(l10n, premium.purchaseError!),
              fontSize: 12,
              liveRegion: true,
            ),
          ),
        _planCard(
          context,
          l10n,
          l10n.premiumYearlyTitle,
          yearlyPrice,
          true,
          premium,
          PremiumService.yearlyProductId,
          perMonth: yearlyValue == null
              ? null
              : l10n.premiumYearlyPerMonth(yearlyValue.perMonth),
          saving: yearlyValue?.saving == null
              ? null
              : l10n.premiumYearlySaving(yearlyValue!.saving!),
        ),
        const SizedBox(height: 12),
        _planCard(
          context,
          l10n,
          l10n.premiumMonthlyTitle,
          monthlyPrice,
          false,
          premium,
          PremiumService.monthlyProductId,
        ),
        const SizedBox(height: 12),
        messageText(
          isWindowsDesktop
              ? l10n.premiumAutoRenewNoteMicrosoft
              : l10n.premiumAutoRenewNote,
          key: const Key('premiumAutoRenewNote'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        Center(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.restore),
            label: Text(l10n.premiumRestorePurchases),
            onPressed:
                premium.storeAvailable &&
                    !premium.purchasePending &&
                    !_restoreBusy
                ? () async {
                    if (_restoreBusy) return;
                    setState(() => _restoreBusy = true);
                    try {
                      final result = await premium.restorePlayPurchase();
                      final message = switch (result) {
                        PlayRestoreResult.restored =>
                          l10n.premiumRestoredSnackbar,
                        PlayRestoreResult.nothingFound =>
                          l10n.premiumRestoreNothingFound,
                        PlayRestoreResult.signInRequired =>
                          l10n.premiumRestoreSignInRequired,
                        PlayRestoreResult.storeUnavailable =>
                          l10n.premiumErrorStoreUnavailable,
                        PlayRestoreResult.failed => l10n.premiumRestoreFailed,
                      };
                      if (context.mounted) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: messageText(message)));
                      }
                    } finally {
                      _restoreBusy = false;
                      if (mounted) setState(() {});
                    }
                  }
                : null,
          ),
        ),
      ],
    ];

    return PcRailShell(
      current: PcDestination.premium,
      child: Scaffold(
        appBar: AppBar(
          // 履歴が無いとき（直接開いたとき）はホームへ戻れるようにする。
          leading: const FallbackBackButton(fallbackPath: '/home'),
          title: FitOrHideTitle(l10n.premiumScreenTitle),
          actions: const [HelpButton(topic: 'プレミアム')],
        ),
        body: desktopCentered(
          context,
          SingleChildScrollView(
            // 下の余白は48px（上下左右16px＋末尾に32px）。以前は全辺16pxで、
            // 末尾の内容が画面下で切れて見えた。
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
            // PCでは左に案内とプラン、右に比較表の2カラム（縦1カラムでは
            // 従来どおり案内→比較表→プランの順）。
            child: PcTwoColumn(
              left: [...introSection, ...planSection],
              right: comparisonSection,
              stackedChildren: [
                ...introSection,
                ...comparisonSection,
                const SizedBox(height: 24),
                ...planSection,
              ],
            ),
          ),
          maxWidth: isPcLayout(context) ? pcContentMaxWidth(context) : null,
        ),
      ),
    );
  }

  /// 読点（、，,）の後ろで区切った句。[KeepTogetherText]へ渡すと、句の
  /// 途中では行を変えない（1行に入らない句だけは字の間で折る）。
  static List<String> _clauses(String text) => [
    for (final m in RegExp(r'[^、，,]+[、，,]?').allMatches(text))
      if (m[0]!.trim().length > 1) m[0]!,
  ];

  String _purchaseErrorText(
    AppLocalizations l10n,
    String error,
  ) => switch (error) {
    PremiumService.checkoutStartFailed => l10n.premiumCheckoutStartFailed,
    PremiumService.checkoutStartFailedMicrosoft =>
      l10n.premiumCheckoutStartFailedMicrosoft,
    PremiumService.signInRequired => l10n.premiumErrorSignInRequired,
    PremiumService.storeUnavailable => l10n.premiumErrorStoreUnavailable,
    PremiumService.productUnavailable => l10n.premiumErrorProductUnavailable,
    PremiumService.verifierUnavailable => l10n.premiumErrorVerifierUnavailable,
    PremiumService.purchaseNotConfirmed => l10n.premiumErrorNotConfirmed,
    PremiumService.noValidPurchase => l10n.premiumErrorNoValidPurchase,
    PremiumService.verificationFailed => l10n.premiumErrorVerificationFailed,
    PremiumService.cancelFailed => l10n.premiumErrorCancelFailed,
    _ => l10n.premiumErrorPurchaseFailed,
  };

  // The date in the language's own order (ja 2026/11/23, en 11/23/2026,
  // fr 23/11/2026, ko 2026. 11. 23.).
  // 契約の日時は分まで出す（契約状態の画面の「利用期限」と同じ書き方）。
  String _formatDate(AppLocalizations l10n, DateTime d) =>
      DateFormat.yMMMd(l10n.localeName).add_jm().format(d.toLocal());

  /// 解約の確認。解約しても支払い済みの期間の終わりまでは使えることと、
  /// 次回から請求されないことを先に伝える（押して即解約にはしない）。
  Future<void> _confirmCancelSubscription(
    BuildContext context,
    PremiumService premium,
  ) async {
    if (_cancelDialogOpen) return;
    final l10n = AppLocalizations.of(context)!;
    final expiry = premium.nextRenewalDate;
    if (expiry == null) return;
    _cancelDialogOpen = true;
    var answered = false;
    final bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.premiumCancelDialogTitle),
          content: messageText(
            l10n.premiumCancelDialogBody(_formatDate(l10n, expiry)),
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (answered) return;
                answered = true;
                Navigator.pop(ctx, false);
              },
              child: Text(l10n.premiumCancelDialogBack),
            ),
            FilledButton(
              key: const Key('premiumCancelSubscriptionConfirmButton'),
              onPressed: () {
                if (answered) return;
                answered = true;
                Navigator.pop(ctx, true);
              },
              child: Text(l10n.premiumCancelDialogConfirm),
            ),
          ],
        ),
      );
    } finally {
      _cancelDialogOpen = false;
    }
    if (confirmed != true || !context.mounted) return;
    final result = await premium.cancelPlaySubscription();
    if (!context.mounted) return;
    final message = switch (result) {
      PlayCancelResult.cancelled => l10n.premiumCancelCompleted,
      PlayCancelResult.signInRequired => l10n.premiumErrorSignInRequired,
      PlayCancelResult.failed => l10n.premiumErrorCancelFailed,
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: messageText(message)));
  }

  /// Google Playの定期購入のページ（この商品を開く。分からなければ一覧）。
  Future<void> _openSubscriptionCenter(
    BuildContext context,
    String? productId, {
    bool microsoftStore = false,
  }) async {
    if (_manageOpen) return;
    _manageOpen = true;
    try {
      await _openSubscriptionCenterOnce(
        context,
        productId,
        microsoftStore: microsoftStore,
      );
    } finally {
      _manageOpen = false;
    }
  }

  Future<void> _openSubscriptionCenterOnce(
    BuildContext context,
    String? productId, {
    bool microsoftStore = false,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final failed = microsoftStore
        ? l10n.premiumManageSubscriptionFailedMicrosoft
        : l10n.premiumManageSubscriptionFailed;
    final messenger = ScaffoldMessenger.of(context);
    // Microsoft Store subscriptions are managed (and cancelled) on the
    // Microsoft account services page; there is no in-app cancel API.
    final url = microsoftStore
        ? Uri.https('account.microsoft.com', '/services')
        : Uri.https('play.google.com', '/store/account/subscriptions', {
            'sku': ?productId,
            'package': 'com.niarim.niarim',
          });
    var opened = false;
    try {
      opened = await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('premiumManageSubscriptionFailed'),
          content: messageText(failed),
        ),
      );
    }
  }

  /// プレミアムの最初の欄：用紙の上に題と、主な違い3つの面（同じ3つを
  /// 並べた説明の文は重なるので出さない）。飾りの図は置かない（以前の
  /// 「透かしを重ねたコマ」の図は、何を表すのか読み取れなかった）。差し色の
  /// 淡い面・丸い札・行ごとの枠は使わない（差し色は下の「プランを見る」だけ）。
  Widget _heroSection(BuildContext context, AppLocalizations l10n) {
    final scheme = Theme.of(context).colorScheme;
    final sheet = menuSurfaceScheme(context);
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Semantics(
          header: true,
          // 日本語・中国語は読点の後でだけ行を変える（字の間で
          // 折ると「もっと自 / 由な制作を」と語の途中で切れた）。
          child: KeepTogetherText(
            l10n.premiumHeroTitle,
            // 韓国語は語の間でだけ行を変える（「더 자유 / 롭게」と折れた）。
            keep: [
              ..._clauses(l10n.premiumHeroTitle),
              ...koreanWordParts(l10n.premiumHeroTitle),
              // 句が1行に入らない大きな文字でも、句の中の日本語の語は途中で
              // 折らない（文字2倍で「プレミアムで、も / っと自由な制作を」）。
              if (Localizations.localeOf(context).languageCode == 'ja')
                ...japaneseKeepParts(l10n.premiumHeroTitle),
            ],
            style: localizedHeadingStyle(
              context,
              TextStyle(
                fontSize: 22,
                height: 1.24,
                fontWeight: FontWeight.bold,
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
    final highlights = [
      (Icons.schedule, l10n.premiumHeroHighlightDuration),
      (Icons.hide_image_outlined, l10n.premiumHeroHighlightWatermark),
      (Icons.tune, l10n.premiumHeroHighlightGrading),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        copy,
        const SizedBox(height: 16),
        // 印と文の位置・区切りの線はほかの面の行（SheetRow）と同じ：印は
        // 24pxの枠、線は文の書き始めから。
        GroupedSheet(
          dividerIndent: GroupedSheet.rowInset + 24 + 16,
          children: [
            for (final (icon, label) in highlights)
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isPcDensityContext(context) ? 10 : 16,
                  vertical: isPcDensityContext(context) ? 7 : 12,
                ),
                child: Row(
                  spacing: 16,
                  children: [
                    // On the sheet (the menu background).
                    SizedBox.square(
                      dimension: 24,
                      child: Icon(
                        icon,
                        size: 22,
                        color: sheet.onSurfaceVariant,
                      ),
                    ),
                    Expanded(
                      child: messageText(
                        label.replaceAll('\n', ' '),
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: sheet.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _comparisonCell(
    BuildContext context,
    String value, {
    bool premiumColumn = false,
  }) {
    // Drawn on the comparison card (the menu background).
    final scheme = menuSurfaceScheme(context);
    // プレミアムで使えるものの印だけ差し色（意味のある小さな印）。列を
    // 差し色の面で塗らない。
    final foreground = scheme.onSurface;
    if (value == '○') {
      return Icon(
        Icons.check_circle_rounded,
        color: premiumColumn
            ? AccentTextTheme.of(context)
            : scheme.onSurfaceVariant,
        size: 20,
      );
    }
    if (value == '×') {
      return Icon(
        Icons.remove_circle_outline_rounded,
        color: scheme.outline,
        size: 20,
      );
    }
    // 韓国語の値（「삭제 가능」）も語の途中で折らない。
    return messageText(
      value,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, color: foreground),
    );
  }

  /// 狭い幅・大きな文字の比較の一覧で、列の名前と値を1つの札にしたもの。
  Widget _comparisonPill(
    BuildContext context,
    String column,
    String value, {
    bool premiumColumn = false,
  }) {
    // Drawn on the comparison card (the menu background).
    final scheme = menuSurfaceScheme(context);
    // 札は塗らず細い縁だけ（面の色は2種類だけ）。
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 5, 10, 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Flexible(
            child: Text(
              column,
              style: localizedHeadingStyle(
                context,
                TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: premiumColumn
                      ? AccentTextTheme.of(context)
                      : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          Flexible(
            child: _comparisonCell(
              context,
              value,
              premiumColumn: premiumColumn,
            ),
          ),
        ],
      ),
    );
  }

  Widget _comparisonTable(BuildContext context, AppLocalizations l10n) {
    // Drawn on the comparison card (the menu background).
    final scheme = menuSurfaceScheme(context);
    final items = [
      (l10n.premiumFeatureDrawing, '○', '○'),
      (l10n.premiumFeatureTimeline, '○', '○'),
      (l10n.premiumFeatureExport, '○', '○'),
      (
        l10n.premiumFeatureMaxDuration,
        l10n.premiumValueDuration90Sec,
        l10n.premiumValueDuration2Hours,
      ),
      (
        l10n.premiumFeatureEndLogo,
        l10n.premiumValueYes,
        l10n.premiumValueRemovable,
      ),
      (
        l10n.premiumFeatureMakingEndLogo,
        l10n.premiumValueYes,
        l10n.premiumValueRemovable,
      ),
      (
        l10n.premiumFeatureGifCornerLogo,
        l10n.premiumValueYes,
        l10n.premiumValueRemovable,
      ),
      (l10n.premiumFeatureWatermark, '×', '○'),
      (l10n.premiumFeatureToneCurve, '×', '○'),
      (l10n.premiumFeatureLevelCorrection, '×', '○'),
      (l10n.helpCustomAutomationTitle, '×', '○'),
      (l10n.premiumFeatureAds, l10n.premiumValueYes, l10n.premiumValueNo),
      (
        l10n.premiumFeatureCommunityUpload,
        l10n.premiumValueUploadFree,
        l10n.premiumValueUploadPremium,
      ),
    ];
    String spoken(String value) => switch (value) {
      '○' => l10n.premiumValueYes,
      '×' => l10n.premiumValueNo,
      _ => value,
    };
    String rowLabel((String, String, String) item) =>
        '${item.$1}\n${l10n.premiumComparisonFree} ${spoken(item.$2)}\n${l10n.premiumComparisonPremium} ${spoken(item.$3)}';
    Widget cardList() {
      return MenuCard(
        margin: EdgeInsets.zero,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final item in items) ...[
              if (item != items.first)
                Divider(height: 1, color: scheme.outlineVariant),
              Semantics(
                container: true,
                label: rowLabel(item),
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  // 表と同じ記号と色で、無料とプレミアムの値を並べる
                  // （文字だけの「無料 あり」「プレミアム あり」は、どちらが
                  // 有利かが一目で分からなかった）。
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      messageText(
                        item.$1,
                        keepLineStarts: true,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _comparisonPill(
                            context,
                            l10n.premiumComparisonFree,
                            item.$2,
                          ),
                          _comparisonPill(
                            context,
                            l10n.premiumComparisonPremium,
                            item.$3,
                            premiumColumn: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (MediaQuery.textScalerOf(context).scale(14) >= 21) return cardList();
    return LayoutBuilder(
      builder: (context, constraints) {
        // 表の語が列に入らない幅（320pxの仏語など）では、見出し・機能名を
        // 語の途中で折る代わりに、項目ごとの一覧で出す。表の面は外側の
        // 余白を取らない（ほかの面と同じ左右の端）。
        if (!_comparisonTableFits(context, l10n, items, constraints.maxWidth)) {
          return cardList();
        }
        return MenuCard(
          clipBehavior: Clip.antiAlias,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Table(
            // セルの高さは既定（top）だと**各セルが自分の中身ぶんしか高さを
            // 持たない**ため、機能名が2行に折り返した行だけ、他の列の背景色が
            // 行の下端まで届かず白い帯が残る（実際に「アニメ制作・描画機能」の
            // 行で発生していた）。intrinsicHeightにすると全セルが行内で最も
            // 高いセルと同じ高さになり、背景が必ず行いっぱいに塗られる。
            // fillは「全セルがfillだと行の高さが0になる」ため使わないこと。
            defaultVerticalAlignment:
                TableCellVerticalAlignment.intrinsicHeight,
            border: TableBorder(
              horizontalInside: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            // 値の列（記号・「90秒」「2時間」等の短い語）は中身の幅だけ取り、
            // 残りを機能名へ回す。3列を同じ割合で分けていた頃は、機能名が
            // 7字ほどで折れ「ウォータ / ーマーク」と長音で始まる行ができた。
            columnWidths: const {
              0: FlexColumnWidth(),
              1: MinColumnWidth(
                IntrinsicColumnWidth(),
                FractionColumnWidth(0.3),
              ),
              2: MinColumnWidth(
                IntrinsicColumnWidth(),
                FractionColumnWidth(0.34),
              ),
            },
            children: [
              TableRow(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    alignment: Alignment.centerLeft,
                    child: Text(
                      l10n.premiumComparisonFeature,
                      style: localizedHeadingStyle(
                        context,
                        TextStyle(
                          fontWeight: FontWeight.bold,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    alignment: Alignment.center,
                    child: Text(
                      l10n.premiumComparisonFree,
                      textAlign: TextAlign.center,
                      style: localizedHeadingStyle(
                        context,
                        TextStyle(
                          fontWeight: FontWeight.bold,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Icon(
                          Icons.workspace_premium_rounded,
                          size: 14,
                          color: AccentTextTheme.of(context),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.premiumComparisonPremium,
                          textAlign: TextAlign.center,
                          style: localizedHeadingStyle(
                            context,
                            TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AccentTextTheme.of(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              ...items.asMap().entries.map((entry) {
                // 行は細い線で分け、縞の色は付けない。
                final item = entry.value;
                return TableRow(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      alignment: Alignment.centerLeft,
                      // 長音符・小さいかな・閉じ括弧で行を始めない。韓国語の
                      // 語は途中で折らない（[_comparisonTableFits]が、語の
                      // 入らない幅では項目ごとの一覧にする）。
                      child: KeepTogetherText(
                        item.$1,
                        keep: [
                          ...lineStartKeepParts(item.$1),
                          ...koreanWordParts(item.$1),
                          // 日本語の語も途中で折らない（「追加・編 / 集」）。
                          if (Localizations.localeOf(context).languageCode ==
                              'ja')
                            ...japaneseKeepParts(item.$1),
                        ],
                        semanticsLabel: rowLabel(item),
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: ExcludeSemantics(
                        child: Center(child: _comparisonCell(context, item.$2)),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: ExcludeSemantics(
                        child: Center(
                          child: _comparisonCell(
                            context,
                            item.$3,
                            premiumColumn: true,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        );
      },
    );
  }

  /// 比較表を語の途中で折らずに組めるか。値の列は中身の幅（上限は表の幅の
  /// 3割前後）、機能名の列は残りの幅として、見出しと各行の折れない部分
  /// （欧文の語、つないだ数と単位）がそれぞれの列に入るかを測る。
  bool _comparisonTableFits(
    BuildContext context,
    AppLocalizations l10n,
    List<(String, String, String)> items,
    double width,
  ) {
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final heading = base.merge(
      localizedHeadingStyle(
        context,
        const TextStyle(fontWeight: FontWeight.bold),
      ),
    );
    final body = base.merge(const TextStyle(fontSize: 14, height: 1.45));
    final painters = <TextPainter>[];
    TextPainter laid(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
      )..layout();
      painters.add(painter);
      return painter;
    }

    double widest(String text, TextStyle style) => laid(text, style).width;
    double unbreakable(String text, TextStyle style) {
      final painter = laid(text, style);
      return widestUnbreakableWidth(
        painter,
        reported: painter.minIntrinsicWidth,
      );
    }

    bool isMark(String v) => v == '○' || v == '×';
    try {
      const valuePadding = 24.0;
      // 見出し（1語）と日本語・中国語の短い値（「2時間」「削除可」）は
      // 字の間でも折らない1つの語として扱う。
      final cjk = RegExp(r'[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]');
      double word(String text, TextStyle style) =>
          cjk.hasMatch(text) ? widest(text, style) : unbreakable(text, style);
      const featurePadding = 24.0;
      double column(String header, Iterable<String> values) => [
        widest(header, heading),
        for (final v in values)
          if (!isMark(v)) widest(v, body),
        20.0,
      ].reduce((a, b) => a > b ? a : b);
      final freeCap = width * 0.3;
      final premiumCap = width * 0.34;
      final free = column(l10n.premiumComparisonFree, items.map((i) => i.$2));
      final premium = column(
        l10n.premiumComparisonPremium,
        items.map((i) => i.$3),
      );
      final freeWidth = (free + valuePadding).clamp(0.0, freeCap);
      final premiumWidth = (premium + valuePadding).clamp(0.0, premiumCap);
      if (widest(l10n.premiumComparisonFree, heading) + valuePadding >
              freeCap ||
          widest(l10n.premiumComparisonPremium, heading) + valuePadding >
              premiumCap) {
        return false;
      }
      for (final item in items) {
        if (!isMark(item.$2) &&
            word(item.$2, body) + valuePadding > freeWidth) {
          return false;
        }
        if (!isMark(item.$3) &&
            word(item.$3, body) + valuePadding > premiumWidth) {
          return false;
        }
      }
      final feature = width - freeWidth - premiumWidth - featurePadding;
      if (widest(l10n.premiumComparisonFeature, heading) > feature) {
        return false;
      }
      for (final item in items) {
        if (unbreakable(item.$1, body) > feature) return false;
        // 韓国語の語（Flutterはハングルのどの字の間でも折るので、語の幅を
        // 1つずつ測る）。
        for (final word in koreanWordParts(item.$1)) {
          if (widest(word, body) > feature) return false;
        }
      }
      return true;
    } finally {
      for (final painter in painters) {
        painter.dispose();
      }
    }
  }

  Widget _planCard(
    BuildContext context,
    AppLocalizations l10n,
    String title,
    String? price,
    bool isRecommended,
    PremiumService premium,
    String productId, {
    String? perMonth,
    String? saving,
  }) {
    final scheme = Theme.of(context).colorScheme;
    // The words on the card (the menu background).
    final sheet = menuSurfaceScheme(context);
    final busy = premium.purchasePending;
    final available = price != null;
    final featured = isRecommended && available;
    return MenuCard(
      margin: EdgeInsets.zero,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        // おすすめは塗りや色の枠ではなく、題の上の小さな印で示す。
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Semantics(
        button: true,
        enabled: available && !busy,
        child: InkWell(
          onTap: (!available || busy)
              ? null
              : () async {
                  if (!await ensureLegalConsent(context) || !context.mounted) {
                    return;
                  }
                  final ok = await premium.buy(productId);
                  if (!ok && context.mounted && premium.purchaseError != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: messageText(
                          _purchaseErrorText(l10n, premium.purchaseError!),
                        ),
                      ),
                    );
                  }
                },
          child: Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 価格が入らない幅・大きな文字では、題の下の行の終わりへ回す
                // （題と価格を半分ずつの列にすると「Recomenda / do」「₩48,00 / 0」と
                // 語・数の途中で折れた）。
                ActionBesideOrBelow(
                  text: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (featured)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AccentTextTheme.of(context),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.star_rounded,
                                size: 13,
                                color: AccentTextTheme.of(context),
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  l10n.premiumPlanRecommendedBadge,
                                  style: localizedHeadingStyle(
                                    context,
                                    TextStyle(
                                      fontSize: 12,
                                      color: AccentTextTheme.of(context),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      messageText(
                        title,
                        style: localizedHeadingStyle(
                          context,
                          TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: sheet.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  action: price == null
                      ? Text(
                          '—',
                          style: TextStyle(
                            fontSize: 18,
                            color: sheet.onSurfaceVariant,
                          ),
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              price,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: sheet.onSurface,
                              ),
                            ),
                            if (perMonth != null)
                              wordsText(
                                context,
                                perMonth,
                                key: Key('premiumPerMonth.$productId'),
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: sheet.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                ),
                if (saving != null) ...[
                  const SizedBox(height: 8),
                  wordsText(
                    context,
                    saving,
                    key: Key('premiumSaving.$productId'),
                    style: TextStyle(fontSize: 13, color: sheet.onSurface),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
