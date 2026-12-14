import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../services/community_service.dart';
import '../../widgets/app_toast_messenger.dart';
import 'community_error_text.dart';

/// Waits for a work-plaza edit or toggle (a tag, a bookmark, a follow, a
/// repost...) and, when the server refused it or never received it (the
/// edit returns false; it has been undone by then), tells the viewer why.
/// Null (nothing to do) and true (done) say nothing.
Future<void> reportFailedCommunityEdit(
  BuildContext context,
  CommunityService service,
  Future<bool?> edit,
) async {
  final revision = service.accountRevision;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context)!;
  if (await edit != false) return;
  if (!context.mounted || service.accountRevision != revision) return;
  final error = service.lastError;
  messenger?.showSnackBar(
    SnackBar(
      content: Text(
        error?.isUnauthorized ?? false
            ? l10n.communityEditSignInRequired
            // A refusal the server explains (tag limit, a concurrent
            // change...) says so; anything else asks to retry.
            : communityApiErrorCodeText(l10n, error?.code) ??
                  l10n.communityEditFailed,
      ),
    ),
  );
}

/// Toggles a bookmark and tells the viewer what happened, in words:
/// 「この作品をブックマークしました」 when it goes on, and the removal
/// wording when it comes off. A refusal keeps the failure wording above.
Future<void> reportCommunityBookmarkToggle(
  BuildContext context,
  CommunityService service,
  String workId,
) {
  final turningOn = !service.isBookmarked(workId);
  return _reportCommunityToggle(
    context,
    service,
    service.toggleBookmark(workId),
    (l10n) => turningOn
        ? l10n.communityBookmarkAddedMessage
        : l10n.communityBookmarkRemovedMessage,
    toastKey: const ValueKey('community-bookmark-toggle-toast'),
  );
}

/// The recommend (repost) twin of [reportCommunityBookmarkToggle]:
/// 「この作品をおすすめしました」 / the removal wording.
Future<void> reportCommunityRecommendToggle(
  BuildContext context,
  CommunityService service,
  String workId,
) {
  final turningOn = !service.isRepostedBySelf(workId);
  return _reportCommunityToggle(
    context,
    service,
    service.toggleRepost(workId),
    (l10n) => turningOn
        ? l10n.communityRecommendAddedMessage
        : l10n.communityRecommendRemovedMessage,
    toastKey: const ValueKey('community-recommend-toggle-toast'),
  );
}

Future<void> _reportCommunityToggle(
  BuildContext context,
  CommunityService service,
  Future<bool?> edit,
  String Function(AppLocalizations l10n) successMessage, {
  required Key toastKey,
}) async {
  final revision = service.accountRevision;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context)!;
  final result = await edit;
  if (!context.mounted || service.accountRevision != revision) return;
  if (result == null) return;
  if (result) {
    // A toast, not a dialog: it never stops the viewer. The app toast
    // messenger shows it at the bottom and a rapid second tap replaces
    // the first notice (same key) instead of queueing a contradictory
    // one behind it.
    showOwnSnackBar(
      context,
      SnackBar(
        key: toastKey,
        content: Text(successMessage(l10n)),
        duration: const Duration(seconds: 2),
        // Floating like every other toast (the theme's shape), stated here
        // so the fade in/out always applies instead of depending on the
        // ambient theme: a fixed SnackBar only grows in height and pops.
        behavior: SnackBarBehavior.floating,
        // 下部の操作列より上に出す。縦画面モードの下部3行（タイトル・
        // 投稿者・操作＝106px）と重なると、知らせが出ている2秒間
        // 閉じる・ブックマーク・フォローが押せなかった（SnackBarの面は
        // hitTestBehaviorを変えても下へ通らない）。作品広場・詳細でも
        // 下端の操作を塞がない同じ高さにする。
        margin: const EdgeInsets.fromLTRB(15, 5, 15, 118),
      ),
    );
    return;
  }
  final error = service.lastError;
  messenger?.showSnackBar(
    SnackBar(
      content: Text(
        error?.isUnauthorized ?? false
            ? l10n.communityEditSignInRequired
            : communityApiErrorCodeText(l10n, error?.code) ??
                  l10n.communityEditFailed,
      ),
    ),
  );
}
