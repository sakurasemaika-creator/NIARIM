import 'dart:async';
import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../services/api/niarim_api_exception.dart';
import '../../services/api/niarim_api_models.dart';
import '../../services/community_service.dart';
import '../../services/youtube_thumbnail_service.dart';
import '../../services/youtube_upload_service.dart';
import '../../utils/youtube_quota_day.dart';

/// What went wrong, in the viewer's language, with what they can do next.
///
/// The text of [error] itself is never shown: the backend writes its
/// messages in Japanese only, and platform exceptions are written for
/// developers. Anything not recognised falls back to a generic message.
String communityErrorText(AppLocalizations l10n, Object error) {
  if (error is NiarimApiException) {
    return communityApiErrorCodeText(
          l10n,
          error.code,
          postQuotaResetsAt: ApiPostQuota.resetsAtIn(error.body),
        ) ??
        _apiStatusText(l10n, error);
  }
  if (error is GoogleSignInException) {
    return error.code == GoogleSignInExceptionCode.canceled
        ? l10n.communityErrorSignInCanceled
        : l10n.communityErrorGoogleSignIn;
  }
  if (error is CommunityOrientationNotSavedException) {
    return l10n.communityErrorOrientationNotSaved;
  }
  if (error is YoutubeThumbnailException) {
    return l10n.communityErrorYoutubeThumbnail;
  }
  if (error is YoutubeUploadException) return l10n.communityErrorYoutubeUpload;
  if (error is FileSystemException) return l10n.communityErrorVideoFile;
  if (error is SocketException ||
      error is TimeoutException ||
      error is http.ClientException) {
    return l10n.communityErrorNetwork;
  }
  if (error is UnsupportedError) return l10n.communityErrorUnsupported;
  return l10n.communityErrorGeneric;
}

/// The message for a backend error [code] (the `code` field of its error
/// reply), or null when the code has no message of its own and the HTTP
/// status should decide instead.
///
/// [postQuotaResetsAt] is when the day's posts come back, from the
/// `POST_QUOTA_EXCEEDED` reply (`resetsAt`); without it, the next midnight
/// in US Pacific Time ([nextYoutubeQuotaReset]).
String? communityApiErrorCodeText(
  AppLocalizations l10n,
  String? code, {
  DateTime? postQuotaResetsAt,
}) => switch (code) {
  'TAG_LIMIT_EXCEEDED' => l10n.communityErrorTagLimitExceeded(
    CommunityService.maxTagsPerWork,
  ),
  'TAG_TOO_LONG' => l10n.communityErrorTagTooLong,
  'TAG_UPDATE_CONFLICT' => l10n.communityErrorTagUpdateConflict,
  'TAG_NG_WORD_BLOCKED' => l10n.communityErrorTagNgWordBlocked,
  'OPERATOR_NG_BLOCKED' => l10n.communityErrorOperatorNgBlocked,
  'TAG_NG_WORD_LIMIT_EXCEEDED' => l10n.communityErrorTagNgWordLimitExceeded(
    CommunityService.maxTagNgWordsPerWork,
  ),
  'WORK_CHANGED' => l10n.communityErrorWorkChanged,
  'VIDEO_NOT_FOUND' => l10n.communityErrorVideoNotFound,
  'VIDEO_NOT_RECENT' => l10n.communityErrorVideoNotRecent,
  'VIDEO_AGE_RESTRICTED' => l10n.communityErrorVideoAgeRestricted,
  'VIDEO_ALREADY_REGISTERED' => l10n.communityErrorVideoAlreadyRegistered,
  'WORK_DELETED' => l10n.communityErrorWorkDeleted,
  'VIDEO_REGISTRATION_CONFLICT' => l10n.communityErrorVideoRegistrationConflict,
  'POST_QUOTA_EXCEEDED' => communityPostQuotaUsedUpText(
    l10n,
    postQuotaResetsAt ?? nextYoutubeQuotaReset(DateTime.now()),
  ),
  'POSTING_SUSPENDED' => l10n.communityErrorPostingSuspended,
  'RATE_LIMITED' => l10n.apiErrorTooManyActions,
  _ => null,
};

/// The message for an [error] the server refused because this account sent
/// too many actions in a short time, or null for any other error. Screens
/// with their own failure wording use it first, so the person knows waiting
/// is enough (the server did nothing, so nothing is uncertain).
String? tooManyActionsText(AppLocalizations l10n, Object? error) =>
    error is NiarimApiException && error.isTooManyActions
    ? l10n.apiErrorTooManyActions
    : null;

/// The day's posts are used up: says when posting is possible again,
/// [resetsAt] in this device's date and time.
///
/// The posting day is YouTube's quota day. It changes at midnight US Pacific
/// Time (17:00 in Japan in winter, 16:00 during US daylight saving), when
/// YouTube's 100 uploads a day come back, so "after the date changes" was
/// wrong for most of the world.
String communityPostQuotaUsedUpText(AppLocalizations l10n, DateTime resetsAt) {
  final shown = postQuotaResetLabels(l10n.localeName, resetsAt.toLocal());
  return l10n.communityErrorPostQuotaUntil(shown.date, shown.time);
}

/// The date and the time [communityPostQuotaUsedUpText] writes for the
/// local time [local] (to keep each on one line).
({String date, String time}) postQuotaResetLabels(
  String localeName,
  DateTime local,
) => (
  date: DateFormat.MMMd(localeName).format(local),
  time: DateFormat.jm(localeName).format(local),
);

String _apiStatusText(AppLocalizations l10n, NiarimApiException error) {
  if (error.isNetworkError) return l10n.communityErrorNetwork;
  if (error.isUnauthorized) return l10n.communityErrorSignInRequired;
  if (error.isForbidden) return l10n.communityErrorForbidden;
  if (error.isNotFound) return l10n.communityErrorNotFound;
  if (error.isRateLimited) return l10n.communityErrorRateLimited;
  if (error.isServerError) return l10n.communityErrorServer;
  return l10n.communityErrorGeneric;
}
