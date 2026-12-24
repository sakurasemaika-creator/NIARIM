import 'widgets/settings_choice_sheet.dart';
import 'widgets/settings_value_tile.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/keep_together_text.dart';
import '../../services/settings_service.dart';
import '../../services/community_notice.dart';
import '../../services/first_use_tooltip_service.dart';
import '../../services/premium_service.dart';
import '../../services/review_prompt_service.dart';
import '../../widgets/labeled_slider.dart';
import '../../widgets/premium_lock_widget.dart';
import '../../widgets/app_toast_messenger.dart';
import '../../widgets/responsive.dart';
import '../../widgets/pc_layout.dart';
import '../../widgets/fallback_back_button.dart';
import '../autofill/autofill_preset_screen.dart';
import 'bucket_fill_settings_screen.dart';
import 'community_notification_settings_screen.dart';
import 'error_log_screen.dart';
import 'font_settings_screen.dart';
import 'gesture_settings_screen.dart';
import 'license_screen.dart';
import 'pen_settings_screen.dart';
import 'performance_settings_screen.dart';
import 'privacy_policy_screen.dart';
import 'shortcut_settings_screen.dart';
import 'storage_screen.dart';
import 'theme_settings_screen.dart';
import 'transfer_screen.dart';
import 'watermark_settings_screen.dart';
import 'widget_settings_screen.dart';
import 'workspace_settings_screen.dart';
import '../../widgets/scrollable_sheet_body.dart';
import '../../widgets/help_button.dart';
import '../../config/font_fallback.dart';
import '../../utils/app_locale.dart';
import '../../config/accent_text_theme.dart';
import '../../utils/name_collation.dart';
import '../../utils/runtime_platform.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/grouped_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.pushNotificationsSupported,
    this.reviewPromptService,
  });

  /// テスト用の差し替え。省略時は [ReviewPromptService.instance]。
  final ReviewPromptService? reviewPromptService;

  /// 通知設定の項目を出すか。省略時はWindows版で出さず、それ以外
  /// （Android）で出す。Windows版はプッシュ通知自体が無いため、項目も
  /// 利用できない旨の表示も出さない（2026-12-18）。
  final bool? pushNotificationsSupported;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _supportEmail = 'support@miranima-studio.com';
  final _searchController = TextEditingController();
  bool _showSearch = false;
  String _query = '';

  // PCのマスター・ディテールで選んでいる項目（nullは先頭の項目）。
  // 題名ではなく位置で覚える：言語を切り替えると題名が変わり、選んだ
  // 項目の印が消えて右側に前の言語の題名が残った。
  int? _selectedIndex;
  bool _selectedIsLegal = false;

  void _selectEntry({
    required int index,
    required bool isLegal,
    required Widget Function()? detail,
    required void Function() action,
  }) {
    setState(() {
      _selectedIndex = index;
      _selectedIsLegal = isLegal;
    });
    // 右側に出せない項目（シート・ダイアログ・外部リンク）は今までどおり
    // その場で開く。
    if (detail == null) action();
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      // Compared in the same form as the entries (’ and no-break spaces in
      // French text, ' and plain spaces from the keyboard, any letter case).
      setState(() => _query = foldName(_searchController.text.trim()));
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // はじめて使う機能の説明（吹き出し）を、次に使うときにもう一度出す。
  Future<void> _resetFeatureTips() async {
    final l10n = AppLocalizations.of(context)!;
    await context.read<FirstUseTooltipService>().resetAll();
    if (!mounted) return;
    showOwnSnackBar(
      context,
      SnackBar(
        key: const ValueKey('settingsTipsResetNotice'),
        content: Text(l10n.settingsTipsResetDone),
      ),
    );
  }

  Future<void> _showSupport() async {
    final l10n = AppLocalizations.of(context)!;
    // 知らせはダイアログの中に出す（下の画面の知らせは、ダイアログの幕の下に
    // 隠れて読みにくかった）。
    String? notice;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setNotice) => AlertDialog(
          title: Text(l10n.settingsSupportTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SelectableText(_supportEmail),
              if (notice != null) ...[
                const SizedBox(height: 12),
                IconNotice(
                  notice!,
                  key: const Key('settingsSupportNotice'),
                  icon: notice == l10n.settingsSupportEmailCopied
                      ? Icons.check_circle_outline
                      : Icons.error_outline,
                  liveRegion: true,
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.commonClose),
            ),
            TextButton.icon(
              icon: const Icon(Icons.copy_outlined),
              label: Text(l10n.commonCopy),
              onPressed: () async {
                await Clipboard.setData(
                  const ClipboardData(text: _supportEmail),
                );
                if (dialogContext.mounted) {
                  setNotice(() => notice = l10n.settingsSupportEmailCopied);
                }
              },
            ),
            FilledButton.icon(
              icon: const Icon(Icons.open_in_new),
              label: Text(l10n.settingsSupportForm),
              onPressed: () async {
                var opened = false;
                try {
                  opened = await launchUrl(
                    Uri.https('niarim.miranima-studio.com', '/contact/'),
                    mode: LaunchMode.externalApplication,
                  );
                } catch (_) {
                  // The address stays available in the dialog.
                }
                if (!opened && dialogContext.mounted) {
                  setNotice(() => notice = l10n.settingsSupportLinkFailed);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 「アプリを評価する」常設導線。ストアの掲載ページを開く
  /// （表示制限のあるポップアップはボタンからは呼ばない）。
  Future<void> _openStoreListingForReview() async {
    final l10n = AppLocalizations.of(context)!;
    final opened =
        await (widget.reviewPromptService ?? ReviewPromptService.instance)
            .openStoreListing();
    if (!opened && mounted) {
      showOwnSnackBar(
        context,
        SnackBar(
          key: const ValueKey('settingsRateAppLinkNotice'),
          content: Text(l10n.settingsRateAppLinkFailed),
        ),
      );
    }
  }

  Future<void> _openCommerceDisclosure() async {
    final l10n = AppLocalizations.of(context)!;
    final language = Localizations.localeOf(context).toLanguageTag();
    final uri = Uri.https('niarim.miranima-studio.com', '/tokushoho/', {
      'lang': language == 'zh' ? 'zh-Hans' : language,
    });
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Keep the settings screen available for retry.
    }
    if (!opened && mounted) {
      showOwnSnackBar(
        context,
        SnackBar(
          key: const ValueKey('settingsCommerceDisclosureLinkNotice'),
          content: Text(l10n.settingsCommerceDisclosureLinkFailed),
        ),
      );
    }
  }

  Future<void> _openAccountDeletion() async {
    final l10n = AppLocalizations.of(context)!;
    final language = Localizations.localeOf(context).toLanguageTag();
    final uri = Uri.https('niarim.miranima-studio.com', '/account-deletion/', {
      'lang': language == 'zh' ? 'zh-Hans' : language,
    });
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Keep the settings screen available for retry.
    }
    if (!opened && mounted) {
      showOwnSnackBar(
        context,
        SnackBar(
          key: const ValueKey('settingsAccountDeletionLinkNotice'),
          content: Text(l10n.settingsAccountDeletionLinkFailed),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // ウォーターマークの特典だけを交換した人にも鍵を出さない（以前は会員かどうか
    // だけを見ていて、特典で使える人にも鍵が出た）。
    final watermarkAvailable = context
        .watch<PremiumService>()
        .isFeatureAvailable(PremiumFeature.watermark);
    final l10n = AppLocalizations.of(context)!;
    // 設定内検索バーあり（項目が増えても検索で到達可能）。
    // 各項目にタイトル・サブタイトルに加えて検索キーワードを持たせ、
    // 部分一致でカテゴリ一覧を絞り込む。
    final entries = [
      (
        icon: Icons.settings,
        title: l10n.settingsBasicTitle,
        group: _SettingsGroup.general,
        subtitle: l10n.settingsBasicSubtitle,
        keywords: 'fps 言語 描画領域初期値',
        onTap: _showBasicSettings,
        detail: () => const _BasicSettingsScreen(),
      ),
      (
        // 容量・重さに影響する設定（Undo回数・ゴミ箱自動削除等）は全て
        // パフォーマンス設定へ統合した（旧「詳細」カテゴリは廃止）。
        icon: Icons.speed,
        title: l10n.settingsPerformanceTitle,
        group: _SettingsGroup.general,
        subtitle: l10n.settingsPerformanceSubtitle,
        keywords:
            '品質 タイルキャッシュ 低品質 中品質 高品質 カスタム オニオンスキン 傾き検知 undo ゴミ箱 削除 performance quality cache',
        onTap: () => context.push('/settings/performance'),
        detail: () => const PerformanceSettingsScreen(),
      ),
      (
        icon: Icons.touch_app,
        title: l10n.settingsGestureTitle,
        group: _SettingsGroup.drawing,
        subtitle: l10n.settingsGestureSubtitle,
        keywords: 'タップ スワイプ 長押し ペンボタン gesture tap swipe',
        onTap: () => context.push('/settings/gestures'),
        detail: () => const GestureSettingsScreen(),
      ),
      (
        icon: Icons.keyboard,
        title: l10n.settingsShortcutTitle,
        group: _SettingsGroup.drawing,
        subtitle: l10n.settingsShortcutSubtitle,
        keywords: 'ショートカット キーボード 左手デバイス キー割り当て shortcut keyboard key',
        onTap: () => context.push('/settings/shortcuts'),
        detail: () => const ShortcutSettingsScreen(),
      ),
      (
        icon: Icons.edit,
        title: l10n.settingsPenTitle,
        group: _SettingsGroup.drawing,
        subtitle: l10n.settingsPenSubtitle,
        keywords:
            '筆圧 傾き ペンボタン 筆圧カーブ 手ぶれ補正 手振れ 補正 スムージング pen pressure tilt stabilization smoothing',
        onTap: () => context.push('/settings/pen'),
        detail: () => const PenSettingsScreen(),
      ),
      (
        icon: Icons.desktop_windows,
        title: l10n.settingsWorkspaceTitle,
        group: _SettingsGroup.appearance,
        subtitle: l10n.settingsWorkspaceSubtitle,
        keywords: 'ツールバー パネル配置 右利き 左利き dex デックス workspace toolbar panel',
        onTap: () => context.push('/settings/workspace'),
        detail: () => const WorkspaceSettingsScreen(),
      ),
      (
        icon: Icons.format_color_fill,
        title: l10n.settingsBucketTitle,
        group: _SettingsGroup.drawing,
        subtitle: l10n.settingsBucketSubtitle,
        keywords: 'バケツ 塗り つぶし 許容誤差 拡張 隙間 線の下 bucket fill tolerance expand',
        onTap: () => context.push('/settings/bucket'),
        detail: () => const BucketFillSettingsScreen(),
      ),
      (
        // 自動塗りプリセットを制作関連の設定から管理する。
        icon: Icons.auto_fix_high_outlined,
        title: l10n.homeDrawerAutofillPreset,
        group: _SettingsGroup.drawing,
        subtitle: l10n.tipsAutofillPresetTitle,
        keywords: '制作 自動塗り パーツ 色セット プリセット autofill presets',
        onTap: () => context.push('/autofill-presets'),
        detail: () => const AutofillPresetScreen(),
      ),
      // ホーム画面ウィジェットはAndroidの機能。Windows版では通知設定と
      // 同じく項目ごと出さない（2026-12-21 Windows監査M2）。
      if (!isWindowsDesktop)
        (
          icon: Icons.widgets_outlined,
          title: l10n.widgetSettingsTitle,
          group: _SettingsGroup.appearance,
          subtitle: l10n.widgetSettingsSubtitle,
          keywords: 'ウィジェット ホーム画面 widget home screen 作品 色',
          onTap: () => context.push('/settings/widget'),
          detail: () => const WidgetSettingsScreen(),
        ),
      (
        icon: Icons.palette,
        title: l10n.settingsThemeTitle,
        group: _SettingsGroup.appearance,
        subtitle: l10n.settingsThemeSubtitle,
        keywords: 'テーマ 配色 ベースカラー アクセントカラー theme color',
        onTap: () => context.push('/settings/theme'),
        detail: () => const ThemeSettingsScreen(),
      ),
      if (widget.pushNotificationsSupported ?? !isWindowsDesktop)
        (
          icon: Icons.notifications_outlined,
          // The name of the screen it opens; the subtitle says what is set
          // there (this device's push notifications and the posting ones).
          title: l10n.communityNotificationSettingsTitle,
          group: _SettingsGroup.general,
          subtitle: l10n.settingsNotificationsSubtitle,
          keywords: '通知 プッシュ この端末 push notifications device',
          onTap: () => context.push(communityNotificationSettingsRoute),
          detail: () => const CommunityNotificationSettingsScreen(),
        ),
      // 無料会員はMaterialのlockアイコンで表示
      (
        icon: watermarkAvailable ? Icons.water : Icons.lock_outline,
        title: l10n.settingsWatermarkTitle,
        group: _SettingsGroup.general,
        subtitle: l10n.settingsWatermarkSubtitle,
        keywords: 'ウォーターマーク premium プレミアム watermark',
        onTap: _showWatermarkSetting,
        detail: watermarkAvailable
            ? () => const WatermarkSettingsScreen()
            : null,
      ),
      (
        icon: Icons.import_export,
        title: l10n.settingsTransferTitle,
        group: _SettingsGroup.data,
        subtitle: l10n.settingsTransferSubtitle,
        keywords: '引き継ぎ エクスポート インポート 他端末 niatra transfer export import',
        onTap: () => context.push('/settings/transfer'),
        detail: () => const TransferScreen(),
      ),
      // 容量削減（以前は引き出しにしか無く、設定で「容量」「初期化」と探しても
      // 見つからなかった）。
      (
        icon: Icons.storage_outlined,
        title: l10n.storageScreenTitle,
        group: _SettingsGroup.data,
        subtitle: l10n.settingsStorageSubtitle,
        keywords:
            '容量 空き容量 ストレージ 整理 ゴミ箱を空にする 全データを削除 初期化 リセット storage space erase reset',
        onTap: () => context.push('/storage'),
        detail: () => const StorageScreen(),
      ),
      (
        icon: Icons.font_download_outlined,
        title: l10n.settingsFontTitle,
        group: _SettingsGroup.appearance,
        subtitle: l10n.settingsFontSubtitle,
        keywords: 'フォント ttf otf font',
        onTap: () => context.push('/settings/fonts'),
        detail: () => const FontSettingsScreen(),
      ),
      (
        icon: Icons.lightbulb_outline,
        title: l10n.settingsTipsResetTitle,
        group: _SettingsGroup.data,
        subtitle: l10n.settingsTipsResetSubtitle,
        keywords: '説明 吹き出し ヒント もう一度 再表示 リセット tips hint reset',
        onTap: _resetFeatureTips,
        detail: null,
      ),
      (
        icon: Icons.bug_report_outlined,
        title: l10n.settingsErrorLogTitle,
        group: _SettingsGroup.data,
        subtitle: l10n.settingsErrorLogSubtitle,
        keywords: 'エラー 不具合 報告 ログ コピー error log bug report copy',
        onTap: () => context.push('/settings/error-log'),
        detail: () => const ErrorLogScreen(),
      ),
      (
        icon: Icons.support_agent_outlined,
        title: l10n.settingsSupportTitle,
        group: _SettingsGroup.data,
        subtitle: _supportEmail,
        keywords: 'サポート メール support contact help',
        onTap: _showSupport,
        detail: null,
      ),
      (
        // 評価の常設導線（所有者の決定、2026-12-24）。中立な文言で、
        // 高評価の依頼や報酬とは結び付けない。
        icon: Icons.star_outline,
        title: l10n.settingsRateAppTitle,
        group: _SettingsGroup.data,
        subtitle: l10n.settingsRateAppSubtitle,
        keywords: '評価 レビュー 星 ストア review rate rating store',
        onTap: _openStoreListingForReview,
        detail: null,
      ),
      (
        icon: Icons.person_remove_outlined,
        title: l10n.settingsAccountDeletionTitle,
        group: _SettingsGroup.data,
        subtitle: l10n.settingsAccountDeletionSubtitle,
        keywords: 'アカウント 退会 削除 delete account',
        onTap: _openAccountDeletion,
        detail: null,
      ),
    ];
    // 法務行も検索の対象にする。検索時は下部の法務シートが隠れるため、
    // 「プライバシー」「利用規約」で探しても 0 件になっていた。
    final legalEntries =
        <
          ({
            Key? key,
            IconData icon,
            String title,
            String keywords,
            void Function() onTap,
            Widget Function()? detail,
          })
        >[
          (
            key: null,
            icon: Icons.gavel_outlined,
            title: l10n.settingsTermsLicense,
            keywords: '利用規約 規約 ライセンス terms license',
            onTap: () => context.push('/settings/license'),
            detail: () => const LicenseScreen(),
          ),
          (
            key: null,
            icon: Icons.privacy_tip_outlined,
            title: l10n.privacyPolicyScreenTitle,
            keywords: 'プライバシー 個人情報 privacy policy',
            onTap: () => context.push('/settings/privacy-policy'),
            detail: () => const PrivacyPolicyScreen(),
          ),
          (
            key: const ValueKey('settingsCommerceDisclosureRow'),
            icon: Icons.storefront_outlined,
            title: l10n.settingsCommerceDisclosure,
            keywords: '特定商取引法 特商法 商取引 事業者 表示 commerce disclosure',
            onTap: _openCommerceDisclosure,
            detail: null,
          ),
        ];
    final filteredLegal = legalEntries
        .where(
          (e) =>
              _query.isNotEmpty &&
              (nameMatches(e.title, _query) || nameMatches(e.keywords, _query)),
        )
        .toList();
    final filtered = _query.isEmpty
        ? entries
        : entries
              .where(
                (e) =>
                    nameMatches(e.title, _query) ||
                    nameMatches(e.subtitle, _query) ||
                    nameMatches(e.keywords, _query),
              )
              .toList();
    final pc = isPcLayout(context);
    final selectedIndex = _selectedIndex ?? 0;
    final selectedEntry = _selectedIsLegal ? null : entries[selectedIndex];
    final selectedLegal = _selectedIsLegal ? legalEntries[selectedIndex] : null;
    final selectedTitle = selectedEntry?.title ?? selectedLegal!.title;
    final selectedDetail = selectedEntry?.detail ?? selectedLegal?.detail;
    // 初期表示（先頭の項目）でも、選んだときと同じくアイコンと説明を
    // 右側に出す（以前は題名と同名のボタンだけが出ていた）。
    final selectedIcon = selectedEntry?.icon;
    final selectedSubtitle = selectedEntry?.subtitle;
    final selectedAction = selectedEntry?.onTap ?? selectedLegal!.onTap;
    // PCの右側（ディテール）。子画面はそのまま埋め込む（戻る矢印は
    // 内側のNavigatorが1枚だけなので出ない）。埋め込めない項目は
    // 名前と説明と開くボタンを出す。
    final searchEmpty =
        _query.isNotEmpty && filtered.isEmpty && filteredLegal.isEmpty;
    final detailPane = searchEmpty
        ? Center(
            child: Text(
              l10n.settingsNoResults,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          )
        : selectedDetail != null
        ? EmbeddedDetailScope(
            child: Navigator(
              key: ValueKey('settingsDetail-$_selectedIsLegal-$selectedIndex'),
              onGenerateRoute: (_) =>
                  MaterialPageRoute<void>(builder: (_) => selectedDetail()),
            ),
          )
        : Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selectedIcon != null)
                      Icon(
                        selectedIcon,
                        size: 32,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    const SizedBox(height: 8),
                    Text(
                      selectedTitle,
                      textAlign: TextAlign.center,
                      style: localizedHeadingStyle(
                        context,
                        const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (selectedSubtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        selectedSubtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    FilledButton(
                      key: const Key('settingsDetailOpenButton'),
                      onPressed: selectedAction,
                      child: Text(selectedTitle),
                    ),
                  ],
                ),
              ),
            ),
          );
    final settingsList = filtered.isEmpty && filteredLegal.isEmpty
        ? Center(
            child: Text(
              l10n.settingsNoResults,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          )
        : ListView(
            // PCでは一覧のまわりと、まとまりどうしの空きを詰める。
            padding: pc
                ? const EdgeInsets.fromLTRB(10, 10, 10, 12)
                : const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              for (final (i, group) in [
                for (final g in _SettingsGroup.values)
                  if (filtered.any((e) => e.group == g)) g,
              ].indexed) ...[
                if (i > 0) SizedBox(height: pc ? 14 : 24),
                GroupedSheet(
                  title: group.title(l10n),
                  children: [
                    for (final e in filtered)
                      if (e.group == group)
                        SheetRow(
                          icon: e.icon,
                          title: e.title,
                          subtitle: e.subtitle,
                          selected: pc && e.title == selectedTitle,
                          trailing: pc && e.title == selectedTitle
                              ? Icon(
                                  Icons.check,
                                  color: AccentTextTheme.of(context),
                                )
                              : null,
                          showChevron: pc && e.title == selectedTitle
                              ? false
                              : null,
                          onTap: pc
                              ? () => _selectEntry(
                                  index: entries.indexOf(e),
                                  isLegal: false,
                                  detail: e.detail,
                                  action: e.onTap,
                                )
                              : e.onTap,
                        ),
                  ],
                ),
              ],
              if (_query.isEmpty) ...[
                SizedBox(height: pc ? 14 : 24),
                GroupedSheet(
                  children: [
                    for (final e in legalEntries)
                      SheetRow(
                        key: e.key,
                        icon: e.icon,
                        title: e.title,
                        selected: pc && e.title == selectedTitle,
                        trailing: pc && e.title == selectedTitle
                            ? Icon(
                                Icons.check,
                                color: AccentTextTheme.of(context),
                              )
                            : null,
                        showChevron: pc && e.title == selectedTitle
                            ? false
                            : null,
                        onTap: pc
                            ? () => _selectEntry(
                                index: legalEntries.indexOf(e),
                                isLegal: true,
                                detail: e.detail,
                                action: e.onTap,
                              )
                            : e.onTap,
                      ),
                  ],
                ),
              ],
              if (filteredLegal.isNotEmpty) ...[
                SizedBox(height: pc ? 14 : 24),
                GroupedSheet(
                  children: [
                    for (final e in filteredLegal)
                      SheetRow(
                        key: e.key,
                        icon: e.icon,
                        title: e.title,
                        selected: pc && e.title == selectedTitle,
                        trailing: pc && e.title == selectedTitle
                            ? Icon(
                                Icons.check,
                                color: AccentTextTheme.of(context),
                              )
                            : null,
                        showChevron: pc && e.title == selectedTitle
                            ? false
                            : null,
                        onTap: pc
                            ? () => _selectEntry(
                                index: legalEntries.indexOf(e),
                                isLegal: true,
                                detail: e.detail,
                                action: e.onTap,
                              )
                            : e.onTap,
                      ),
                  ],
                ),
              ],
            ],
          );
    return PcRailShell(
      current: PcDestination.settings,
      child: Scaffold(
        appBar: AppBar(
          // 履歴が無いとき（直接開いたとき）はホームへ戻れるようにする。
          leading: const FallbackBackButton(fallbackPath: '/home'),
          title: pc
              ? Row(
                  children: [
                    FitOrHideTitle(l10n.settingsScreenTitle),
                    const SizedBox(width: 12),
                    // 検索欄はPCでは常設。PC密度のAppBar（34px）に
                    // 収まる32px（以前は48pxで、ツールバーの高さに
                    // 切り取られていた）。
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: SizedBox(
                          height: 32,
                          child: TextField(
                            key: const Key('settingsSearchInput'),
                            controller: _searchController,
                            textAlignVertical: TextAlignVertical.center,
                            decoration: InputDecoration(
                              hintText: l10n.settingsSearchHint,
                              prefixIcon: const Icon(Icons.search, size: 16),
                              isDense: true,
                              border: const OutlineInputBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(16),
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : _showSearch
              ? TextField(
                  controller: _searchController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: l10n.settingsSearchHint,
                    border: InputBorder.none,
                  ),
                )
              : FitOrHideTitle(l10n.settingsScreenTitle),
          actions: [
            const HelpButton(),
            if (!pc)
              IconButton(
                icon: Icon(_showSearch ? Icons.close : Icons.search),
                tooltip: _showSearch ? l10n.commonClose : l10n.commonSearch,
                onPressed: () => setState(() {
                  _showSearch = !_showSearch;
                  if (!_showSearch) _searchController.clear();
                }),
              ),
          ],
        ),
        body: pc
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 360, child: settingsList),
                  const VerticalDivider(width: 1),
                  Expanded(child: detailPane),
                ],
              )
            : desktopCentered(context, settingsList),
      ),
    );
  }

  /// 言語コードから、その言語自身の表記による表示名を返す（言語名は
  /// 現在のUI言語に関わらず、その言語自身の文字で表示する。「日本語」
  /// 「English」「简体中文」「한국어」「繁體中文」「Français」「Español」）。
  static String _languageLabel(AppLocalizations l10n, String code) =>
      switch (code) {
        'ja' => l10n.settingsLanguageJapanese,
        'en' => l10n.settingsLanguageEnglish,
        'zh' => l10n.settingsLanguageChinese,
        'ko' => l10n.settingsLanguageKorean,
        'zh_Hant' => l10n.settingsLanguageTraditionalChinese,
        'fr' => l10n.settingsLanguageFrench,
        'es' => l10n.settingsLanguageSpanish,
        _ => code,
      };

  /// 言語の名前を、その言語の本文の書体で描く書式。
  static TextStyle _languageNameStyle(String code) {
    final locale = localeFromLanguageCode(code);
    return TextStyle(
      fontFamily: bodyFontFamilyFor(locale),
      fontFamilyFallback: bodyFontFallbackFor(locale),
    );
  }

  /// 一覧のダイアログの選択肢：名前と、選んでいるものだけ右端の印。
  static Widget _checkedOption(
    BuildContext dialogContext, {
    required bool selected,
    required Widget child,
  }) => Semantics(
    selected: selected,
    child: Row(
      children: [
        Expanded(child: child),
        if (selected)
          Icon(Icons.check, size: 20, color: AccentTextTheme.of(dialogContext))
        else
          const SizedBox(width: 20),
      ],
    ),
  );

  void _showWatermarkSetting() {
    if (!context.read<PremiumService>().isFeatureAvailable(
      PremiumFeature.watermark,
    )) {
      showPremiumBanner(context, feature: PremiumFeature.watermark);
      return;
    }
    context.push('/settings/watermark');
  }

  void _showBasicSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // つかんで閉じられることが分かるようドラッグハンドルを出す。
      showDragHandle: true,
      builder: (ctx) => ScrollableSheetBody(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _BasicSettingsBody(onClose: () => Navigator.pop(ctx)),
        ),
      ),
    );
  }
}

/// 基本設定（FPS・言語・描画領域初期値）。スマホでは下シート、PCの
/// マスター・ディテールでは右ペインへ直接埋め込む（以前は右ペインに
/// 同名ボタンだけが出て二段構えだった。2026-12-21 Windows監査M3）。
class _BasicSettingsScreen extends StatelessWidget {
  const _BasicSettingsScreen();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: FitOrHideTitle(l10n.settingsBasicTitle)),
      body: desktopCentered(
        context,
        SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: const _BasicSettingsBody(),
        ),
      ),
    );
  }
}

class _BasicSettingsBody extends StatefulWidget {
  const _BasicSettingsBody({this.onClose});

  /// シートで開いたときの閉じるボタン（埋め込みでは出さない）。
  final VoidCallback? onClose;

  @override
  State<_BasicSettingsBody> createState() => _BasicSettingsBodyState();
}

class _BasicSettingsBodyState extends State<_BasicSettingsBody> {
  bool? _enabled;
  double? _scale;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final l10n = AppLocalizations.of(context)!;
    final enabled = _enabled ?? settings.defaultDrawingAreaEnabled;
    final scale = _scale ?? settings.defaultDrawingAreaScale;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 埋め込み時はAppBarの題名と重なるため、シートのときだけ出す。
        if (widget.onClose != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.settingsBasicSheetTitle,
                    style: settingsSheetTitleStyle(context),
                  ),
                ),
                if (widget.onClose != null)
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: l10n.commonClose,
                    onPressed: widget.onClose,
                  ),
              ],
            ),
          ),
        SettingsValueTile(
          title: l10n.settingsDefaultFps,
          subtitle: l10n.settingsDefaultFpsSubtitle,
          value: l10n.pcStatusFps(settings.defaultFps),
          onTap: () async {
            final selected = await showDialog<int>(
              context: context,
              builder: (dctx) => SimpleDialog(
                title: Text(l10n.settingsDefaultFps),
                children: [
                  for (final fps in const [8, 12, 24])
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(dctx, fps),
                      child: _SettingsScreenState._checkedOption(
                        dctx,
                        selected: settings.defaultFps == fps,
                        child: Text(l10n.pcStatusFps(fps)),
                      ),
                    ),
                ],
              ),
            );
            if (selected != null) await settings.setDefaultFps(selected);
          },
        ),
        SettingsValueTile(
          title: l10n.settingsLanguage,
          value: _SettingsScreenState._languageLabel(l10n, settings.language),
          onTap: () async {
            const languages = <String>[
              'ja',
              'en',
              'zh',
              'ko',
              'zh_Hant',
              'fr',
              'es',
            ];
            final selected = await showDialog<String>(
              context: context,
              builder: (dctx) => SimpleDialog(
                title: Text(l10n.settingsLanguage),
                children: [
                  for (final code in languages)
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(dctx, code),
                      child: _SettingsScreenState._checkedOption(
                        dctx,
                        selected: settings.language == code,
                        child: Text(
                          _SettingsScreenState._languageLabel(l10n, code),
                          style: _SettingsScreenState._languageNameStyle(code),
                        ),
                      ),
                    ),
                ],
              ),
            );
            if (selected != null) await settings.setLanguage(selected);
          },
        ),
        const Divider(height: 25, indent: 16, endIndent: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            l10n.settingsDrawingAreaTitle,
            style: localizedHeadingStyle(
              context,
              const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: messageText(
            l10n.settingsDrawingAreaHint,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        SwitchListTile(
          title: Text(l10n.settingsDrawingAreaWiden),
          value: enabled,
          onChanged: (v) {
            setState(() => _enabled = v);
            settings.setDefaultDrawingArea(enabled: v, scale: scale);
          },
        ),
        if (enabled)
          LabeledSlider(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            label: l10n.settingsDrawingAreaScale,
            min: 1.0,
            max: 10.0,
            value: scale,
            divisions: 18,
            step: 0.5,
            isInt: false,
            sliderLabel: l10n.settingsScaleValue(scale.toStringAsFixed(1)),
            valueText: l10n.settingsScaleValue(scale.toStringAsFixed(1)),
            onChanged: (v) {
              setState(() => _scale = v);
              settings.setDefaultDrawingArea(enabled: enabled, scale: v);
            },
          ),
      ],
    );
  }
}

/// 設定の一覧のまとまり（上から並べる順）。
enum _SettingsGroup {
  general,
  drawing,
  appearance,
  data;

  String title(AppLocalizations l10n) => switch (this) {
    general => l10n.settingsGroupGeneral,
    drawing => l10n.settingsGroupDrawing,
    appearance => l10n.settingsGroupAppearance,
    data => l10n.settingsGroupDataSupport,
  };
}
