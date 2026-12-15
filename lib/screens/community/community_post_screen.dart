import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ffmpeg_kit_flutter_new_video/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_video/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_video/return_code.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';

import '../../config/signal_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/community_orientation.dart';
import '../../services/api/community_api.dart';
import '../../services/api/niarim_api_exception.dart';
import '../../services/api/niarim_api_models.dart';
import '../../services/app_directories.dart';
import '../../services/community_local_video_store.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/youtube_upload_service.dart';
import '../../services/youtube_thumbnail_service.dart';
import '../../services/post_completion_notification_service.dart';
import '../../l10n/community_work_metadata_labels.dart';
import '../../l10n/community_post_visibility_labels.dart';
import 'widgets/community_post_copy_button.dart';
import 'widgets/community_orientation_switch.dart';
import 'widgets/community_post_video_sheet.dart';
import '../export/export_screen.dart';
import '../../widgets/labeled_slider.dart';
import '../../widgets/ad_banner_mock_widget.dart';
import '../../widgets/ad_processing_scope.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/responsive.dart';
import '../../widgets/pc_layout.dart';
import 'community_error_text.dart';
import '../../utils/app_error_reporter.dart';
import '../../utils/progress_display.dart';
import '../../utils/tolerant_preferences.dart';
import '../../utils/youtube_quota_day.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/keep_together_text.dart' show wordsText;
import '../../widgets/legal_consent.dart';
import '../../widgets/unsaved_changes_guard.dart';

/// Where posting stands, shown under the form.
enum _PostStatus {
  pendingRestored,
  pendingVideoUnavailable,
  recovered,
  completed,
  checkingAccount,
  checkingRegistration,
  syncingAiFlag,
  syncingVisibility,
  uploading,
  uploadCancelled,
  registering,
  uploadFailed,
  registrationRetryable,

  /// The uploaded video can never be registered (see
  /// [_closedRegistrationKinds]); the only way on is to cancel the pending
  /// registration.
  registrationClosed,
}

enum _PostFailureKind {
  noVideo,
  noTitle,
  noYoutubeTitle,
  missingYoutubeDeclarations,
  invalidYoutubeDescription,
  googleNotConfigured,
  serverNotConfigured,
  googleAccountBusy,
  pendingVideoUnavailable,
  uploadedByOtherAccount,
  accountChanged,
  youtubePermissionDenied,
  noVideoId,
  scheduleTooSoon,

  /// The video opens but has no length (a file without its index, such as
  /// an MP4 whose writing was not finished): YouTube can't process it.
  unreadableVideo,

  /// No post left today (`POST_QUOTA_EXCEEDED`). Says when posting is
  /// possible again ([_PostFailure.resetsAt]).
  postQuotaUsedUp,

  /// The video was not uploaded moments before (`VIDEO_NOT_RECENT`).
  videoNotRecent,

  /// The video is age-restricted on YouTube (`VIDEO_AGE_RESTRICTED`).
  /// The embedded player refuses it, so it can never be registered.
  videoAgeRestricted,
}

/// Refusals of `POST /works` that no retry of the same video can get past:
/// the pending registration is closed instead of offered again and again.
/// The server only registers a video uploaded moments ago (no reuse of old
/// videos), so a video refused for its age never gets in, and one refused
/// for the day's post limit is too old by the time the limit resets.
/// Replies saying a post reservation can no longer be used (it lapsed a day
/// after it was made, or was already used or given back).
const _unusableReservationCodes = {
  'RESERVATION_EXPIRED',
  'RESERVATION_INVALID',
};

const _closedRegistrationKinds = <String, _PostFailureKind>{
  'POST_QUOTA_EXCEEDED': _PostFailureKind.postQuotaUsedUp,
  'VIDEO_NOT_RECENT': _PostFailureKind.videoNotRecent,
  'VIDEO_AGE_RESTRICTED': _PostFailureKind.videoAgeRestricted,
};

/// Why a picked image or video frame can't be used as the thumbnail.
enum _ThumbnailProblem implements Exception {
  wrongFormat,
  tooLarge,
  videoLengthUnavailable,
  frameUnavailable,
}

/// The shortest time from now to a scheduled publication.
const _minimumScheduleLead = Duration(minutes: 2);

/// The largest custom thumbnail YouTube accepts, in megabytes.
const _maxThumbnailMegabytes = 10;

/// A posting failure this screen detects itself; [email] names the Google
/// account involved, when there is one.
class _PostFailure implements Exception {
  const _PostFailure(this.kind) : email = null, resetsAt = null;

  /// The pending video belongs to another account ([email], when known).
  const _PostFailure.uploadedByOtherAccount(this.email)
    : kind = _PostFailureKind.uploadedByOtherAccount,
      resetsAt = null;

  /// The signed-in account changed midway; [email] is the one to go back to.
  const _PostFailure.accountChanged(String this.email)
    : kind = _PostFailureKind.accountChanged,
      resetsAt = null;

  /// No post left today; posting is possible again from [resetsAt].
  const _PostFailure.postQuotaUsedUp(DateTime this.resetsAt)
    : kind = _PostFailureKind.postQuotaUsedUp,
      email = null;

  final _PostFailureKind kind;
  final String? email;

  /// When the day's posts come back (the next midnight in US Pacific Time,
  /// YouTube's quota day), for [_PostFailureKind.postQuotaUsedUp].
  final DateTime? resetsAt;

  @override
  String toString() => '_PostFailure($kind)';
}

/// YouTubeへ動画を実アップロードし、返却されたvideoIdをNIARIMのworkIdとして
/// 登録する。YouTubeアップロード成功後はvideoIdとアップロード元Google
/// アカウントを永続保持し、NIARIM登録失敗・画面終了・アプリ終了後も動画を
/// 再アップロードせずPOST /worksだけを再試行する。
class CommunityPostScreen extends StatefulWidget {
  const CommunityPostScreen({
    super.key,
    this.createUploader,
    this.initialVideoPath,
  });

  final YoutubeUploadService Function()? createUploader;

  /// 書き出し完了・作品一覧から来たときの、最初から選ばれている動画
  /// （作品一覧に書き出したファイル）。続きから投稿する保留があるときは
  /// そちらを優先し、これは使わない。
  final String? initialVideoPath;

  @override
  State<CommunityPostScreen> createState() => _CommunityPostScreenState();
}

class _CommunityPostScreenState extends State<CommunityPostScreen> {
  static const _pendingVideoIdKey = 'community.pendingUpload.videoId';

  /// 投稿した動画ファイルの端末内のフルパス。登録が終わったときに、
  /// 作品に紐付けて覚えるため（非公開・予約投稿を本人が再生できる
  /// ように）。アップロード後の再試行でも覚えられるよう、保留情報と
  /// 一緒に持つ。動画ファイルそのものはコピーしない。
  static const _pendingVideoPathKey = 'community.pendingUpload.videoPath';
  static const _pendingThumbnailPathKey =
      'community.pendingUpload.thumbnailPath';
  static const _pendingThumbnailAppliedKey =
      'community.pendingUpload.thumbnailApplied';
  static const _pendingScheduledPublishAtKey =
      'community.pendingUpload.scheduledPublishAt';
  static const _frameChannel = MethodChannel('com.niarim.niarim/video_frame');
  static const _pendingAccountIdKey = 'community.pendingUpload.googleAccountId';
  static const _pendingAccountEmailKey =
      'community.pendingUpload.googleAccountEmail';
  static const _pendingTitleKey = 'community.pendingUpload.title';
  static const _pendingYoutubeTitleKey = 'community.pendingUpload.youtubeTitle';
  static const _pendingDescriptionKey = 'community.pendingUpload.description';
  static const _pendingYoutubeDescriptionKey =
      'community.pendingUpload.youtubeDescription';
  static const _pendingYoutubePrivacyKey =
      'community.pendingUpload.youtubePrivacyStatus';
  static const _pendingIsShortKey = 'community.pendingUpload.isShort';
  static const _pendingPublishedKey =
      'community.pendingUpload.isNiarimPublished';
  static const _pendingAiImageVideoKey =
      'community.pendingUpload.containsGenerativeAiImageOrVideo';
  static const _pendingClosedKey = 'community.pendingUpload.closedReason';

  /// When the day's posts come back, for a registration closed by the day's
  /// limit (ISO 8601, UTC).
  static const _pendingClosedResetsAtKey =
      'community.pendingUpload.closedResetsAt';

  /// The post reserved before the upload (`POST /me/post-reservations`),
  /// registered with the video. Kept with the uploaded video.
  static const _pendingReservationIdKey =
      'community.pendingUpload.reservationId';

  /// The id of the reservation request. Saved before asking, so a reply lost
  /// on the way or the app closed during the upload gets the same
  /// reservation back instead of taking another post.
  static const _pendingReservationRequestKey =
      'community.pendingUpload.reservationRequestId';

  /// The resumable upload session of an upload still in flight, kept with
  /// the form and the file size it was made for. An app closed mid-upload
  /// resumes this session from YouTube's received offset instead of
  /// uploading again (quota, and a possible duplicate video). The URI is a
  /// capability, so it lives only in app-private preferences and is
  /// dropped as soon as the videoId is known or the upload is cancelled.
  static const _pendingSessionUriKey = 'community.pendingUpload.sessionUri';
  static const _pendingSessionFileSizeKey =
      'community.pendingUpload.sessionFileSize';
  static const _pendingSessionFileModifiedMicrosKey =
      'community.pendingUpload.sessionFileModifiedMicros';
  static const _pendingSyntheticKey =
      'community.pendingUpload.containsSyntheticMedia';
  static const _pendingMadeForKidsKey =
      'community.pendingUpload.selfDeclaredMadeForKids';

  final _titleController = TextEditingController();
  final _youtubeTitleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _youtubeDescriptionController = TextEditingController();
  File? _videoFile;

  /// 続きから投稿する動画の端末内のパス（保留情報から戻したもの）。
  /// [_videoFile] と違い、再アップロードには使わない。
  String? _pendingVideoPath;
  File? _thumbnailFile;
  bool _thumbnailApplied = false;
  DateTime? _scheduledPublishAt;
  String? _youtubeVideoId;

  /// The post reserved for this upload (null before reserving, and with a
  /// server that does not reserve).
  String? _reservationId;
  String? _uploadAccountId;
  String? _uploadAccountEmail;
  bool _isShort = false;

  /// 選んだ動画の縦横比から見た側（縦が横より長ければtrue）。読めていない・
  /// 続きから投稿する動画ではnull。[_isShort]の初めの値で、投稿する人は
  /// 選び直せる。
  bool? _detectedPortrait;

  /// 選んだ動画の大きさを読んでいる間（読み終えるまで縦横の欄を出さない）。
  bool _orientationChecking = false;

  /// 読んでいる大きさの読み取り。投稿はこれを待ってから送る（決まる前に送ると、
  /// 縦の動画が横画面の側に出る）。
  Future<void>? _orientationCheck;
  bool? _youtubeContainsSyntheticMedia;
  bool? _youtubeMadeForKids;
  String _youtubePrivacyStatus = 'unlisted';
  bool _isNiarimPublished = true;
  bool _containsGenerativeAiImageOrVideo = false;
  bool _busy = false;

  /// A submit is between the tap and [_busy] (the playable check, the
  /// legal-consent dialog, the orientation read). The button is disabled
  /// and a second tap is refused for the whole span, not only once the
  /// upload itself starts.
  bool _submitInFlight = false;
  bool _restoringPending = true;

  /// 入力の初期状態（保留の復元と初期動画の反映が終わった時点）。
  /// これと違うまま戻ろうとしたら破棄確認を出す。
  String? _initialInputSignature;
  bool _discardPromptOpen = false;
  bool _lastHasUnsavedInput = false;
  double _progress = 0;
  _PostStatus? _status;
  Object? _error;

  /// The error notice at the end of the form. A post refused or failed
  /// after "投稿する" is scrolled into view: the form is long, and the
  /// notice below it otherwise changed nothing on the screen the user was
  /// looking at (the button seemed to do nothing).
  final GlobalKey _errorNoticeKey = GlobalKey();
  bool _revealErrors = false;
  Object? _revealedError;

  /// Why the pending video can't be registered, when it can't (the only
  /// way on is then to cancel the registration).
  _PostFailureKind? _registrationClosed;
  YoutubeUploadCancellation? _uploadCancellation;
  Future<bool?>? _uploadCancelPrompt;

  /// The kept upload session to resume, when the last attempt was left
  /// mid-upload (app closed or screen torn down, not cancelled by hand).
  Uri? _pendingSessionUri;

  /// The user confirmed cancelling the upload in the dialog. Only then is
  /// the session dropped and the reserved post given back; leaving the
  /// screen keeps both for the resume.
  bool _uploadCancelConfirmed = false;

  @override
  void initState() {
    super.initState();
    // 文字入力は画面を作り直さないので、破棄確認の要否（PopScopeの
    // canPop）が追随するよう、入力が変わったら作り直す。
    for (final controller in [
      _titleController,
      _youtubeTitleController,
      _descriptionController,
      _youtubeDescriptionController,
    ]) {
      controller.addListener(_onInputChanged);
    }
    _restorePendingUpload();
  }

  void _onInputChanged() {
    if (!mounted || _initialInputSignature == null) return;
    // 破棄確認の要否が切り替わるときだけ作り直す（1文字ごとに
    // フォーム全体を作り直さない）。
    final dirty = _hasUnsavedInput;
    if (dirty != _lastHasUnsavedInput) {
      _lastHasUnsavedInput = dirty;
      setState(() {});
    }
  }

  /// 今の入力の写し。初期状態と比べるためだけに使う。
  String get _inputSignature => [
    _titleController.text,
    _youtubeTitleController.text,
    _descriptionController.text,
    _youtubeDescriptionController.text,
    _videoFile?.path ?? '',
    _thumbnailFile?.path ?? '',
    _scheduledPublishAt?.toIso8601String() ?? '',
    _youtubeVideoId ?? '',
    '$_isShort',
    '$_youtubeContainsSyntheticMedia',
    '$_youtubeMadeForKids',
    _youtubePrivacyStatus,
    '$_isNiarimPublished',
    '$_containsGenerativeAiImageOrVideo',
  ].join('\u0000');

  bool get _hasUnsavedInput =>
      _initialInputSignature != null &&
      _inputSignature != _initialInputSignature;

  /// 未保存の入力があるまま戻ろうとしたら、破棄してよいか聞く。
  Future<void> _confirmDiscardAndPop() async {
    if (_discardPromptOpen || _busy) return;
    _discardPromptOpen = true;
    try {
      final discard = await showUnsavedChangesDiscardDialog(context);
      if (discard && mounted) Navigator.of(context).pop();
    } finally {
      _discardPromptOpen = false;
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _titleController,
      _youtubeTitleController,
      _descriptionController,
      _youtubeDescriptionController,
    ]) {
      controller.removeListener(_onInputChanged);
    }
    _uploadCancellation?.cancel();
    _titleController.dispose();
    _youtubeTitleController.dispose();
    _descriptionController.dispose();
    _youtubeDescriptionController.dispose();
    super.dispose();
  }

  Future<void> _handleBusyBack() async {
    final l10n = AppLocalizations.of(context)!;
    final cancellation = _uploadCancellation;
    if (cancellation == null) {
      if (_status case final status?) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_statusText(l10n, status))));
      }
      return;
    }
    if (cancellation.isCancelled || _uploadCancelPrompt != null) return;
    final prompt = showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.communityPostCancelUpload),
        content: Text(l10n.communityPostCancelUploadConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.communityPostKeepUploading),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.communityPostCancelUpload),
          ),
        ],
      ),
    );
    _uploadCancelPrompt = prompt;
    try {
      if (await prompt == true && mounted) {
        _uploadCancelConfirmed = true;
        setState(cancellation.cancel);
      }
    } finally {
      _uploadCancelPrompt = null;
    }
  }

  static Future<bool> _fileMatchesSnapshot(
    String path, {
    required int size,
    required int modifiedMicros,
  }) async {
    try {
      final stat = await File(path).stat();
      return stat.type == FileSystemEntityType.file &&
          stat.size == size &&
          stat.modified.microsecondsSinceEpoch == modifiedMicros;
    } on Object {
      return false;
    }
  }

  Future<void> _restorePendingUpload() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final videoId = prefs.readString(_pendingVideoIdKey);
      if (!mounted) return;
      _reservationId = prefs.readString(_pendingReservationIdKey);
      final sessionUri = Uri.tryParse(
        prefs.readString(_pendingSessionUriKey) ?? '',
      );
      final sessionPath = prefs.readString(_pendingVideoPathKey);
      final sessionFileSize = prefs.readInt(_pendingSessionFileSizeKey);
      final sessionFileModifiedMicros = prefs.readInt(
        _pendingSessionFileModifiedMicrosKey,
      );
      // A kept session is only resumed for the very file it was made for:
      // another file (or a changed one) would corrupt the upload.
      final resumableSession =
          (videoId == null || videoId.isEmpty) &&
              sessionUri != null &&
              YoutubeUploadService.isValidSessionUri(sessionUri) &&
              sessionPath != null &&
              sessionPath.isNotEmpty &&
              sessionFileSize != null &&
              sessionFileModifiedMicros != null &&
              await _fileMatchesSnapshot(
                sessionPath,
                size: sessionFileSize,
                modifiedMicros: sessionFileModifiedMicros,
              )
          ? sessionUri
          : null;
      if (sessionUri != null && resumableSession == null) {
        // The original file changed, disappeared, or the stored URL was
        // not a valid YouTube upload endpoint: discard this stale session.
        await _clearUploadSession();
      }
      if (!mounted) return;
      if ((videoId != null && videoId.isNotEmpty) || resumableSession != null) {
        setState(() {
          _youtubeVideoId = videoId == null || videoId.isEmpty ? null : videoId;
          _pendingSessionUri = resumableSession;
          if (resumableSession != null) _videoFile = File(sessionPath!);
          _youtubeContainsSyntheticMedia = prefs.readBool(_pendingSyntheticKey);
          _youtubeMadeForKids = prefs.readBool(_pendingMadeForKidsKey);
          _pendingVideoPath = prefs.readString(_pendingVideoPathKey);
          _uploadAccountId = prefs.readString(_pendingAccountIdKey);
          _uploadAccountEmail = prefs.readString(_pendingAccountEmailKey);
          _isShort = prefs.readBool(_pendingIsShortKey) ?? false;
          _youtubePrivacyStatus =
              prefs.readString(_pendingYoutubePrivacyKey) ?? 'unlisted';
          final thumbPath = prefs.readString(_pendingThumbnailPathKey);
          _thumbnailFile = thumbPath == null || thumbPath.isEmpty
              ? null
              : File(thumbPath);
          _thumbnailApplied =
              prefs.readBool(_pendingThumbnailAppliedKey) ?? false;
          final scheduled = prefs.readString(_pendingScheduledPublishAtKey);
          _scheduledPublishAt = scheduled == null
              ? null
              : DateTime.tryParse(scheduled);
          _isNiarimPublished = prefs.readBool(_pendingPublishedKey) ?? true;
          _containsGenerativeAiImageOrVideo =
              prefs.readBool(_pendingAiImageVideoKey) ?? false;
          _titleController.text = prefs.readString(_pendingTitleKey) ?? '';
          _youtubeTitleController.text =
              prefs.readString(_pendingYoutubeTitleKey) ??
              _titleController.text;
          _descriptionController.text =
              prefs.readString(_pendingDescriptionKey) ?? '';
          _youtubeDescriptionController.text =
              prefs.readString(_pendingYoutubeDescriptionKey) ?? '';
          final closed = _closedRegistrationKinds.values
              .where((kind) => kind.name == prefs.readString(_pendingClosedKey))
              .firstOrNull;
          _registrationClosed = closed;
          _status = closed == null
              ? _PostStatus.pendingRestored
              : _PostStatus.registrationClosed;
          _error = closed == null
              ? null
              : _closedFailure(
                  closed,
                  DateTime.tryParse(
                    prefs.readString(_pendingClosedResetsAtKey) ?? '',
                  ),
                );
        });
      }
    } finally {
      if (mounted) setState(() => _restoringPending = false);
    }
    final initial = widget.initialVideoPath;
    if (mounted &&
        initial != null &&
        initial.isNotEmpty &&
        _youtubeVideoId == null &&
        _videoFile == null) {
      await _useVideo(initial, File(initial).uri.pathSegments.last);
    }
    // 復元・初期動画の反映が終わった状態を「入力前」とする。ここから
    // 変えた分だけが破棄確認の対象になる。
    if (mounted) {
      setState(() => _initialInputSignature = _inputSignature);
    }
  }

  Future<void> _persistPendingUpload({
    required String videoId,
    required String accountId,
    required String accountEmail,
    required String title,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (videoId.isEmpty) {
      await prefs.remove(_pendingVideoIdKey);
    } else {
      await prefs.setString(_pendingVideoIdKey, videoId);
    }
    final videoPath = _videoFile?.path ?? _pendingVideoPath;
    if (videoPath != null && videoPath.isNotEmpty) {
      await prefs.setString(_pendingVideoPathKey, videoPath);
    } else {
      await prefs.remove(_pendingVideoPathKey);
    }
    await prefs.setString(_pendingThumbnailPathKey, _thumbnailFile?.path ?? '');
    await prefs.setBool(_pendingThumbnailAppliedKey, _thumbnailApplied);
    if (_scheduledPublishAt != null) {
      await prefs.setString(
        _pendingScheduledPublishAtKey,
        _scheduledPublishAt!.toUtc().toIso8601String(),
      );
    } else {
      await prefs.remove(_pendingScheduledPublishAtKey);
    }
    await prefs.setString(_pendingAccountIdKey, accountId);
    await prefs.setString(_pendingAccountEmailKey, accountEmail);
    await prefs.setString(_pendingTitleKey, title);
    await prefs.setString(
      _pendingYoutubeTitleKey,
      _youtubeTitleController.text.trim(),
    );
    await prefs.setString(
      _pendingDescriptionKey,
      _descriptionController.text.trim(),
    );
    await prefs.setString(
      _pendingYoutubeDescriptionKey,
      _youtubeDescriptionController.text.trim(),
    );
    await prefs.setBool(_pendingIsShortKey, _isShort);
    await prefs.setString(_pendingYoutubePrivacyKey, _youtubePrivacyStatus);
    await prefs.setBool(_pendingPublishedKey, _isNiarimPublished);
    await prefs.setBool(
      _pendingAiImageVideoKey,
      _containsGenerativeAiImageOrVideo,
    );
    final synthetic = _youtubeContainsSyntheticMedia;
    if (synthetic == null) {
      await prefs.remove(_pendingSyntheticKey);
    } else {
      await prefs.setBool(_pendingSyntheticKey, synthetic);
    }
    final madeForKids = _youtubeMadeForKids;
    if (madeForKids == null) {
      await prefs.remove(_pendingMadeForKidsKey);
    } else {
      await prefs.setBool(_pendingMadeForKidsKey, madeForKids);
    }
    if (videoId.isNotEmpty) {
      // The video exists: the session URI is no longer needed anywhere.
      _pendingSessionUri = null;
      await prefs.remove(_pendingSessionUriKey);
      await prefs.remove(_pendingSessionFileSizeKey);
      await prefs.remove(_pendingSessionFileModifiedMicrosKey);
    }
  }

  /// Keeps the in-flight upload session with the whole form, before the
  /// first video byte is sent. The session key is written last, so its
  /// presence means the rest of the pending form is already saved.
  Future<void> _persistUploadSession(
    Uri sessionUri, {
    required String accountId,
    required String accountEmail,
    required String title,
    required int fileSize,
    required int fileModifiedMicros,
  }) async {
    _pendingSessionUri = sessionUri;
    await _persistPendingUpload(
      videoId: '',
      accountId: accountId,
      accountEmail: accountEmail,
      title: title,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_pendingSessionFileSizeKey, fileSize);
    await prefs.setInt(
      _pendingSessionFileModifiedMicrosKey,
      fileModifiedMicros,
    );
    await prefs.setString(_pendingSessionUriKey, sessionUri.toString());
  }

  /// Drops only the kept session (cancelled by hand, expired on YouTube,
  /// or another video chosen). The form and the reservation stay.
  Future<void> _clearUploadSession() async {
    _pendingSessionUri = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingSessionUriKey);
    await prefs.remove(_pendingSessionFileSizeKey);
    await prefs.remove(_pendingSessionFileModifiedMicrosKey);
  }

  /// Saves an edit of the NIARIM title/description made after the upload,
  /// so a retry registers the edited text and the edit survives the app
  /// closing before the retry. The YouTube title/description are already
  /// on YouTube and are never written here.
  Future<void> _savePendingMetadata({
    String? title,
    String? description,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (title != null) await prefs.setString(_pendingTitleKey, title);
    if (description != null) {
      await prefs.setString(_pendingDescriptionKey, description);
    }
  }

  Future<void> _clearPendingUpload() async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait<bool>([
      prefs.remove(_pendingVideoIdKey),
      prefs.remove(_pendingVideoPathKey),
      prefs.remove(_pendingThumbnailPathKey),
      prefs.remove(_pendingThumbnailAppliedKey),
      prefs.remove(_pendingScheduledPublishAtKey),
      prefs.remove(_pendingAccountIdKey),
      prefs.remove(_pendingAccountEmailKey),
      prefs.remove(_pendingTitleKey),
      prefs.remove(_pendingYoutubeTitleKey),
      prefs.remove(_pendingDescriptionKey),
      prefs.remove(_pendingYoutubeDescriptionKey),
      prefs.remove(_pendingIsShortKey),
      prefs.remove(_pendingYoutubePrivacyKey),
      prefs.remove(_pendingPublishedKey),
      prefs.remove(_pendingAiImageVideoKey),
      prefs.remove(_pendingClosedKey),
      prefs.remove(_pendingClosedResetsAtKey),
      prefs.remove(_pendingReservationIdKey),
      prefs.remove(_pendingReservationRequestKey),
      prefs.remove(_pendingSessionUriKey),
      prefs.remove(_pendingSessionFileSizeKey),
      prefs.remove(_pendingSessionFileModifiedMicrosKey),
      prefs.remove(_pendingSyntheticKey),
      prefs.remove(_pendingMadeForKidsKey),
    ]);
    _reservationId = null;
    _pendingSessionUri = null;
  }

  /// 保留中のvideoIdがYouTubeから削除済み／取得不能と確定した場合は、
  /// 「再試行可能」状態を永続化したままにしない。タイトル等の入力値は画面に
  /// 残し、新しい動画を選び直せる状態へ戻す。
  Future<void> _markPendingVideoUnavailable() async {
    await _clearPendingUpload();
    if (!mounted) return;
    setState(() {
      _youtubeVideoId = null;
      _youtubeContainsSyntheticMedia = null;
      _youtubeMadeForKids = null;
      _uploadAccountId = null;
      _uploadAccountEmail = null;
      _videoFile = null;
      _pendingVideoPath = null;
      _progress = 0;
      _registrationClosed = null;
      _status = _PostStatus.pendingVideoUnavailable;
      _error = const _PostFailure(_PostFailureKind.pendingVideoUnavailable);
    });
  }

  /// Keeps the uploaded video's details, but stops offering to register it:
  /// [kind] says why no retry can succeed. Saved, so the screen opens in the
  /// same state next time. [resetsAt] is when the day's posts come back, for
  /// a registration closed by the day's limit.
  Future<void> _closeRegistration(
    _PostFailureKind kind, {
    DateTime? resetsAt,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingClosedKey, kind.name);
    if (resetsAt == null) {
      await prefs.remove(_pendingClosedResetsAtKey);
    } else {
      await prefs.setString(
        _pendingClosedResetsAtKey,
        resetsAt.toUtc().toIso8601String(),
      );
    }
    if (!mounted) return;
    setState(() {
      _registrationClosed = kind;
      _status = _PostStatus.registrationClosed;
      _error = _closedFailure(kind, resetsAt);
    });
  }

  /// Why the registration is closed, to show under the form. A registration
  /// closed by the day's limit says when posting is possible again only while
  /// that time is ahead: once it has passed (the screen opened on a later
  /// day) a new video can be posted, and the status line says how.
  _PostFailure? _closedFailure(_PostFailureKind kind, DateTime? resetsAt) {
    if (kind != _PostFailureKind.postQuotaUsedUp) return _PostFailure(kind);
    if (resetsAt == null || !resetsAt.isAfter(DateTime.now())) return null;
    return _PostFailure.postQuotaUsedUp(resetsAt);
  }

  Future<void> _discardPendingUpload() async {
    final videoId = _youtubeVideoId;
    if (_busy || videoId == null) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.communityPostDiscardPending),
        content: Text(l10n.communityPostDiscardPendingConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: warningFilledButtonStyle(context),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.communityPostDiscardPending),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _busy || _youtubeVideoId != videoId) {
      return;
    }
    setState(() => _busy = true);
    try {
      // The video is not registered: give the reserved post back.
      final api = context.read<CommunityService>().api;
      if (api != null) await _releaseReservation(api);
      await _clearPendingUpload();
    } catch (error, stack) {
      AppErrorReporter.record(error, stack);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.communityErrorGeneric)));
      }
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    setState(() {
      _youtubeVideoId = null;
      _youtubeContainsSyntheticMedia = null;
      _youtubeMadeForKids = null;
      _uploadAccountId = null;
      _uploadAccountEmail = null;
      _videoFile = null;
      _pendingVideoPath = null;
      _thumbnailFile = null;
      _thumbnailApplied = false;
      _scheduledPublishAt = null;
      _titleController.clear();
      _youtubeTitleController.clear();
      _descriptionController.clear();
      _youtubeDescriptionController.clear();
      _isShort = false;
      _youtubePrivacyStatus = 'unlisted';
      _isNiarimPublished = true;
      _containsGenerativeAiImageOrVideo = false;
      _registrationClosed = null;
      _status = null;
      _error = null;
      _progress = 0;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.communityPostPendingDiscarded)));
  }

  /// 投稿する動画を選ぶ。選べるのは作品一覧に書き出した動画だけで、
  /// まだ書き出していないプロジェクト（共有プロジェクトを含む）はここから
  /// 作品一覧へ書き出してから選ぶ。端末のほかの動画は選べない。
  Future<void> _pickVideo() async {
    if (_busy || _youtubeVideoId != null) return;
    final choice = await showCommunityPostVideoSheet(context);
    if (!mounted || choice == null || _busy || _youtubeVideoId != null) {
      return;
    }
    switch (choice) {
      case ExportedPostVideo(:final file):
        await _useVideo(file.path, file.uri.pathSegments.last);
      case ExportProjectForPost(:final projectId):
        final path = await Navigator.of(context).push<String>(
          adMockMaterialPageRoute<String>(
            builder: (_) => ExportScreen(projectId: projectId, forPost: true),
          ),
        );
        if (!mounted || path == null || path.isEmpty) return;
        await _useVideo(path, File(path).uri.pathSegments.last);
    }
  }

  Future<void> _useVideo(String path, String name) async {
    if (_busy || _youtubeVideoId != null) return;
    if (_pendingSessionUri != null && _videoFile?.path != path) {
      await _clearUploadSession();
      if (!mounted || _busy || _youtubeVideoId != null) return;
    }
    setState(() {
      if (_videoFile != null && _videoFile!.path != path) {
        _youtubeContainsSyntheticMedia = null;
        _youtubeMadeForKids = null;
      }
      _videoFile = File(path);
      _isShort = false;
      _detectedPortrait = null;
      _orientationChecking = true;
      _error = null;
      final dot = name.lastIndexOf('.');
      // A long file name must not put more than the fields' 100 grapheme
      // clusters into them (setting a controller bypasses maxLength), and
      // a name with < or > must not become a YouTube title YouTube refuses.
      final suggestedTitle = (dot > 0 ? name.substring(0, dot) : name)
          .characters
          .take(100)
          .toString();
      if (_titleController.text.trim().isEmpty) {
        _titleController.text = suggestedTitle;
      }
      if (_youtubeTitleController.text.trim().isEmpty) {
        _youtubeTitleController.text = suggestedTitle
            .replaceAll('<', '')
            .replaceAll('>', '');
      }
    });
    final check = _orientationCheck = _detectOrientation(path);
    await check;
  }

  /// 作品広場のどちらの側に出すかを選び直す。続きから投稿する動画では、
  /// 次に開いたときも同じ側で登録するように控えにも残す。
  Future<void> _chooseOrientation(
    bool isShort, {
    required bool retained,
  }) async {
    setState(() => _isShort = isShort);
    if (retained) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_pendingIsShortKey, isShort);
    }
  }

  /// 作品広場は横画面と縦画面に分かれていて、作品がどちらに出るかは動画の
  /// 縦横比で決める（縦が横より長ければ縦画面）。これは初めの値で、投稿する
  /// 人は選び直せる。NIARIMだけの選択で、YouTubeへは送らない（YouTubeは
  /// 3分以内の縦長・正方形の動画を自分でショートにする）。
  Future<void> _detectOrientation(String path) async {
    try {
      final size = await _frameChannel.invokeMapMethod<String, int>(
        'getVideoSize',
        {'path': path},
      );
      final width = size?['width'] ?? 0;
      final height = size?['height'] ?? 0;
      if (!mounted ||
          _videoFile?.path != path ||
          _busy ||
          _youtubeVideoId != null ||
          width <= 0 ||
          height <= 0) {
        return;
      }
      setState(() {
        _isShort = height > width;
        _detectedPortrait = _isShort;
        _orientationChecking = false;
      });
    } catch (error) {
      debugPrint('Video size could not be read: $error');
    } finally {
      if (mounted && _videoFile?.path == path && _orientationChecking) {
        setState(() => _orientationChecking = false);
      }
    }
  }

  Future<void> _storeThumbnail(File source) async {
    if (_busy || _thumbnailApplied) return;
    final lower = source.path.toLowerCase();
    if (!lower.endsWith('.png') &&
        !lower.endsWith('.jpg') &&
        !lower.endsWith('.jpeg')) {
      throw _ThumbnailProblem.wrongFormat;
    }
    final length = await source.length();
    if (length == 0 || length > _maxThumbnailMegabytes * 1024 * 1024) {
      throw _ThumbnailProblem.tooLarge;
    }
    final base = await appSupportDirectory();
    final directory = Directory('${base.path}/post_thumbnails');
    await directory.create(recursive: true);
    final ext = lower.endsWith('.png') ? '.png' : '.jpg';
    final copy = await source.copy(
      '${directory.path}/${DateTime.now().microsecondsSinceEpoch}$ext',
    );
    if (!mounted) return;
    setState(() {
      _thumbnailFile = copy;
      _thumbnailApplied = false;
    });
    if (_youtubeVideoId != null || _pendingSessionUri != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_pendingThumbnailPathKey, copy.path);
      await prefs.setBool(_pendingThumbnailAppliedKey, false);
    }
  }

  /// Drops the chosen thumbnail for YouTube's automatic one, including the
  /// pending-upload note, so a restart does not bring it back.
  Future<void> _useAutomaticThumbnail() async {
    if (_busy || _thumbnailApplied) return;
    setState(() => _thumbnailFile = null);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_pendingThumbnailPathKey);
      await prefs.setBool(_pendingThumbnailAppliedKey, false);
    } on Object catch (error, stack) {
      AppErrorReporter.record(error, stack);
    }
  }

  Future<void> _pickThumbnail() async {
    if (_busy || _thumbnailApplied) return;
    final choice = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
    );
    if (choice?.files.single.path case final String path) {
      try {
        await _storeThumbnail(File(path));
      } on _ThumbnailProblem catch (problem) {
        _showThumbnailProblem(problem);
      } on Object catch (error, stack) {
        // The OS's text of the exception is kept in the error log, not shown.
        AppErrorReporter.record(error, stack);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.communityPostThumbnailPickFailed,
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _pickVideoFrame() async {
    final video = _videoFile;
    if (video == null || _busy || _thumbnailApplied) return;
    try {
      final lengthMs = await _videoLengthMs(video.path);
      if (!mounted) return;
      if (lengthMs == null || lengthMs < 1) {
        throw _ThumbnailProblem.videoLengthUnavailable;
      }
      final duration = lengthMs / 1000.0;
      var selectedSeconds = 0.0;
      // 選んだ位置のコマを窓の中に出す（以前は秒の数だけで、どのコマに
      // なるかは「このフレームを使う」を押すまで分からなかった）。動かして
      // いる間は最後に選んだ位置だけを読み、読み終えるまで前のコマを出す。
      final previews = <String>[];
      String? previewPath;
      double? previewSeconds;
      double wantedSeconds = 0;
      var previewFailed = false;
      var reading = false;
      var dialogOpen = true;
      StateSetter? redraw;
      Future<void> readPreview() async {
        if (reading) return;
        reading = true;
        try {
          while (dialogOpen && wantedSeconds != previewSeconds) {
            final at = wantedSeconds;
            String? path;
            try {
              path = await _videoFrame(video.path, (at * 1000).round());
            } on Object catch (error, stack) {
              AppErrorReporter.record(error, stack);
              path = null;
            }
            if (path != null && path.isNotEmpty) previews.add(path);
            previewSeconds = at;
            previewFailed = path == null || path.isEmpty;
            if (!previewFailed) previewPath = path;
            if (dialogOpen) redraw?.call(() {});
          }
        } finally {
          reading = false;
        }
      }

      void wantPreview(double seconds) {
        wantedSeconds = seconds;
        readPreview();
      }

      wantPreview(0);
      final l10n = AppLocalizations.of(context)!;
      final result = await showDialog<double>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, update) {
            redraw = update;
            final scheme = Theme.of(dialogContext).colorScheme;
            final shown = previewPath;
            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              title: Text(l10n.communityPostFramePickerTitle),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ClipRRect(
                        key: const Key('communityPostFramePreview'),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          height: 155,
                          alignment: Alignment.center,
                          child: shown != null && !previewFailed
                              ? Image.file(
                                  File(shown),
                                  key: ValueKey(shown),
                                  height: 155,
                                  fit: BoxFit.contain,
                                  gaplessPlayback: true,
                                  errorBuilder: (_, _, _) => Icon(
                                    Icons.broken_image_outlined,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                )
                              : Icon(
                                  previewFailed
                                      ? Icons.broken_image_outlined
                                      : Icons.movie_filter_outlined,
                                  color: scheme.onSurfaceVariant,
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // アプリのほかのスライダーと同じ形（1行目に名前と位置〔押すと
                      // 秒で打てる〕、2行目に［－］スライダー［＋］。±は0.1秒）。
                      LabeledSlider(
                        sliderKey: const Key('communityPostFrameSlider'),
                        label: l10n.communityPostFramePickerTimeLabel,
                        valueText: l10n.communityPostFramePickerPosition(
                          selectedSeconds.toStringAsFixed(1),
                          duration.toStringAsFixed(1),
                        ),
                        isInt: false,
                        step: 0.1,
                        min: 0,
                        max: duration,
                        value: selectedSeconds.clamp(0.0, duration),
                        onChanged: (v) {
                          update(() => selectedSeconds = v);
                          wantPreview(v);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, selectedSeconds),
                  child: Text(l10n.communityPostFramePickerUse),
                ),
              ],
            );
          },
        ),
      );
      dialogOpen = false;
      redraw = null;
      try {
        if (result == null) return;
        // 窓で見ていたコマをそのまま使う（同じ位置をもう一度読まない）。
        final path = previewSeconds == result && !previewFailed
            ? previewPath
            : await _videoFrame(video.path, (result * 1000).round());
        if (path == null || path.isEmpty) {
          throw _ThumbnailProblem.frameUnavailable;
        }
        if (!previews.contains(path)) previews.add(path);
        await _storeThumbnail(File(path));
      } finally {
        // 読んだコマは写してから消す（使うコマは_storeThumbnailが写す）。
        for (final path in previews) {
          File(path).delete().ignore();
        }
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.communityPostFrameUnsupported,
            ),
          ),
        );
      }
    } on _ThumbnailProblem catch (problem) {
      _showThumbnailProblem(problem);
    } on Object catch (error, stack) {
      AppErrorReporter.record(error, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.communityPostFrameFailed,
            ),
          ),
        );
      }
    }
  }

  /// The video's length in milliseconds; 0 when the file opens but carries
  /// no length (a damaged file). Android's own reader opens MP4 and WebM;
  /// a file it can't open at all (an AVI) is measured with FFprobe, and null
  /// means neither could read it.
  Future<int?> _videoLengthMs(String path) async {
    try {
      return await _frameChannel.invokeMethod<int>('getVideoDuration', {
        'path': path,
      });
    } on PlatformException {
      final session = await FFprobeKit.getMediaInformationFromCommandArguments([
        '-v',
        'error',
        '-show_format',
        '-of',
        'json',
        '-i',
        path,
      ]);
      final seconds = double.tryParse(
        session.getMediaInformation()?.getDuration() ?? '',
      );
      if (seconds == null || !seconds.isFinite || seconds <= 0) return null;
      return (seconds * 1000).round();
    }
  }

  /// A JPEG of the frame at [timeMs], at most 1280 pixels on its long side.
  /// Files Android's own reader can't open (an AVI) go through FFmpeg.
  Future<String?> _videoFrame(String path, int timeMs) async {
    try {
      return await _frameChannel.invokeMethod<String>('extractFrame', {
        'path': path,
        'timeMs': timeMs,
      });
    } on PlatformException {
      final directory = await Directory.systemTemp.createTemp('post_frame');
      final out = '${directory.path}/frame.jpg';
      final session = await FFmpegKit.executeWithArguments([
        '-hide_banner',
        '-nostdin',
        '-loglevel',
        'error',
        '-y',
        '-ss',
        (timeMs / 1000).toStringAsFixed(3),
        '-i',
        path,
        '-frames:v',
        '1',
        '-vf',
        "scale='min(1280,iw)':'min(1280,ih)':force_original_aspect_ratio=decrease",
        '-q:v',
        '3',
        out,
      ]);
      if (!ReturnCode.isSuccess(await session.getReturnCode())) return null;
      return File(out).existsSync() ? out : null;
    }
  }

  /// Whether the video can go to YouTube. A file that opens but has no
  /// length can't be processed there (YouTube says it couldn't process the
  /// file), so it is stopped before the upload uses the day's post. A file
  /// no reader here can open is let through: YouTube reads more formats.
  Future<bool> _videoLooksPlayable(File file) async {
    try {
      final lengthMs = await _frameChannel.invokeMethod<int>(
        'getVideoDuration',
        {'path': file.path},
      );
      return lengthMs == null || lengthMs > 0;
    } on PlatformException {
      return true;
    } on MissingPluginException {
      return true;
    }
  }

  void _showThumbnailProblem(_ThumbnailProblem problem) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(switch (problem) {
          _ThumbnailProblem.wrongFormat =>
            l10n.communityPostThumbnailWrongFormat,
          _ThumbnailProblem.tooLarge => l10n.communityPostThumbnailTooLarge(
            _maxThumbnailMegabytes,
          ),
          _ThumbnailProblem.videoLengthUnavailable =>
            l10n.communityPostVideoLengthUnavailable,
          _ThumbnailProblem.frameUnavailable =>
            l10n.communityPostFrameUnavailable,
        }),
      ),
    );
  }

  Future<void> _pickSchedule() async {
    if (_busy || _youtubeVideoId != null) return;
    final now = DateTime.now();
    final initial =
        _scheduledPublishAt?.toLocal() ?? now.add(const Duration(hours: 1));
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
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
      _youtubePrivacyStatus = 'scheduled';
      _scheduledPublishAt = chosen;
    });
  }

  Future<void> _finishRegistration(
    CommunityService community,
    String registeredVideoId, {
    required String owner,
    bool recovered = false,
    bool thumbnailFailed = false,
  }) async {
    // 投稿した動画ファイルのフルパスを作品に紐付けて覚える。非公開・
    // 予約投稿は YouTube の埋め込みでは本人でも再生できないので、本人が
    // 端末内の元動画を直接再生できるようにする（所有者の提案、
    // 2026-12-08）。動画ファイルそのものはコピーしない（容量を2倍
    // 使わないため）。パス文字列だけなので公開設定によらず覚え、公開・
    // 限定公開でも後から削除・非公開化されたときの代替になる。覚える
    // 処理の失敗で登録の成功を失敗扱いにしない。
    final localVideoPath = _videoFile?.path ?? _pendingVideoPath;
    if (localVideoPath != null && localVideoPath.isNotEmpty) {
      try {
        await CommunityLocalVideoStore().remember(
          registeredVideoId,
          localVideoPath,
        );
      } on Object catch (error, stack) {
        AppErrorReporter.record(error, stack);
      }
    }
    // The POST /works response already confirmed success. Never let a
    // secondary feed refresh suppress the completion notification or turn
    // the successful registration into a misleading retryable failure.
    await _clearPendingUpload();
    await PostCompletionNotificationService.notifySuccess(
      workId: registeredVideoId,
      owner: owner,
      scheduled: _scheduledPublishAt != null,
    );
    try {
      await community.refreshFromBackend();
    } on Object catch (error) {
      debugPrint('Community refresh after successful post failed: $error');
    }
    // 作品広場は横画面と縦画面に分かれているので、投稿した作品の側を開く
    // （投稿した作品が一覧に見えずに戸惑わないように）。
    await community.setPlazaOrientation(
      _isShort ? CommunityOrientation.portrait : CommunityOrientation.landscape,
    );
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    setState(
      () => _status = recovered ? _PostStatus.recovered : _PostStatus.completed,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          [
            recovered
                ? l10n.communityPostRecoveredSnackbar(registeredVideoId)
                : l10n.communityPostDoneSnackbar(registeredVideoId),
            if (thumbnailFailed) l10n.communityErrorYoutubeThumbnail,
          ].join('\n'),
        ),
      ),
    );
    Navigator.of(context).pop(registeredVideoId);
  }

  void _setYoutubeDeclarations({bool? synthetic, bool? madeForKids}) {
    setState(() {
      _youtubeContainsSyntheticMedia =
          synthetic ?? _youtubeContainsSyntheticMedia;
      _youtubeMadeForKids = madeForKids ?? _youtubeMadeForKids;
      if (_error
          case _PostFailure(kind: _PostFailureKind.missingYoutubeDeclarations)
          when _youtubeContainsSyntheticMedia != null &&
              _youtubeMadeForKids != null) {
        _error = null;
      }
    });
  }

  Future<void> _submit() async {
    if (_busy ||
        _submitInFlight ||
        _restoringPending ||
        _registrationClosed != null) {
      return;
    }
    // Set synchronously, before any await: a second tap during the
    // consent dialog (or any other pre-upload check) must not start a
    // second post. The rebuild disables the submit button at once.
    setState(() => _submitInFlight = true);
    try {
      await _submitChecked();
    } finally {
      _submitInFlight = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _submitChecked() async {
    if (_busy || _restoringPending || _registrationClosed != null) return;
    _revealErrors = true;
    _revealedError = null;
    final file = _videoFile;
    final title = _titleController.text.trim();
    final youtubeTitle = _youtubeTitleController.text.trim();
    final description = _descriptionController.text.trim();
    final youtubeDescription = _youtubeDescriptionController.text.trim();
    if (_youtubeVideoId == null &&
        _pendingSessionUri == null &&
        _youtubePrivacyStatus == 'scheduled' &&
        (_scheduledPublishAt == null ||
            !_scheduledPublishAt!.isAfter(
              DateTime.now().add(_minimumScheduleLead),
            ))) {
      setState(
        () => _error = const _PostFailure(_PostFailureKind.scheduleTooSoon),
      );
      return;
    }
    if (_youtubeVideoId == null && file == null) {
      setState(() => _error = const _PostFailure(_PostFailureKind.noVideo));
      return;
    }
    if (title.isEmpty) {
      setState(() => _error = const _PostFailure(_PostFailureKind.noTitle));
      return;
    }
    if (youtubeTitle.isEmpty) {
      setState(
        () => _error = const _PostFailure(_PostFailureKind.noYoutubeTitle),
      );
      return;
    }
    if (utf8.encode(youtubeDescription).length > 5000 ||
        youtubeDescription.contains('<') ||
        youtubeDescription.contains('>')) {
      setState(
        () => _error = const _PostFailure(
          _PostFailureKind.invalidYoutubeDescription,
        ),
      );
      return;
    }

    final containsSyntheticMedia = _youtubeContainsSyntheticMedia;
    final madeForKids = _youtubeMadeForKids;
    if (_youtubeVideoId == null &&
        _pendingSessionUri == null &&
        (containsSyntheticMedia == null || madeForKids == null)) {
      setState(
        () => _error = const _PostFailure(
          _PostFailureKind.missingYoutubeDeclarations,
        ),
      );
      return;
    }

    if (_youtubeVideoId == null &&
        file != null &&
        !await _videoLooksPlayable(file)) {
      if (!mounted) return;
      setState(
        () => _error = const _PostFailure(_PostFailureKind.unreadableVideo),
      );
      return;
    }
    if (!mounted) return;

    final auth = context.read<GoogleAuthService>();
    final community = context.read<CommunityService>();
    final api = community.api;
    if (!auth.isConfigured) {
      setState(
        () => _error = const _PostFailure(_PostFailureKind.googleNotConfigured),
      );
      return;
    }
    if (api == null) {
      setState(
        () => _error = const _PostFailure(_PostFailureKind.serverNotConfigured),
      );
      return;
    }

    // Agreement to the Terms and the Privacy Policy comes before the Google
    // sign-in and the upload.
    if (!await ensureLegalConsent(context) || !mounted) return;

    // 動画の縦横を読み終えてから送り始める（入力の誤りは上で先に出す）。
    if (_orientationChecking) {
      await _orientationCheck;
      if (!mounted || _busy || _registrationClosed != null) return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _status = _youtubeVideoId == null
          ? _PostStatus.checkingAccount
          : _PostStatus.checkingRegistration;
    });

    try {
      var postingAccount = auth.account;
      postingAccount ??= await auth.signInInteractively();
      if (!mounted || auth.account?.id != postingAccount.id) {
        if (mounted) setState(() => _status = null);
        return;
      }

      final retainedAccountId = _uploadAccountId;
      if ((_youtubeVideoId != null || _pendingSessionUri != null) &&
          retainedAccountId != null &&
          retainedAccountId.isNotEmpty &&
          retainedAccountId != postingAccount.id) {
        throw _PostFailure.uploadedByOtherAccount(_uploadAccountEmail);
      }

      var videoId = _youtubeVideoId;
      var uploadAccountId = _uploadAccountId ?? postingAccount.id;
      var uploadAccountEmail = _uploadAccountEmail ?? postingAccount.email;

      // YouTubeアップロード後にPOST /worksが成功したものの、その成功応答を
      // 受け取る前にアプリが終了したケースを先に復旧する。ここではYouTubeの
      // upload scopeを要求しないので、既に登録済みなら不要な再認可を出さない。
      if (videoId != null) {
        final ownWorks = await api.myWorks();
        if (auth.account?.id != uploadAccountId) {
          throw _PostFailure.accountChanged(uploadAccountEmail);
        }
        community.setCurrentUserId(ownWorks.authorId);
        for (final work in ownWorks.works) {
          if (work.workId != videoId) continue;
          // 既にNIARIM登録済みでも、同期バッチがYouTube削除を検知している
          // 場合は復旧扱いにしない。削除済み動画は公開状態をPATCHしても
          // 復活しないため、保留情報を破棄して新しい動画の選択へ戻す。
          if (work.youtubePrivacyStatus == 'deleted') {
            await _markPendingVideoUnavailable();
            return;
          }
          if (work.containsGenerativeAiImageOrVideo !=
              _containsGenerativeAiImageOrVideo) {
            setState(() => _status = _PostStatus.syncingAiFlag);
            await api.updateWorkAiImageVideoDisclosure(
              videoId,
              containsGenerativeAiImageOrVideo:
                  _containsGenerativeAiImageOrVideo,
            );
          }
          if (work.isNiarimPublished != _isNiarimPublished) {
            setState(() => _status = _PostStatus.syncingVisibility);
            await api.updateWorkVisibility(
              videoId,
              isNiarimPublished: _isNiarimPublished,
            );
          }
          await _finishRegistration(
            community,
            videoId,
            owner: work.authorId,
            recovered: true,
          );
          return;
        }
      }

      // Look at today's posts left before uploading: once the video is on
      // YouTube, a refusal for the day's limit leaves it there unregistered.
      // POST /works still makes the reservation that decides.
      if (videoId == null &&
          _pendingSessionUri == null &&
          !await _postsLeftToday(api)) {
        return;
      }
      if (auth.account?.id != uploadAccountId) {
        throw _PostFailure.accountChanged(uploadAccountEmail);
      }

      // A registration retry only reads YouTube unless it still needs to set a thumbnail.
      final needsUpload =
          videoId == null || (_thumbnailFile != null && !_thumbnailApplied);
      final youtubeToken = needsUpload
          ? await auth.youtubeUploadAccessToken(promptIfNecessary: true)
          : await auth.youtubeReadAccessToken(promptIfNecessary: true);
      if (youtubeToken == null || youtubeToken.isEmpty) {
        throw const _PostFailure(_PostFailureKind.youtubePermissionDenied);
      }
      if (auth.account?.id != uploadAccountId) {
        throw _PostFailure.accountChanged(uploadAccountEmail);
      }

      // Reserve today's post before uploading (owner's decision,
      // 2026-11-30): the day's limit is settled before the video goes to
      // YouTube, and the video is accepted however long the upload takes.
      if (videoId == null && !await _reservePost(api)) return;
      if (auth.account?.id != uploadAccountId) {
        throw _PostFailure.accountChanged(uploadAccountEmail);
      }

      if (videoId == null) {
        if (!mounted) return;
        final uploader =
            widget.createUploader?.call() ?? YoutubeUploadService();
        final cancellation = YoutubeUploadCancellation();
        _uploadCancelConfirmed = false;
        setState(() {
          _uploadCancellation = cancellation;
          _status = _PostStatus.uploading;
          _progress = 0;
        });
        try {
          void progress(int sent, int total) {
            if (!mounted || total <= 0) return;
            setState(() => _progress = sent / total);
          }

          YoutubeUploadResult? result;
          final keptSession = _pendingSessionUri;
          if (keptSession != null) {
            try {
              result = await uploader.resumeUpload(
                file: file!,
                accessToken: youtubeToken,
                sessionUri: keptSession,
                cancellation: cancellation,
                onProgress: progress,
              );
            } on YoutubeUploadException catch (error) {
              // YouTube no longer knows the session (expired while the app
              // was away): drop it and upload afresh below, once.
              if (error.statusCode != 404 && error.statusCode != 410) {
                rethrow;
              }
              await _clearUploadSession();
              // The fresh upload below needs what the session already
              // carried: declarations, and a schedule still ahead.
              if (containsSyntheticMedia == null || madeForKids == null) {
                throw const _PostFailure(
                  _PostFailureKind.missingYoutubeDeclarations,
                );
              }
              if (_youtubePrivacyStatus == 'scheduled' &&
                  (_scheduledPublishAt == null ||
                      !_scheduledPublishAt!.isAfter(
                        DateTime.now().add(_minimumScheduleLead),
                      ))) {
                throw const _PostFailure(_PostFailureKind.scheduleTooSoon);
              }
            }
          }
          result ??= await uploader.uploadVideo(
            file: file!,
            accessToken: youtubeToken,
            title: youtubeTitle,
            containsSyntheticMedia: containsSyntheticMedia!,
            selfDeclaredMadeForKids: madeForKids!,
            description: youtubeDescription,
            privacyStatus: _youtubePrivacyStatus == 'scheduled'
                ? 'private'
                : _youtubePrivacyStatus,
            scheduledPublishAt: _youtubePrivacyStatus == 'scheduled'
                ? _scheduledPublishAt
                : null,
            cancellation: cancellation,
            onProgress: progress,
            onSessionStarted: (sessionUri) async {
              try {
                final fileStat = await file.stat();
                await _persistUploadSession(
                  sessionUri,
                  accountId: uploadAccountId,
                  accountEmail: uploadAccountEmail,
                  title: title,
                  fileSize: fileStat.size,
                  fileModifiedMicros:
                      fileStat.modified.microsecondsSinceEpoch,
                );
              } on Object catch (error, stack) {
                // Keeping the session failed; the upload itself can still
                // finish now, it just cannot be resumed after a close.
                AppErrorReporter.record(error, stack);
              }
            },
          );
          final uploaded = result;
          videoId = uploaded.videoId;
          uploadAccountId = postingAccount.id;
          uploadAccountEmail = postingAccount.email;

          // Stateより先に永続化し、アップロード完了直後の強制終了でも
          // 同じvideoIdからNIARIM登録だけを復旧できるようにする。
          await _persistPendingUpload(
            videoId: uploaded.videoId,
            accountId: uploadAccountId,
            accountEmail: uploadAccountEmail,
            title: title,
          );
          if (!mounted) return;
          if (await _uploadCancelPrompt == true) cancellation.cancel();
          if (!mounted) return;
          setState(() {
            _youtubeVideoId = uploaded.videoId;
            _uploadAccountId = uploadAccountId;
            _uploadAccountEmail = uploadAccountEmail;
            _progress = 1;
            _status = cancellation.isCancelled
                ? _PostStatus.registrationRetryable
                : _PostStatus.registering;
          });
          if (cancellation.isCancelled) return;
        } finally {
          _uploadCancellation = null;
          uploader.close();
        }
      }

      final registeredVideoId = videoId;
      if (registeredVideoId.isEmpty) {
        throw const _PostFailure(_PostFailureKind.noVideoId);
      }

      // Set the custom thumbnail before registering the NIARIM metadata.
      // The YouTube video ID is already durable: a failure here must not
      // re-upload the original movie on the next attempt. It must not block
      // registration either: a channel that cannot use custom thumbnails
      // (or an image YouTube refuses) would otherwise retry forever and
      // never reach POST /works. Register with the automatic thumbnail
      // and tell the poster afterwards; it can be changed later in the
      // YouTube video settings.
      var thumbnailFailed = false;
      if (_thumbnailFile != null && !_thumbnailApplied) {
        final thumbnail = YoutubeThumbnailService();
        try {
          // YouTube can acknowledge an upload before Shorts have finished
          // processing. Wait for the owned video's processing status first;
          // otherwise thumbnails.set may succeed without being applied.
          // A tall video is processed as a Short whichever side it is
          // posted to.
          if (_isShort || (_detectedPortrait ?? false)) {
            await thumbnail.waitUntilProcessed(
              videoId: registeredVideoId,
              accessToken: youtubeToken,
            );
          }
          await thumbnail.setThumbnail(
            file: _thumbnailFile!,
            videoId: registeredVideoId,
            accessToken: youtubeToken,
          );
          _thumbnailApplied = true;
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool(_pendingThumbnailAppliedKey, true);
          } on Object catch (error, stack) {
            // The thumbnail is set; only the local note of it failed.
            AppErrorReporter.record(error, stack);
          }
        } on Object catch (error, stack) {
          AppErrorReporter.record(error, stack);
          thumbnailFailed = true;
          _thumbnailFile = null;
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.remove(_pendingThumbnailPathKey);
            await prefs.setBool(_pendingThumbnailAppliedKey, false);
          } on Object catch (prefsError, prefsStack) {
            AppErrorReporter.record(prefsError, prefsStack);
          }
        } finally {
          thumbnail.close();
        }
      }

      // 外部認証イベント等でアカウントが変わった場合、YouTube tokenと
      // NIARIM ID tokenを別アカウントで混在させずPOST前に止める。
      if (auth.account?.id != uploadAccountId) {
        throw _PostFailure.accountChanged(uploadAccountEmail);
      }

      Future<ApiWork> register(String? reservationId) => api.createWork(
        youtubeVideoId: registeredVideoId,
        youtubeAccessToken: youtubeToken,
        reservationId: reservationId,
        title: title,
        description: description,
        isShort: _isShort,
        // Only a schedule still ahead is sent. Retrying the registration
        // after the release time (or an upload that ran past it) sends no
        // schedule: YouTube has published the video by then, and the old
        // time would only be refused.
        scheduledPublishAt:
            _youtubePrivacyStatus == 'scheduled' &&
                _scheduledPublishAt != null &&
                _scheduledPublishAt!.isAfter(
                  DateTime.now().add(const Duration(minutes: 1)),
                )
            ? _scheduledPublishAt
            : null,
        isNiarimPublished: _isNiarimPublished,
        containsGenerativeAiImageOrVideo: _containsGenerativeAiImageOrVideo,
      );
      ApiWork registeredWork;
      final reservationId = _reservationId;
      try {
        registeredWork = await register(reservationId);
      } on NiarimApiException catch (error) {
        // A reservation that lapsed (a day after it was made) or can no
        // longer be used: register as before, taking today's post now.
        if (reservationId == null ||
            !_unusableReservationCodes.contains(error.code)) {
          rethrow;
        }
        await _forgetReservation();
        registeredWork = await register(null);
      }

      // POST /works is idempotent: a work registered by an earlier attempt
      // comes back with its stored settings, not the ones chosen now.
      final syncAi =
          registeredWork.containsGenerativeAiImageOrVideo !=
          _containsGenerativeAiImageOrVideo;
      final syncVisibility =
          registeredWork.isNiarimPublished != _isNiarimPublished;
      if ((syncAi || syncVisibility) && auth.account?.id != uploadAccountId) {
        throw _PostFailure.accountChanged(uploadAccountEmail);
      }
      if (syncAi) {
        await api.updateWorkAiImageVideoDisclosure(
          registeredVideoId,
          containsGenerativeAiImageOrVideo: _containsGenerativeAiImageOrVideo,
        );
      }
      if (syncVisibility) {
        await api.updateWorkVisibility(
          registeredVideoId,
          isNiarimPublished: _isNiarimPublished,
        );
      }

      await _finishRegistration(
        community,
        registeredVideoId,
        owner: registeredWork.authorId,
        thumbnailFailed: thumbnailFailed,
      );
    } on YoutubeUploadCancelled {
      if (_uploadCancelConfirmed) {
        // Cancelled by hand: no video was made, so drop the kept session
        // and give the reserved post back.
        await _clearUploadSession();
        await _releaseReservation(api);
        if (mounted) setState(() => _status = _PostStatus.uploadCancelled);
      } else if (mounted) {
        // Left mid-upload (screen torn down): the session and the reserved
        // post stay kept, and the next visit resumes the same upload.
        setState(() => _status = _PostStatus.pendingRestored);
      }
    } catch (error, stack) {
      AppErrorReporter.record(error, stack);
      // Nothing uploaded yet (the upload failed, or something before it):
      // give the reserved post back. The next try reserves again. A kept
      // session is the exception: its reservation is what the resume
      // registers with, so it stays.
      if (_youtubeVideoId == null && _pendingSessionUri == null) {
        await _releaseReservation(api);
      }
      // 未登録の保留動画がYouTubeから消されている場合、バックエンドは
      // VIDEO_NOT_FOUNDを返す。この状態は時間や再認証では直らないため、
      // 「再試行できます」と表示し続けず、保留情報を破棄して終了する。
      if (error is NiarimApiException && error.code == 'VIDEO_NOT_FOUND') {
        await _markPendingVideoUnavailable();
        return;
      }
      // Some refusals hold whenever the same video is sent again: stop
      // offering a retry and leave cancelling the registration.
      final closedKind = error is NiarimApiException && _youtubeVideoId != null
          ? _closedRegistrationKinds[error.code]
          : null;
      if (closedKind != null) {
        await _closeRegistration(
          closedKind,
          resetsAt: closedKind == _PostFailureKind.postQuotaUsedUp
              ? _postQuotaResetsAt((error as NiarimApiException).body)
              : null,
        );
        return;
      }
      debugPrint('Community post failed: $error');
      // A Google operation already running (e.g. an account switch started
      // elsewhere) refuses this one; say so instead of a generic failure.
      final failure = error is! _PostFailure && auth.authOperationInProgress
          ? const _PostFailure(_PostFailureKind.googleAccountBusy)
          : error;
      if (!mounted) return;
      setState(() {
        _error = failure;
        _status = _youtubeVideoId == null
            ? _PostStatus.uploadFailed
            : _PostStatus.registrationRetryable;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Whether the account may post another work today. When it may not, the
  /// reason is shown and false comes back. A server that does not know the
  /// question yet (404) leaves the decision to `POST /works`.
  Future<bool> _postsLeftToday(CommunityApi api) async {
    try {
      final quota = await api.postQuotaToday();
      if (quota.remaining > 0) return true;
      if (mounted) {
        setState(() {
          _status = null;
          _error = _PostFailure.postQuotaUsedUp(
            quota.resetsAt ?? nextYoutubeQuotaReset(DateTime.now()),
          );
        });
      }
      return false;
    } on NiarimApiException catch (error) {
      if (error.isNotFound) return true;
      if (error.code != 'POSTING_SUSPENDED') rethrow;
      if (mounted) {
        setState(() {
          _status = null;
          _error = error;
        });
      }
      return false;
    }
  }

  /// Reserves today's post for the upload about to start. When the day's
  /// posts are used up (or posting is suspended) the reason is shown and
  /// false comes back. A server that does not reserve yet (404) leaves the
  /// decision to `POST /works`, as before.
  Future<bool> _reservePost(CommunityApi api) async {
    final prefs = await SharedPreferences.getInstance();
    var requestId = prefs.readString(_pendingReservationRequestKey);
    if (requestId == null || requestId.isEmpty) {
      requestId = _newRequestId();
      await prefs.setString(_pendingReservationRequestKey, requestId);
    }
    ApiPostReservation reservation;
    try {
      try {
        reservation = await api.reservePost(
          requestId,
          customThumbnail: _thumbnailFile != null,
        );
      } on NiarimApiException catch (error) {
        // The saved request already made a reservation that was used, given
        // back or let lapse: ask afresh.
        if (!_unusableReservationCodes.contains(error.code)) rethrow;
        requestId = _newRequestId();
        await prefs.setString(_pendingReservationRequestKey, requestId);
        reservation = await api.reservePost(
          requestId,
          customThumbnail: _thumbnailFile != null,
        );
      }
    } on NiarimApiException catch (error) {
      if (error.isNotFound) {
        await prefs.remove(_pendingReservationRequestKey);
        _reservationId = null;
        return true;
      }
      if (error.code == 'POST_QUOTA_EXCEEDED') {
        if (mounted) {
          setState(() {
            _status = null;
            _error = _PostFailure.postQuotaUsedUp(
              _postQuotaResetsAt(error.body),
            );
          });
        }
        return false;
      }
      if (error.code != 'POSTING_SUSPENDED') rethrow;
      if (mounted) {
        setState(() {
          _status = null;
          _error = error;
        });
      }
      return false;
    }
    _reservationId = reservation.reservationId;
    await prefs.setString(_pendingReservationIdKey, reservation.reservationId);
    return true;
  }

  /// Gives the reserved post back when no video was made with it. When
  /// the giving-back itself fails, the reservation and its request id are
  /// kept: the next attempt then reuses the same reservation instead of
  /// taking a second post from the day (a free account's only one) while
  /// the first sits unused until it lapses a day later.
  Future<void> _releaseReservation(CommunityApi api) async {
    final reservationId = _reservationId;
    if (reservationId == null) return;
    try {
      await api.cancelPostReservation(reservationId);
    } catch (error, stack) {
      AppErrorReporter.record(error, stack);
      return;
    }
    await _forgetReservation();
  }

  /// Forgets the reservation (and the request that made it), so the next
  /// upload reserves afresh.
  Future<void> _forgetReservation() async {
    _reservationId = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingReservationIdKey);
    await prefs.remove(_pendingReservationRequestKey);
  }

  static String _newRequestId() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
  }

  /// When the day's posts come back, from the `resetsAt` of a reply; a
  /// server that does not say gives the next midnight in US Pacific Time
  /// (YouTube's quota day).
  DateTime _postQuotaResetsAt(Map<String, dynamic>? reply) =>
      ApiPostQuota.resetsAtIn(reply) ?? nextYoutubeQuotaReset(DateTime.now());

  String _statusText(AppLocalizations l10n, _PostStatus status) =>
      switch (status) {
        _PostStatus.pendingRestored => l10n.communityPostStatusPendingRestored,
        _PostStatus.pendingVideoUnavailable =>
          l10n.communityPostStatusPendingUnavailable,
        _PostStatus.recovered => l10n.communityPostStatusRecovered,
        _PostStatus.completed => l10n.communityPostStatusCompleted,
        _PostStatus.checkingAccount => l10n.communityPostStatusCheckingAccount,
        _PostStatus.checkingRegistration =>
          l10n.communityPostStatusCheckingRegistration,
        _PostStatus.syncingAiFlag => l10n.communityPostStatusSyncingAiFlag,
        _PostStatus.syncingVisibility =>
          l10n.communityPostStatusSyncingVisibility,
        _PostStatus.uploading => l10n.communityPostStatusUploading,
        _PostStatus.uploadCancelled => l10n.communityPostStatusUploadCancelled,
        _PostStatus.registering => l10n.communityPostStatusRegistering,
        _PostStatus.uploadFailed => l10n.communityPostStatusUploadFailed,
        _PostStatus.registrationRetryable =>
          l10n.communityPostStatusRegistrationRetryable,
        _PostStatus.registrationClosed =>
          l10n.communityPostStatusRegistrationClosed,
      };

  String _errorText(AppLocalizations l10n, Object error) {
    if (error is! _PostFailure) return communityErrorText(l10n, error);
    return switch (error.kind) {
      _PostFailureKind.noVideo => l10n.communityPostErrorNoVideo,
      _PostFailureKind.missingYoutubeDeclarations =>
        l10n.communityPostYoutubeDeclarationsRequired,
      _PostFailureKind.noTitle => l10n.communityPostErrorNoTitle,
      _PostFailureKind.noYoutubeTitle => CommunityWorkMetadataLabels.of(
        context,
      ).youtubeTitleRequired,
      _PostFailureKind.invalidYoutubeDescription =>
        CommunityWorkMetadataLabels.of(context).youtubeDescriptionInvalid,
      _PostFailureKind.googleNotConfigured =>
        l10n.communityGoogleSignInNotConfigured,
      _PostFailureKind.serverNotConfigured =>
        l10n.communityPostErrorServerNotConfigured,
      _PostFailureKind.googleAccountBusy => l10n.communityGoogleAccountBusy,
      _PostFailureKind.pendingVideoUnavailable =>
        l10n.communityPostErrorPendingVideoUnavailable,
      _PostFailureKind.uploadedByOtherAccount => switch (error.email) {
        final email? => l10n.communityPostErrorUploadedByAccount(email),
        null => l10n.communityPostErrorUploadedByAnotherAccount,
      },
      _PostFailureKind.accountChanged => l10n.communityPostErrorAccountChanged(
        error.email!,
      ),
      _PostFailureKind.youtubePermissionDenied =>
        l10n.communityPostErrorYoutubePermission,
      _PostFailureKind.noVideoId => l10n.communityPostErrorNoVideoId,
      _PostFailureKind.unreadableVideo =>
        l10n.communityPostVideoLengthUnavailable,
      _PostFailureKind.scheduleTooSoon => l10n.communityPostScheduleTooSoon(
        _minimumScheduleLead.inMinutes,
      ),
      _PostFailureKind.postQuotaUsedUp => communityPostQuotaUsedUpText(
        l10n,
        error.resetsAt ?? nextYoutubeQuotaReset(DateTime.now()),
      ),
      _PostFailureKind.videoNotRecent => l10n.communityErrorVideoNotRecent,
      _PostFailureKind.videoAgeRestricted =>
        l10n.communityErrorVideoAgeRestricted,
    };
  }

  /// Parts of the error line not to break midway: the date and the time
  /// posting is possible again (so "오후 5:00" stays on one line).
  List<String> _errorKeep(AppLocalizations l10n, Object error) {
    final resetsAt = error is _PostFailure ? error.resetsAt : null;
    if (resetsAt == null) return const [];
    final shown = postQuotaResetLabels(l10n.localeName, resetsAt.toLocal());
    return [shown.date, shown.time];
  }

  void _showCopyError(CommunityFieldCopyError error, int maxLength) {
    if (!mounted) return;
    final labels = CommunityWorkMetadataLabels.of(context);
    final message = error == CommunityFieldCopyError.invalidYoutubeDescription
        ? labels.youtubeDescriptionInvalid
        : labels.copyTooLong(maxLength);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final retainedVideoId = _youtubeVideoId;
    final registrationClosed = _registrationClosed != null;
    // After the upload, the NIARIM title/description stay editable until
    // the work is registered (a retry then registers the edited text). The
    // YouTube title/description below are already on YouTube and stay
    // locked; changing those after registration is the settings screen's
    // YouTube settings (item 35), not this form.
    final canEditUploadedMetadata =
        retainedVideoId != null && !registrationClosed;
    // A kept upload session already carries the YouTube title,
    // description, privacy and declarations: lock that side exactly as
    // after the upload, so an edit here cannot silently diverge from
    // what the resumed upload registers.
    final youtubeSideLocked =
        retainedVideoId != null || _pendingSessionUri != null;
    final error = _error;
    if (_revealErrors && error != null && !identical(error, _revealedError)) {
      _revealedError = error;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final notice = _errorNoticeKey.currentContext;
        if (notice == null || !notice.mounted) return;
        Scrollable.ensureVisible(
          notice,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 250),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });
    }
    final barButtonStyle = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      padding: const EdgeInsets.symmetric(horizontal: 20),
    );
    // PCでは左に題名・説明、右に動画・サムネイル・公開設定の2カラム。
    final leftSection = <Widget>[
      TextField(
        key: const Key('communityPostTitle'),
        controller: _titleController,
        enabled: !_busy && (retainedVideoId == null || canEditUploadedMetadata),
        onChanged: canEditUploadedMetadata
            ? (value) => _savePendingMetadata(title: value)
            : null,
        maxLength: 100,
        decoration: InputDecoration(
          labelText: l10n.communityPostTitleLabel,
          border: const OutlineInputBorder(),
        ),
      ),
      CommunityPostCopyButton(
        key: const Key('copyNiarimTitleToYoutube'),
        source: _titleController,
        destination: _youtubeTitleController,
        enabled: !_busy && !_restoringPending && !youtubeSideLocked,
        maxLength: 100,
        label: CommunityWorkMetadataLabels.of(context).copyTitleToYoutube,
        onError: _showCopyError,
      ),
      const SizedBox(height: 12),
      TextField(
        key: const Key('communityPostYoutubeTitle'),
        controller: _youtubeTitleController,
        enabled: !_busy && !youtubeSideLocked,
        maxLength: 100,
        decoration: InputDecoration(
          labelText: CommunityWorkMetadataLabels.of(context).youtubeTitle,
          border: const OutlineInputBorder(),
        ),
      ),
      CommunityPostCopyButton(
        key: const Key('copyYoutubeTitleToNiarim'),
        source: _youtubeTitleController,
        destination: _titleController,
        enabled: !_busy && !_restoringPending && !youtubeSideLocked,
        maxLength: 100,
        label: CommunityWorkMetadataLabels.of(context).copyTitleToNiarim,
        onError: _showCopyError,
      ),
      const SizedBox(height: 12),
      TextField(
        key: const Key('communityPostDescription'),
        controller: _descriptionController,
        enabled: !_busy && (retainedVideoId == null || canEditUploadedMetadata),
        onChanged: canEditUploadedMetadata
            ? (value) => _savePendingMetadata(description: value)
            : null,
        minLines: 2,
        maxLines: 5,
        maxLength: 2000,
        decoration: InputDecoration(
          labelText: CommunityWorkMetadataLabels.of(context).description,
          hintText: CommunityWorkMetadataLabels.of(context).descriptionHint,
          border: const OutlineInputBorder(),
        ),
      ),
      // The same note as the settings screen's edit dialog: only
      // the NIARIM side changes here, never YouTube's.
      if (canEditUploadedMetadata) ...[
        const SizedBox(height: 6),
        wordsText(
          context,
          CommunityWorkMetadataLabels.of(context).info,
          key: const Key('communityPostUploadedMetadataNote'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
      CommunityPostCopyButton(
        key: const Key('copyNiarimDescriptionToYoutube'),
        source: _descriptionController,
        destination: _youtubeDescriptionController,
        enabled: !_busy && !_restoringPending && !youtubeSideLocked,
        maxLength: 5000,
        youtubeDescription: true,
        label: CommunityWorkMetadataLabels.of(context).copyDescriptionToYoutube,
        onError: _showCopyError,
      ),
      const SizedBox(height: 12),
      TextField(
        key: const Key('communityPostYoutubeDescription'),
        controller: _youtubeDescriptionController,
        enabled: !_busy && !youtubeSideLocked,
        minLines: 2,
        maxLines: 5,
        maxLength: 5000,
        decoration: InputDecoration(
          labelText: CommunityWorkMetadataLabels.of(context).youtubeDescription,
          hintText: CommunityWorkMetadataLabels.of(
            context,
          ).youtubeDescriptionHint,
          border: const OutlineInputBorder(),
        ),
      ),
      CommunityPostCopyButton(
        key: const Key('copyYoutubeDescriptionToNiarim'),
        source: _youtubeDescriptionController,
        destination: _descriptionController,
        enabled: !_busy && !_restoringPending && !youtubeSideLocked,
        maxLength: 2000,
        label: CommunityWorkMetadataLabels.of(context).copyDescriptionToNiarim,
        onError: _showCopyError,
      ),
    ];
    final rightSection = <Widget>[
      const SizedBox(height: 12),
      OutlinedButton.icon(
        key: const Key('communityPostPickVideo'),
        onPressed: _busy || retainedVideoId != null ? null : _pickVideo,
        icon: const Icon(Icons.video_file_outlined),
        label: Text(
          _videoFile == null
              ? l10n.communityPostPickVideo
              : _videoFile!.path.split(Platform.pathSeparator).last,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      if (_videoFile == null && retainedVideoId == null) ...[
        const SizedBox(height: 6),
        wordsText(
          context,
          l10n.communityPostVideoHint,
          key: const Key('communityPostVideoHint'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
      const SizedBox(height: 12),
      Text(
        l10n.communityPostThumbnailHeading,
        style: Theme.of(context).textTheme.titleSmall,
      ),
      const SizedBox(height: 6),
      if (_thumbnailFile != null) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(
            _thumbnailFile!,
            key: const Key('communityPostThumbnailPreview'),
            height: 155,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) =>
                Text(l10n.communityPostThumbnailUnreadable),
          ),
        ),
        const SizedBox(height: 6),
        if (_thumbnailApplied) Text(l10n.communityPostThumbnailApplied),
      ] else
        Text(l10n.communityPostThumbnailAutoHint),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            key: const Key('communityPostChooseThumbnail'),
            onPressed: _busy || _thumbnailApplied ? null : _pickThumbnail,
            icon: const Icon(Icons.image_outlined),
            label: Text(l10n.communityPostThumbnailPickImage),
          ),
          OutlinedButton.icon(
            key: const Key('communityPostChooseVideoFrame'),
            onPressed: _busy || _videoFile == null || _thumbnailApplied
                ? null
                : _pickVideoFrame,
            icon: const Icon(Icons.movie_filter_outlined),
            label: Text(l10n.communityPostThumbnailPickFrame),
          ),
          if (_thumbnailFile != null && !_thumbnailApplied)
            TextButton(
              onPressed: _busy ? null : _useAutomaticThumbnail,
              child: Text(l10n.communityPostThumbnailUseAuto),
            ),
        ],
      ),
      const SizedBox(height: 8),
      // 作品広場の横画面・縦画面のどちらに出すか。動画の縦横比から
      // 選んだ側が初めから選ばれていて、投稿する人は選び直せる
      // （所有者の判断、2026-12-01）。読み終えるまでは押せない。
      if (_videoFile != null || retainedVideoId != null) ...[
        const SizedBox(height: 4),
        Text(
          l10n.communityOrientationTitle,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 6),
        CommunityOrientationSwitch(
          keyPrefix: 'communityPostOrientation',
          padding: EdgeInsets.zero,
          value: _isShort
              ? CommunityOrientation.portrait
              : CommunityOrientation.landscape,
          onChanged:
              _busy || _orientationChecking || _registrationClosed != null
              ? null
              : (side) => _chooseOrientation(
                  side.isPortrait,
                  retained:
                      retainedVideoId != null || _pendingSessionUri != null,
                ),
        ),
        if (!_orientationChecking) ...[
          const SizedBox(height: 4),
          wordsText(
            context,
            switch (_detectedPortrait) {
              null => l10n.communityOrientationHelp,
              final detected when detected == _isShort =>
                l10n.communityPostOrientationDetected,
              _ => l10n.communityPostOrientationDiffers,
            },
            key: const Key('communityPostOrientationNote'),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 8),
      ],
      Builder(
        builder: (context) {
          final labels = CommunityPostVisibilityLabels.of(context);
          final canChange = !_busy && !youtubeSideLocked;
          return RadioGroup<String>(
            groupValue: _youtubePrivacyStatus,
            onChanged: (value) {
              if (canChange && value != null) {
                setState(() => _youtubePrivacyStatus = value);
              }
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  labels.heading,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                RadioListTile<String>(
                  key: const Key('communityPostYouTubeUnlisted'),
                  contentPadding: EdgeInsets.zero,
                  value: 'unlisted',
                  enabled: canChange,
                  title: Text(labels.unlistedTitle),
                  subtitle: Text(labels.unlistedHelp),
                ),
                RadioListTile<String>(
                  key: const Key('communityPostYouTubePublic'),
                  contentPadding: EdgeInsets.zero,
                  value: 'public',
                  enabled: canChange,
                  title: Text(labels.publicTitle),
                  subtitle: Text(labels.publicHelp),
                ),
                RadioListTile<String>(
                  key: const Key('communityPostYouTubePrivate'),
                  contentPadding: EdgeInsets.zero,
                  value: 'private',
                  enabled: canChange,
                  title: Text(l10n.communityPostVisibilityPrivateTitle),
                  subtitle: Text(l10n.communityPostVisibilityPrivateHelp),
                ),
                RadioListTile<String>(
                  key: const Key('communityPostYouTubeScheduled'),
                  contentPadding: EdgeInsets.zero,
                  value: 'scheduled',
                  enabled: canChange,
                  title: Text(l10n.communityPostVisibilityScheduledTitle),
                  subtitle: Text(l10n.communityPostVisibilityScheduledHelp),
                ),
                if (_youtubePrivacyStatus == 'scheduled')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _scheduledPublishAt == null
                              ? l10n.communityPostScheduleUnset
                              : l10n.communityPostScheduleAt(
                                  _scheduledPublishAt!.toLocal(),
                                ),
                          key: const Key('communityPostScheduleLabel'),
                        ),
                        const SizedBox(height: 6),
                        OutlinedButton.icon(
                          key: const Key('communityPostChooseSchedule'),
                          onPressed: canChange ? _pickSchedule : null,
                          icon: const Icon(Icons.schedule),
                          label: Text(
                            _scheduledPublishAt == null
                                ? l10n.communityPostScheduleChoose
                                : l10n.communityPostScheduleChange,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_youtubePrivacyStatus == 'unlisted')
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      labels.unlistedDisclosure,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
      if (!_restoringPending && !youtubeSideLocked) ...[
        _YoutubeDeclaration(
          key: const Key('communityYoutubeSyntheticMedia'),
          question: l10n.communityPostYoutubeSyntheticQuestion,
          help: l10n.communityPostYoutubeSyntheticHelp,
          value: _youtubeContainsSyntheticMedia,
          enabled: !_busy,
          onChanged: (value) => _setYoutubeDeclarations(synthetic: value),
        ),
        _YoutubeDeclaration(
          key: const Key('communityYoutubeMadeForKids'),
          question: l10n.communityPostYoutubeKidsQuestion,
          help: l10n.communityPostYoutubeKidsHelp,
          value: _youtubeMadeForKids,
          enabled: !_busy,
          onChanged: (value) => _setYoutubeDeclarations(madeForKids: value),
        ),
      ] else if (youtubeSideLocked)
        Text(l10n.communityPostYoutubeDeclarationsStudio),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _containsGenerativeAiImageOrVideo,
        onChanged: _busy
            ? null
            : (value) async {
                setState(() => _containsGenerativeAiImageOrVideo = value);
                if (retainedVideoId != null || _pendingSessionUri != null) {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool(_pendingAiImageVideoKey, value);
                }
              },
        title: Text(l10n.communityContainsGenerativeAiImageVideo),
        subtitle: Text(l10n.communityContainsGenerativeAiImageVideoHelp),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _isNiarimPublished,
        onChanged: _busy
            ? null
            : (value) async {
                setState(() => _isNiarimPublished = value);
                if (retainedVideoId != null || _pendingSessionUri != null) {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool(_pendingPublishedKey, value);
                }
              },
        title: Text(l10n.communityPostShowInPlaza),
        subtitle: Text(l10n.communityPostShowInPlazaHelp),
      ),
      if (retainedVideoId != null) ...[
        const SizedBox(height: 8),
        Card(
          color: scheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.cloud_done_outlined,
                      color: scheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        [
                          l10n.communityPostUploadedHeading,
                          l10n.communityYoutubeVideoIdLabel(retainedVideoId),
                          if (_uploadAccountEmail case final email?)
                            l10n.communityPostUploadedAccount(email),
                          if (!registrationClosed) l10n.communityPostNoReupload,
                        ].join('\n'),
                        style: TextStyle(color: scheme.onSecondaryContainer),
                      ),
                    ),
                  ],
                ),
                // Closed: the action bar's only button cancels.
                if (!registrationClosed) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy ? null : _discardPendingUpload,
                      child: Text(l10n.communityPostDiscardPending),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
      if (_busy && retainedVideoId == null) ...[
        const SizedBox(height: 12),
        // YouTubeへのアップロードは数分かかることがある。アップロード
        // の間は、無料会員の画面の上にバナー広告を出す（メイキング
        // の書き出しと同じ仕組み。ふだんの投稿画面には出さない）。
        if (_status == _PostStatus.uploading)
          AdProcessingScope(
            child: LinearProgressIndicator(
              value: _progress > 0 ? displayProgressValue(_progress) : null,
            ),
          )
        else
          LinearProgressIndicator(
            value: _progress > 0 ? displayProgressValue(_progress) : null,
          ),
      ],
      if (_restoringPending) ...[
        const SizedBox(height: 12),
        const LinearProgressIndicator(),
      ],
      if (_status != null) ...[
        const SizedBox(height: 12),
        Text(
          _statusText(l10n, _status!),
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      ],
      if (_error != null) ...[
        const SizedBox(height: 8),
        IconNotice.caution(
          l10n.communityPostErrorLabel(_errorText(l10n, _error!)),
          key: _errorNoticeKey,
          liveRegion: true,
          keep: _errorKeep(l10n, _error!),
        ),
      ],
      const SizedBox(height: 20),
    ];
    return PopScope(
      canPop: !_busy && !_hasUnsavedInput,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_busy) {
          _handleBusyBack();
        } else if (_hasUnsavedInput) {
          _confirmDiscardAndPop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: FitOrHideTitle(l10n.communityPostButton),
          actions: [
            if (_uploadCancellation case final cancellation?)
              IconButton(
                key: const Key('communityPostCancelUpload'),
                tooltip: l10n.communityPostCancelUpload,
                onPressed: cancellation.isCancelled
                    ? null
                    : () => setState(() {
                        _uploadCancelConfirmed = true;
                        cancellation.cancel();
                      }),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            // The persistent action bar must wrap its content vertically.
            // An unconstrained Center otherwise expands to the full available
            // height in some layouts and leaves the scrollable form at 0px.
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isPcLayout(context)
                      ? pcContentMaxWidth(context)
                      : desktopCenteredMaxWidth(context),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: registrationClosed
                        ? FilledButton.icon(
                            key: const Key('communityPostDiscardClosedButton'),
                            onPressed: _busy ? null : _discardPendingUpload,
                            style: barButtonStyle,
                            icon: const Icon(Icons.close),
                            label: Text(l10n.communityPostDiscardPending),
                          )
                        : FilledButton.icon(
                            key: const Key('communityPostSubmitButton'),
                            onPressed:
                                _busy || _submitInFlight || _restoringPending
                                ? null
                                : _submit,
                            style: barButtonStyle,
                            icon: _busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    retainedVideoId == null
                                        ? Icons.cloud_upload_outlined
                                        : Icons.refresh,
                                  ),
                            label: Text(
                              retainedVideoId == null
                                  ? l10n.communityPostSubmitUpload
                                  : l10n.communityPostSubmitRetry,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
        body: desktopCentered(
          context,
          SingleChildScrollView(
            // 末尾は固定の投稿段のすぐ上で切れて見えないよう余白を取る。
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            child: PcTwoColumn(
              left: leftSection,
              right: rightSection,
              verticalGap: 12,
            ),
          ),
          maxWidth: isPcLayout(context) ? pcContentMaxWidth(context) : null,
        ),
      ),
    );
  }
}

class _YoutubeDeclaration extends StatelessWidget {
  const _YoutubeDeclaration({
    super.key,
    required this.question,
    required this.help,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String question;
  final String help;
  final bool? value;
  final bool enabled;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return RadioGroup<bool>(
      groupValue: value,
      onChanged: onChanged,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              question,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Text(help),
          for (final answer in [true, false])
            RadioListTile<bool>(
              contentPadding: EdgeInsets.zero,
              enabled: enabled,
              value: answer,
              title: Text(
                answer ? l10n.customAutomationYes : l10n.customAutomationNo,
              ),
            ),
        ],
      ),
    );
  }
}
