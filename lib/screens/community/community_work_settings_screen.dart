import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../config/signal_colors.dart';
import '../../l10n/community_work_metadata_labels.dart';
import '../../models/community_orientation.dart';
import '../../models/community_work.dart';
import '../../services/community_service.dart';
import '../../widgets/ad_banner_mock_widget.dart';
import '../../widgets/responsive.dart';
import 'community_error_text.dart';
import 'community_work_youtube_settings_screen.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/dispose_on_unmount.dart';
import '../../widgets/typing_dialog_inset.dart';
import 'widgets/community_orientation_switch.dart';
import 'widgets/community_work_counts.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/icon_notice.dart';

/// Per-work owner settings. NIARIM visibility and AI disclosure use the
/// authenticated NIARIM API; the YouTube settings of the video open their
/// own screen ([CommunityWorkYoutubeSettingsScreen]), and deleting the video
/// is left to YouTube Studio.
class CommunityWorkSettingsScreen extends StatelessWidget {
  const CommunityWorkSettingsScreen({
    super.key,
    required this.workId,
    this.youtubePrivacyStatus,
    this.goneOnYoutube = false,
  });

  final String workId;
  final String? youtubePrivacyStatus;

  /// YouTube said the video does not exist; the server removes the work
  /// from the plaza a day or more later.
  final bool goneOnYoutube;

  @override
  Widget build(BuildContext context) {
    final service = context.watch<CommunityService>();
    return _CommunityWorkSettingsBody(
      key: ValueKey((workId, service.currentUserId, service.accountRevision)),
      workId: workId,
      youtubePrivacyStatus: youtubePrivacyStatus,
      goneOnYoutube: goneOnYoutube,
    );
  }
}

/// Pending controls and callbacks belong to exactly one account revision.
/// Replacing this body disposes stale operations even after an A→B→A switch.
class _CommunityWorkSettingsBody extends StatefulWidget {
  const _CommunityWorkSettingsBody({
    super.key,
    required this.workId,
    this.youtubePrivacyStatus,
    this.goneOnYoutube = false,
  });
  final String workId;
  final String? youtubePrivacyStatus;
  final bool goneOnYoutube;
  @override
  State<_CommunityWorkSettingsBody> createState() =>
      _CommunityWorkSettingsScreenState();
}

class _CommunityWorkSettingsScreenState
    extends State<_CommunityWorkSettingsBody> {
  final _dialogs = <Route<dynamic>>{};

  Future<T?> _showOwnerDialog<T>({
    required BuildContext context,
    required WidgetBuilder builder,
  }) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<T>(
      context: context,
      builder: builder,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    );
    _dialogs.add(route);
    try {
      return await navigator.push(route);
    } finally {
      _dialogs.remove(route);
    }
  }

  @override
  void dispose() {
    for (final route in _dialogs.toList()) {
      final navigator = route.navigator;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator != null && navigator.mounted && route.isActive) {
          navigator.removeRoute(route);
        }
      });
    }
    super.dispose();
  }

  bool _busy = false;

  /// What YouTube showed for the video when the list was read, or after the
  /// owner changed its settings here.
  late String? _youtubePrivacyStatus = widget.youtubePrivacyStatus;
  late bool _goneOnYoutube = widget.goneOnYoutube;

  Future<void> _openYoutubeSettings(CommunityWork work) async {
    if (_busy) return;
    final saved = await Navigator.of(context)
        .push<CommunityYoutubeSettingsSaved>(
          adMockMaterialPageRoute<CommunityYoutubeSettingsSaved>(
            builder: (_) => CommunityWorkYoutubeSettingsScreen(workId: work.id),
          ),
        );
    final reply = saved?.work;
    if (!mounted || reply == null) return;
    setState(() {
      _youtubePrivacyStatus = reply.youtubePrivacyStatus;
      _goneOnYoutube = reply.youtubeGoneAt != null;
    });
  }

  Future<void> _editMetadata(CommunityWork work) async {
    if (_busy) return;
    final service = context.read<CommunityService>();
    final labels = CommunityWorkMetadataLabels.of(context);
    setState(() => _busy = true);
    try {
      final metadata = service.api == null
          ? <String, dynamic>{'title': work.title, 'description': ''}
          : await service.api!.workMetadata(work.id);
      if (!mounted || !service.isOwnWork(work)) return;
      // Disposed by DisposeOnUnmount once the dialog is gone: its fields
      // still use them while it closes (the keyboard closing with it lays
      // them out again).
      final titleController = TextEditingController(
        text: metadata['title'] as String? ?? work.title,
      );
      final descriptionController = TextEditingController(
        text: metadata['description'] as String? ?? '',
      );
      final formKey = GlobalKey<FormState>();
      final saved = await _showOwnerDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => DisposeOnUnmount(
          controller: titleController,
          builder: (_) => DisposeOnUnmount(
            controller: descriptionController,
            // 閉じるときに未保存変更の破棄確認は出さない（ユーザー決定）。
            builder: (_) => AlertDialog(
              insetPadding: typingDialogInsetPadding(dialogContext),
              title: Text(labels.edit),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          key: const Key('communityWorkSettingsTitleInput'),
                          controller: titleController,
                          maxLength: 100,
                          decoration: InputDecoration(
                            labelText: labels.title,
                            border: const OutlineInputBorder(),
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? labels.title
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const Key(
                            'communityWorkSettingsDescriptionInput',
                          ),
                          controller: descriptionController,
                          minLines: 2,
                          maxLines: 6,
                          maxLength: 2000,
                          decoration: InputDecoration(
                            labelText: labels.description,
                            hintText: labels.descriptionHint,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        Text(
                          labels.info,
                          style: Theme.of(dialogContext).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(AppLocalizations.of(dialogContext)!.commonCancel),
                ),
                FilledButton(
                  key: const Key('communityWorkSettingsMetadataSave'),
                  onPressed: () {
                    if (formKey.currentState?.validate() != true) return;
                    Navigator.pop(dialogContext, {
                      'title': titleController.text.trim(),
                      'description': descriptionController.text.trim(),
                    });
                  },
                  child: Text(AppLocalizations.of(dialogContext)!.commonSave),
                ),
              ],
            ),
          ),
        ),
      );
      if (saved == null || !mounted) return;
      await service.updateOwnWorkMetadata(
        work.id,
        title: saved['title']!,
        description: saved['description']!,
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(labels.saved)));
      }
    } on CommunityAccountChangedException {
      // Owner/account changed while the editor was open.
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editTag(CommunityWork work, {String? original}) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<CommunityService>();
    var entered = original ?? '';
    final tag = await _showOwnerDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: typingDialogInsetPadding(dialogContext),
        title: Text(
          original == null
              ? l10n.communityAddTagDialogTitle
              : l10n.communityWorkEditTag,
        ),
        content: TextFormField(
          key: const Key('communityWorkTagInput'),
          autofocus: true,
          initialValue: entered,
          maxLength: 30,
          decoration: InputDecoration(hintText: l10n.communityAddTagDialogHint),
          onChanged: (value) => entered = value,
          onFieldSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('communityWorkTagSave'),
            onPressed: () => Navigator.pop(dialogContext, entered),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    final next = tag?.trim();
    if (!mounted || next == null || next.isEmpty || next == original) return;
    if (service.byId(work.id)?.tags.contains(next) == true) return;
    if (next.characters.length > 30) return;
    if (original == null &&
        work.tags.length >= CommunityService.maxTagsPerWork) {
      _showError(
        StateError(
          l10n.communityErrorTagLimitExceeded(CommunityService.maxTagsPerWork),
        ),
      );
      return;
    }
    if (CommunityService.tagContainsNgWord(next, work.tagNgWords)) {
      _showError(
        StateError(
          AppLocalizations.of(context)!.communityErrorTagNgWordBlocked,
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      // The existing API implements add/remove as separate, conditional
      // operations. Roll back the old tag if the replacement is rejected.
      if (original != null &&
          await service.removeTag(work.id, original) != true) {
        _showError(
          service.lastError ?? StateError(l10n.communityWorkTagChangeFailed),
        );
        return;
      }
      if (!mounted) return;
      final added = await service.addTag(work.id, next);
      if (!mounted) return;
      if (added != true) {
        if (original != null) await service.addTag(work.id, original);
        _showError(
          service.lastError ?? StateError(l10n.communityWorkTagChangeFailed),
        );
      }
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 作品詳細と同じ確認を出してからタグを削除する（確認なしの即実行だと
  /// 誤って押したときに取り消せない）。
  Future<void> _confirmRemoveTag(CommunityWork work, String tag) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.communityTagDeleteConfirm),
        content: Text(tag),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: warningFilledButtonStyle(ctx),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      await _changeTag(work, tag, remove: true);
    }
  }

  Future<void> _changeTag(
    CommunityWork work,
    String tag, {
    required bool remove,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final service = context.read<CommunityService>();
      final done = remove
          ? await service.removeTag(work.id, tag)
          : await service.toggleTagLock(work.id, tag);
      if (done != true && mounted) {
        _showError(
          service.lastError ??
              StateError(
                AppLocalizations.of(context)!.communityWorkTagChangeFailed,
              ),
        );
      }
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Registers one tag NG word on this work. Matching tags already on
  /// the work come off at once (the hint above the list says so), so
  /// there is no separate confirmation.
  Future<void> _addTagNgWord(CommunityWork work) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<CommunityService>();
    var entered = '';
    final word = await _showOwnerDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: typingDialogInsetPadding(dialogContext),
        title: Text(l10n.communityAddTagNgWordDialogTitle),
        content: TextFormField(
          key: const Key('communityWorkTagNgWordInput'),
          autofocus: true,
          maxLength: 30,
          decoration: InputDecoration(
            hintText: l10n.communityAddTagNgWordDialogHint,
          ),
          onChanged: (value) => entered = value,
          onFieldSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const Key('communityWorkTagNgWordSave'),
            onPressed: () => Navigator.pop(dialogContext, entered),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    final next = word == null
        ? null
        : CommunityService.normalizeTagNgWord(word);
    if (!mounted || next == null || next.isEmpty) return;
    if (next.characters.length > 30) return;
    setState(() => _busy = true);
    try {
      final done = await service.addTagNgWord(work.id, next);
      if (done != true && mounted) {
        _showError(
          service.lastError ??
              StateError(l10n.communityWorkTagNgWordChangeFailed),
        );
      }
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmRemoveTagNgWord(CommunityWork work, String word) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.communityRemoveTagNgWordConfirm),
        content: Text(word),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: warningFilledButtonStyle(ctx),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _busy) return;
    setState(() => _busy = true);
    try {
      final service = context.read<CommunityService>();
      final done = await service.removeTagNgWord(work.id, word);
      if (done != true && mounted) {
        _showError(
          service.lastError ??
              StateError(l10n.communityWorkTagNgWordChangeFailed),
        );
      }
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l10n.communityMyWorksOperationFailed(communityErrorText(l10n, error)),
        ),
      ),
    );
  }

  Future<void> _changeVisibility(CommunityWork work, bool published) async {
    if (_busy) return;
    if (published && _youtubePrivacyStatus == 'deleted') {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.communityMyWorksDeletedCannotPublish)),
      );
      return;
    }
    if (published && _goneOnYoutube) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.communityMyWorksGoneOnYoutubeNotice)),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<CommunityService>().setNiarimVisibility(
        work.id,
        published,
      );
    } on CommunityAccountChangedException {
      // The owner changed while this request was in flight.
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeAiFlag(CommunityWork work, bool value) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await context.read<CommunityService>().setAiImageVideoDisclosure(
        work.id,
        value,
      );
    } on CommunityAccountChangedException {
      // Do not apply a result to a new account.
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 作品広場の横画面・縦画面のどちらに出すかを選び直す（投稿のときに
  /// 間違えた側を直す）。
  Future<void> _changeOrientation(CommunityWork work, bool isShort) async {
    if (_busy || work.isShort == isShort) return;
    setState(() => _busy = true);
    try {
      await context.read<CommunityService>().setWorkOrientation(
        work.id,
        isShort,
      );
    } on CommunityAccountChangedException {
      // Do not apply a result to a new account.
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openYoutubeStudio(String videoId) async {
    final uri = Uri.parse(
      'https://studio.youtube.com/video/${Uri.encodeComponent(videoId)}/edit',
    );
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.communityMyWorksYoutubeOpenFailed,
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.communityMyWorksYoutubeOpenFailed,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final service = context.watch<CommunityService>();
    final work = service.byId(widget.workId);
    final ownWork = work != null && service.isOwnWork(work);
    final cannotPublish = _youtubePrivacyStatus == 'deleted' || _goneOnYoutube;
    return Scaffold(
      appBar: AppBar(title: FitOrHideTitle(l10n.communityMyWorksSettingsTitle)),
      body: desktopCentered(
        context,
        work == null
            ? Center(child: Text(l10n.communityEmptyState))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Text(
                    work.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.communityYoutubeVideoIdLabel(work.id),
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  if (ownWork && !cannotPublish && !work.isUnavailable) ...[
                    const SizedBox(height: 6),
                    CommunityWorkCounts(work: work),
                  ],
                  if (ownWork && _goneOnYoutube) ...[
                    const SizedBox(height: 12),
                    IconNotice.caution(
                      l10n.communityMyWorksGoneOnYoutubeNotice,
                      key: const Key('communityWorkSettingsGoneOnYoutube'),
                      icon: Icons.search_off,
                    ),
                  ],
                  const SizedBox(height: 18),
                  // 設定はほかの画面と同じ細い縁の面（GroupedSheet）に並べる。
                  GroupedSheet(
                    children: [
                      ListTile(
                        key: const Key('communityWorkSettingsEditMetadata'),
                        leading: const Icon(Icons.edit_note_outlined),
                        title: Text(
                          CommunityWorkMetadataLabels.of(context).edit,
                        ),
                        subtitle: Text(
                          CommunityWorkMetadataLabels.of(context).info,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: ownWork && !_busy
                            ? () => _editMetadata(work)
                            : null,
                      ),
                      ListTile(
                        key: const Key('communityWorkSettingsYoutubeSettings'),
                        leading: const Icon(Icons.smart_display_outlined),
                        title: Text(l10n.communityWorkYoutubeSettingsTitle),
                        subtitle: Text(
                          l10n.communityWorkYoutubeSettingsRowHelp,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap:
                            service.api == null ||
                                !ownWork ||
                                _busy ||
                                _youtubePrivacyStatus == 'deleted'
                            ? null
                            : () => _openYoutubeSettings(work),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GroupedSheet(
                    children: [
                      SheetSwitchRow(
                        tileKey: const Key('communityWorkSettingsVisibility'),
                        title: l10n.communityMyWorksPublishInNiarim,
                        subtitle: l10n.communityVisibilityCardTitle,
                        value: work.isNiarimPublished,
                        onChanged:
                            !ownWork ||
                                _busy ||
                                (cannotPublish && !work.isNiarimPublished)
                            ? null
                            : (value) => _changeVisibility(work, value),
                      ),
                      // 投稿の画面と同じスイッチ（以前はここだけチェックボックス
                      // で、同じ面の「作品広場で公開」と操作の形が違った）。
                      SheetSwitchRow(
                        tileKey: const Key('communityWorkSettingsAiFlag'),
                        title: l10n.communityContainsGenerativeAiImageVideo,
                        subtitle:
                            l10n.communityContainsGenerativeAiImageVideoHelp,
                        value: work.containsGenerativeAiImageOrVideo,
                        onChanged: !ownWork || _busy
                            ? null
                            : (value) => _changeAiFlag(work, value),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GroupedSheet(
                    children: [
                      Padding(
                        key: const Key('communityWorkSettingsOrientation'),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.communityOrientationTitle,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            wordsText(
                              context,
                              l10n.communityOrientationHelp,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 8),
                            CommunityOrientationSwitch(
                              keyPrefix: 'communityWorkOrientation',
                              padding: EdgeInsets.zero,
                              value: work.isShort
                                  ? CommunityOrientation.portrait
                                  : CommunityOrientation.landscape,
                              onChanged: !ownWork || _busy
                                  ? null
                                  : (side) => _changeOrientation(
                                      work,
                                      side.isPortrait,
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GroupedSheet(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.communityWorkTagsTitle,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.communityWorkTagsHint,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                            for (final tag in work.tags)
                              Row(
                                key: ValueKey('communityWorkTag-$tag'),
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      key: ValueKey(
                                        'communityWorkTagText-$tag',
                                      ),
                                      onTap:
                                          ownWork &&
                                              !_busy &&
                                              !work.lockedTags.contains(tag)
                                          ? () => _editTag(work, original: tag)
                                          : null,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        child: Text(
                                          tag,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    key: ValueKey('communityWorkTagEdit-$tag'),
                                    tooltip: l10n.commonEdit,
                                    onPressed:
                                        ownWork &&
                                            !_busy &&
                                            !work.lockedTags.contains(tag)
                                        ? () => _editTag(work, original: tag)
                                        : null,
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    key: ValueKey('communityWorkTagLock-$tag'),
                                    tooltip: work.lockedTags.contains(tag)
                                        ? l10n.communityTagUnlockTooltip
                                        : l10n.communityTagLockTooltip,
                                    onPressed: ownWork && !_busy
                                        ? () => _changeTag(
                                            work,
                                            tag,
                                            remove: false,
                                          )
                                        : null,
                                    icon: Icon(
                                      work.lockedTags.contains(tag)
                                          ? Icons.lock
                                          : Icons.lock_open_outlined,
                                    ),
                                  ),
                                  IconButton(
                                    key: ValueKey(
                                      'communityWorkTagDelete-$tag',
                                    ),
                                    tooltip: l10n.communityRemoveTagTooltip,
                                    onPressed:
                                        ownWork &&
                                            !_busy &&
                                            !work.lockedTags.contains(tag)
                                        ? () => _confirmRemoveTag(work, tag)
                                        : null,
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            TextButton.icon(
                              key: const Key('communityWorkTagAdd'),
                              onPressed:
                                  ownWork &&
                                      !_busy &&
                                      work.tags.length <
                                          CommunityService.maxTagsPerWork
                                  ? () => _editTag(work)
                                  : null,
                              icon: const Icon(Icons.add),
                              label: Text(l10n.communityAddTagButton),
                            ),
                            const Divider(height: 32),
                            Text(
                              l10n.communityWorkTagNgWordsTitle,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.communityWorkTagNgWordsHint(
                                CommunityService.maxTagNgWordsPerWork,
                              ),
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                            if (work.tagNgWords.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(
                                  l10n.communityWorkTagNgWordsEmpty,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            for (final word in work.tagNgWords)
                              Row(
                                key: ValueKey('communityWorkTagNgWord-$word'),
                                children: [
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      child: Text(
                                        word,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    key: ValueKey(
                                      'communityWorkTagNgWordDelete-$word',
                                    ),
                                    tooltip:
                                        l10n.communityRemoveTagNgWordTooltip,
                                    onPressed: ownWork && !_busy
                                        ? () => _confirmRemoveTagNgWord(
                                            work,
                                            word,
                                          )
                                        : null,
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            TextButton.icon(
                              key: const Key('communityWorkTagNgWordAdd'),
                              onPressed:
                                  ownWork &&
                                      !_busy &&
                                      work.tagNgWords.length <
                                          CommunityService.maxTagNgWordsPerWork
                                  ? () => _addTagNgWord(work)
                                  : null,
                              icon: const Icon(Icons.add),
                              label: Text(l10n.communityAddTagNgWordButton),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    key: const Key('communityWorkSettingsYoutubeStudio'),
                    onPressed: service.api == null || !ownWork
                        ? null
                        : () => _openYoutubeStudio(work.id),
                    icon: const Icon(Icons.open_in_new),
                    label: Text(l10n.communityMyWorksOpenYoutubeStudio),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.communityMyWorksYoutubeStudioHelp,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
      ),
    );
  }
}
