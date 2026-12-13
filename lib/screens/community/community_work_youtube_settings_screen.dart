import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/community_post_visibility_labels.dart';
import '../../l10n/community_work_metadata_labels.dart';
import '../../services/api/niarim_api_exception.dart';
import '../../services/api/niarim_api_models.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/youtube_thumbnail_service.dart';
import '../../services/youtube_video_edit_service.dart';
import '../../utils/app_error_reporter.dart';
import '../../utils/youtube_quota_day.dart';
import '../../widgets/bottom_action_bar.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/keep_together_text.dart' show wordsText;
import '../../widgets/responsive.dart';
import '../../widgets/unsaved_changes_guard.dart';
import 'community_error_text.dart';
import 'widgets/community_thumbnail_placeholder.dart';

/// What [CommunityWorkYoutubeSettingsScreen] gives back once the owner's
/// changes are on YouTube: the server's copy of the work after it read the
/// video again, or null when that read-back failed (the daily check then
/// files the work by what YouTube shows).
class CommunityYoutubeSettingsSaved {
  const CommunityYoutubeSettingsSaved(this.work);
  final ApiWork? work;
}

/// The shortest time from now to a scheduled publication (as when posting).
const _minimumScheduleLead = Duration(minutes: 2);

/// The largest custom thumbnail sent to YouTube, in megabytes (as when
/// posting).
const _maxThumbnailMegabytes = 10;

/// Changes the settings of the owner's posted video on YouTube from the
/// app: the YouTube title and description, the visibility (public,
/// unlisted, private, or private until a release time), the two
/// declarations YouTube asks about and the thumbnail (owner's decision,
/// 2026-12-06: everything chosen when posting can be changed afterwards).
///
/// YouTube is called with the owner's own Google sign-in (the
/// `youtube.force-ssl` permission, asked for when this screen opens). The
/// server first takes the quota for the change from the day's shared
/// YouTube budget, and afterwards reads the video again so the plaza shows
/// the new visibility at once.
class CommunityWorkYoutubeSettingsScreen extends StatefulWidget {
  const CommunityWorkYoutubeSettingsScreen({
    super.key,
    required this.workId,
    this.createYoutubeClient,
  });

  /// The work's ID, which is its YouTube video ID.
  final String workId;

  /// The HTTP client the YouTube calls use (tests answer for YouTube).
  final http.Client Function()? createYoutubeClient;

  @override
  State<CommunityWorkYoutubeSettingsScreen> createState() =>
      _CommunityWorkYoutubeSettingsScreenState();
}

enum _Problem {
  /// No sign-in with the permission to change videos, or YouTube said the
  /// signed-in account may not change this video.
  permission,
  notFound,
  rejected,
  quota,
  loadFailed,
  saveFailed,
}

class _CommunityWorkYoutubeSettingsScreenState
    extends State<CommunityWorkYoutubeSettingsScreen> {
  late final http.Client _client =
      widget.createYoutubeClient?.call() ?? http.Client();
  late final YoutubeVideoEditService _edit = YoutubeVideoEditService(
    client: _client,
  );
  late final YoutubeThumbnailService _thumbnails = YoutubeThumbnailService(
    client: _client,
  );
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();

  YoutubeVideoSettings? _settings;
  String? _token;
  bool _loading = true;
  bool _saving = false;
  bool _discardPromptOpen = false;
  _Problem? _loadProblem;

  /// Why the last save did not happen, shown above the save button.
  String? _saveProblem;
  List<String> _saveProblemKeep = const [];

  String _visibility = 'unlisted';
  DateTime? _publishAt;
  bool? _synthetic;
  bool _kids = false;
  File? _thumbnail;

  @override
  void initState() {
    super.initState();
    // Opening this screen is the owner's tap, so Google may ask for the
    // permission here.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _client.close();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadProblem = null;
    });
    final auth = context.read<GoogleAuthService>();
    try {
      final token = await auth.youtubeManageAccessToken(
        promptIfNecessary: true,
      );
      if (!mounted) return;
      if (token == null || token.isEmpty) {
        setState(() {
          _loading = false;
          _loadProblem = _Problem.permission;
        });
        return;
      }
      final settings = await _edit.read(
        videoId: widget.workId,
        accessToken: token,
      );
      if (!mounted) return;
      _title.text = settings.title;
      _description.text = settings.description;
      setState(() {
        _token = token;
        _settings = settings;
        _visibility = settings.visibility;
        _publishAt = settings.publishAt;
        _synthetic = settings.containsSyntheticMedia;
        _kids = settings.madeForKids;
        _thumbnail = null;
        _loading = false;
      });
    } on Object catch (error, stack) {
      AppErrorReporter.record(error, stack);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadProblem = switch (error) {
          GoogleSignInException() => _Problem.permission,
          YoutubeVideoEditException(problem: final problem) =>
            switch (problem) {
              YoutubeVideoEditProblem.notFound => _Problem.notFound,
              YoutubeVideoEditProblem.permission => _Problem.permission,
              YoutubeVideoEditProblem.quota => _Problem.quota,
              YoutubeVideoEditProblem.rejected ||
              YoutubeVideoEditProblem.unexpected => _Problem.loadFailed,
            },
          _ => _Problem.loadFailed,
        };
      });
    }
  }

  /// Whether anything `videos.update` carries has changed. A thumbnail
  /// alone is not sent through it: the update replaces the whole snippet
  /// and status with what this screen read when it opened, so sending it
  /// for a thumbnail-only change would spend the quota and overwrite any
  /// edit made on YouTube since.
  bool get _settingsChanged {
    final settings = _settings;
    if (settings == null) return false;
    return _title.text.trim() != settings.title ||
        _description.text != settings.description ||
        _visibility != settings.visibility ||
        (_visibility == 'scheduled' && _publishAt != settings.publishAt) ||
        _synthetic != settings.containsSyntheticMedia ||
        _kids != settings.madeForKids;
  }

  bool get _changed => _settingsChanged || _thumbnail != null;

  ({String text, List<String> keep}) _problemText(
    AppLocalizations l10n,
    _Problem problem,
  ) {
    switch (problem) {
      case _Problem.permission:
        return (text: l10n.communityWorkYoutubeSettingsNoPermission, keep: []);
      case _Problem.notFound:
        return (text: l10n.communityWorkYoutubeSettingsNotFound, keep: []);
      case _Problem.rejected:
        return (text: l10n.communityWorkYoutubeSettingsRejected, keep: []);
      case _Problem.quota:
        final shown = postQuotaResetLabels(
          l10n.localeName,
          nextYoutubeQuotaReset(DateTime.now()).toLocal(),
        );
        return (
          text: l10n.communityWorkYoutubeSettingsQuota(shown.date, shown.time),
          keep: [shown.date, shown.time],
        );
      case _Problem.loadFailed:
        return (text: l10n.communityWorkYoutubeSettingsLoadFailed, keep: []);
      case _Problem.saveFailed:
        return (text: l10n.communityWorkYoutubeSettingsSaveFailed, keep: []);
    }
  }

  void _showSaveProblem(AppLocalizations l10n, _Problem problem) {
    final shown = _problemText(l10n, problem);
    setState(() {
      _saving = false;
      _saveProblem = shown.text;
      _saveProblemKeep = shown.keep;
    });
  }

  Future<void> _pickSchedule() async {
    if (_saving) return;
    final now = DateTime.now();
    final initial = _publishAt?.toLocal() ?? now.add(const Duration(hours: 1));
    final day = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (!mounted || day == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted || time == null) return;
    final chosen = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    );
    if (!chosen.isAfter(DateTime.now().add(_minimumScheduleLead))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            )!.communityPostScheduleTooSoon(_minimumScheduleLead.inMinutes),
          ),
        ),
      );
      return;
    }
    setState(() {
      _visibility = 'scheduled';
      _publishAt = chosen;
      _saveProblem = null;
    });
  }

  Future<void> _pickThumbnail() async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final choice = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png'],
      );
      final path = choice?.files.single.path;
      if (path == null || !mounted) return;
      final lower = path.toLowerCase();
      if (!lower.endsWith('.png') &&
          !lower.endsWith('.jpg') &&
          !lower.endsWith('.jpeg')) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.communityPostThumbnailWrongFormat)),
        );
        return;
      }
      final file = File(path);
      final length = await file.length();
      if (!mounted) return;
      if (length == 0 || length > _maxThumbnailMegabytes * 1024 * 1024) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              l10n.communityPostThumbnailTooLarge(_maxThumbnailMegabytes),
            ),
          ),
        );
        return;
      }
      setState(() {
        _thumbnail = file;
        _saveProblem = null;
      });
    } on Object catch (error, stack) {
      // The OS's text of the exception is kept in the error log, not shown.
      AppErrorReporter.record(error, stack);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.communityPostThumbnailPickFailed)),
        );
      }
    }
  }

  Future<void> _save() async {
    final settings = _settings;
    final token = _token;
    if (settings == null || token == null || _saving || !_changed) return;
    final l10n = AppLocalizations.of(context)!;
    if (_form.currentState?.validate() != true) return;
    final publishAt = _publishAt;
    if (_visibility == 'scheduled' &&
        (publishAt == null ||
            !publishAt.isAfter(DateTime.now().add(_minimumScheduleLead)))) {
      setState(() {
        _saveProblem = publishAt == null
            ? l10n.communityPostScheduleUnset
            : l10n.communityPostScheduleTooSoon(_minimumScheduleLead.inMinutes);
        _saveProblemKeep = const [];
      });
      return;
    }
    setState(() {
      _saving = true;
      _saveProblem = null;
    });
    final community = context.read<CommunityService>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final thumbnail = _thumbnail;

    // 1. The day's YouTube quota for this change.
    try {
      await community.reserveYoutubeEdit(
        widget.workId,
        thumbnail: thumbnail != null,
      );
    } on CommunityAccountChangedException {
      if (mounted) setState(() => _saving = false);
      return;
    } on NiarimApiException catch (error, stack) {
      // A server from before this screen has no such route (404 with no
      // code): YouTube is then called without the reservation.
      final routeMissing = error.isNotFound && error.code == null;
      if (!routeMissing) {
        AppErrorReporter.record(error, stack);
        if (!mounted) return;
        if (error.code == 'YOUTUBE_CHECK_PAUSED') {
          _showSaveProblem(l10n, _Problem.quota);
        } else {
          setState(() {
            _saving = false;
            _saveProblem = communityErrorText(l10n, error);
            _saveProblemKeep = const [];
          });
        }
        return;
      }
    } on Object catch (error, stack) {
      AppErrorReporter.record(error, stack);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveProblem = communityErrorText(l10n, error);
        _saveProblemKeep = const [];
      });
      return;
    }

    // 2. The video's settings on YouTube (skipped for a thumbnail alone).
    try {
      if (_settingsChanged) {
        await _edit.update(
          videoId: widget.workId,
          accessToken: token,
          original: settings,
          title: _title.text.trim(),
          description: _description.text,
          visibility: _visibility,
          publishAt: _visibility == 'scheduled' ? publishAt : null,
          containsSyntheticMedia: _synthetic,
          madeForKids: _kids,
        );
      }
    } on Object catch (error, stack) {
      AppErrorReporter.record(error, stack);
      if (!mounted) return;
      _showSaveProblem(l10n, switch (error) {
        YoutubeVideoEditException(problem: final problem) => switch (problem) {
          YoutubeVideoEditProblem.notFound => _Problem.notFound,
          YoutubeVideoEditProblem.permission => _Problem.permission,
          YoutubeVideoEditProblem.rejected => _Problem.rejected,
          YoutubeVideoEditProblem.quota => _Problem.quota,
          YoutubeVideoEditProblem.unexpected => _Problem.saveFailed,
        },
        _ => _Problem.saveFailed,
      });
      return;
    }

    // 3. The new thumbnail (the settings are already saved if this fails).
    var thumbnailFailed = false;
    if (thumbnail != null) {
      try {
        await _thumbnails.setThumbnail(
          file: thumbnail,
          videoId: widget.workId,
          accessToken: token,
        );
      } on Object catch (error, stack) {
        AppErrorReporter.record(error, stack);
        thumbnailFailed = true;
      }
    }

    // 4. The server reads the video again so the plaza shows it at once.
    ApiWork? work;
    var synced = false;
    try {
      work = await community.syncOwnWorkFromYoutube(widget.workId, token);
      synced = true;
    } on CommunityAccountChangedException {
      // The settings are on YouTube; nothing to show for another account.
    } on Object catch (error, stack) {
      AppErrorReporter.record(error, stack);
    }
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          thumbnailFailed
              ? l10n.communityWorkYoutubeSettingsThumbnailFailed
              : synced
              ? l10n.communityWorkYoutubeSettingsSaved
              : l10n.communityWorkYoutubeSettingsSavedLater,
        ),
      ),
    );
    navigator.pop(CommunityYoutubeSettingsSaved(work));
  }

  /// 未保存の変更があるまま戻ろうとしたら、破棄してよいか聞く。
  Future<void> _confirmDiscardAndPop() async {
    if (_discardPromptOpen || _saving) return;
    _discardPromptOpen = true;
    try {
      final discard = await showUnsavedChangesDiscardDialog(context);
      if (discard && mounted) Navigator.of(context).pop();
    } finally {
      _discardPromptOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = _settings;
    return PopScope(
      canPop: !_saving && !_changed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving && _changed) _confirmDiscardAndPop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: FitOrHideTitle(l10n.communityWorkYoutubeSettingsTitle),
        ),
        // Why a save did not happen is shown right above the button that was
        // pressed (at the end of the form it was out of sight).
        bottomNavigationBar: settings == null
            ? null
            : BottomActionBar(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_saveProblem case final problem?) ...[
                      IconNotice.caution(
                        problem,
                        key: const Key('communityYoutubeSettingsSaveProblem'),
                        keep: _saveProblemKeep,
                        liveRegion: true,
                      ),
                      const SizedBox(height: 8),
                    ],
                    FilledButton(
                      key: const Key('communityYoutubeSettingsSave'),
                      onPressed: _saving || !_changed ? null : _save,
                      child: _saving
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.commonSave),
                    ),
                  ],
                ),
              ),
        body: desktopCentered(
          context,
          _loading
              ? const Center(child: CircularProgressIndicator())
              : settings == null
              ? _buildLoadProblem(context, l10n)
              : _buildForm(context, l10n, settings),
        ),
      ),
    );
  }

  Widget _buildLoadProblem(BuildContext context, AppLocalizations l10n) {
    final shown = _problemText(l10n, _loadProblem ?? _Problem.loadFailed);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        IconNotice.caution(
          shown.text,
          key: const Key('communityYoutubeSettingsLoadProblem'),
          keep: shown.keep,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            key: const Key('communityYoutubeSettingsRetry'),
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.communityRetry),
          ),
        ),
      ],
    );
  }

  Widget _buildForm(
    BuildContext context,
    AppLocalizations l10n,
    YoutubeVideoSettings settings,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final metadata = CommunityWorkMetadataLabels.of(context);
    final visibility = CommunityPostVisibilityLabels.of(context);
    final enabled = !_saving;
    // YouTube takes a release time only for a private video it has never
    // published.
    final canSchedule = settings.privacyStatus == 'private';
    final helpStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    Widget declaration({
      required Key key,
      required String question,
      required String help,
      required bool? value,
      required ValueChanged<bool> onChanged,
    }) => RadioGroup<bool>(
      key: key,
      groupValue: value,
      onChanged: (answer) {
        if (enabled && answer != null) onChanged(answer);
      },
      child: GroupedSheet(
        title: question,
        footer: help,
        children: [
          for (final answer in [true, false])
            RadioListTile<bool>(
              value: answer,
              enabled: enabled,
              title: wordsText(
                context,
                answer ? l10n.customAutomationYes : l10n.customAutomationNo,
              ),
            ),
        ],
      ),
    );

    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          TextFormField(
            key: const Key('communityYoutubeSettingsTitleInput'),
            controller: _title,
            enabled: enabled,
            maxLength: 100,
            decoration: InputDecoration(
              labelText: metadata.youtubeTitle,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() => _saveProblem = null),
            validator: (value) => value == null || value.trim().isEmpty
                ? metadata.youtubeTitleRequired
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('communityYoutubeSettingsDescriptionInput'),
            controller: _description,
            enabled: enabled,
            minLines: 3,
            maxLines: 8,
            maxLength: 5000,
            decoration: InputDecoration(
              labelText: metadata.youtubeDescription,
              hintText: metadata.youtubeDescriptionHint,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() => _saveProblem = null),
            validator: (value) {
              final text = value ?? '';
              return utf8.encode(text).length > 5000 ||
                      text.contains('<') ||
                      text.contains('>')
                  ? metadata.youtubeDescriptionInvalid
                  : null;
            },
          ),
          const SizedBox(height: 16),
          RadioGroup<String>(
            groupValue: _visibility,
            onChanged: (value) {
              if (!enabled || value == null) return;
              if (value == 'scheduled' && _publishAt == null) {
                _pickSchedule();
                return;
              }
              setState(() {
                _visibility = value;
                _saveProblem = null;
              });
            },
            child: GroupedSheet(
              key: const Key('communityYoutubeSettingsVisibility'),
              title: visibility.heading,
              footer: canSchedule
                  ? null
                  : l10n.communityWorkYoutubeSettingsScheduleOnlyPrivate,
              children: [
                RadioListTile<String>(
                  key: const Key('communityYoutubeSettingsUnlisted'),
                  value: 'unlisted',
                  enabled: enabled,
                  title: wordsText(context, visibility.unlistedTitle),
                  subtitle: wordsText(context, visibility.unlistedHelp),
                ),
                RadioListTile<String>(
                  key: const Key('communityYoutubeSettingsPublic'),
                  value: 'public',
                  enabled: enabled,
                  title: wordsText(context, visibility.publicTitle),
                  subtitle: wordsText(context, visibility.publicHelp),
                ),
                RadioListTile<String>(
                  key: const Key('communityYoutubeSettingsPrivate'),
                  value: 'private',
                  enabled: enabled,
                  title: wordsText(
                    context,
                    l10n.communityPostVisibilityPrivateTitle,
                  ),
                  subtitle: wordsText(
                    context,
                    l10n.communityPostVisibilityPrivateHelp,
                  ),
                ),
                if (canSchedule)
                  RadioListTile<String>(
                    key: const Key('communityYoutubeSettingsScheduled'),
                    value: 'scheduled',
                    enabled: enabled,
                    title: wordsText(
                      context,
                      l10n.communityPostVisibilityScheduledTitle,
                    ),
                    subtitle: wordsText(
                      context,
                      l10n.communityPostVisibilityScheduledHelp,
                    ),
                  ),
                if (canSchedule && _visibility == 'scheduled')
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      GroupedSheet.rowInset,
                      8,
                      GroupedSheet.rowInset,
                      12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _publishAt == null
                              ? l10n.communityPostScheduleUnset
                              : l10n.communityPostScheduleAt(
                                  _publishAt!.toLocal(),
                                ),
                          key: const Key('communityYoutubeSettingsScheduleAt'),
                        ),
                        const SizedBox(height: 6),
                        OutlinedButton.icon(
                          key: const Key(
                            'communityYoutubeSettingsChooseSchedule',
                          ),
                          onPressed: enabled ? _pickSchedule : null,
                          icon: const Icon(Icons.schedule),
                          label: Text(
                            _publishAt == null
                                ? l10n.communityPostScheduleChoose
                                : l10n.communityPostScheduleChange,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_visibility == 'unlisted')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      GroupedSheet.rowInset,
                      8,
                      GroupedSheet.rowInset,
                      12,
                    ),
                    child: wordsText(
                      context,
                      visibility.unlistedDisclosure,
                      style: helpStyle,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          declaration(
            key: const Key('communityYoutubeSettingsSynthetic'),
            question: l10n.communityPostYoutubeSyntheticQuestion,
            help: l10n.communityPostYoutubeSyntheticHelp,
            value: _synthetic,
            onChanged: (answer) => setState(() {
              _synthetic = answer;
              _saveProblem = null;
            }),
          ),
          const SizedBox(height: 16),
          declaration(
            key: const Key('communityYoutubeSettingsKids'),
            question: l10n.communityPostYoutubeKidsQuestion,
            help: l10n.communityPostYoutubeKidsHelp,
            value: _kids,
            onChanged: (answer) => setState(() {
              _kids = answer;
              _saveProblem = null;
            }),
          ),
          const SizedBox(height: 16),
          GroupedSheet(
            title: l10n.communityPostThumbnailHeading,
            footer: _thumbnail == null
                ? null
                : l10n.communityWorkYoutubeSettingsThumbnailNote,
            children: [
              Padding(
                padding: const EdgeInsets.all(GroupedSheet.rowInset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _thumbnailPreview(settings),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const Key('communityYoutubeSettingsPickThumbnail'),
                      onPressed: enabled ? _pickThumbnail : null,
                      icon: const Icon(Icons.image_outlined),
                      label: Text(l10n.communityPostThumbnailPickImage),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _thumbnailPreview(YoutubeVideoSettings settings) {
    final picked = _thumbnail;
    final width = (320 * MediaQuery.devicePixelRatioOf(context)).round();
    if (picked != null) {
      return Image.file(
        picked,
        key: const Key('communityYoutubeSettingsPickedThumbnail'),
        fit: BoxFit.contain,
        cacheWidth: width,
        errorBuilder: (context, error, stack) =>
            const CommunityThumbnailPlaceholder(),
      );
    }
    final url = settings.thumbnailUrl;
    return CommunityThumbnailPlaceholder(
      child: url != null && url.startsWith('https://')
          ? Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stack) => const SizedBox.shrink(),
            )
          : null,
    );
  }
}
