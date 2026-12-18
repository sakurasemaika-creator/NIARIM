import 'niarim_api_client.dart';
import 'niarim_api_models.dart';

/// Visibility of a YouTube video at the moment it is opened. A missing
/// public video cannot be identified as deleted versus private without
/// owner credentials, so [unavailable] is intentionally separate.
enum CommunityPlaybackStatus {
  checking,
  available,
  deleted,
  private,
  unavailable,
  unknown,
}

/// The result of a playback check. [viewCount], [likeCount] and
/// [commentCount] are the counts freshly observed from YouTube when the
/// work is opened; they are absent when YouTube did not return them. A
/// previously shown count stays on screen until a fresh one arrives.
/// [youtubeMadeForKids] is true only when YouTube freshly reported the
/// video as made for kids; it is absent otherwise (including when the
/// video is not made for kids).
/// [youtubeAgeRestricted] is true only when YouTube freshly reported the
/// video as age-restricted (a restriction applied after posting); it is
/// absent otherwise. The work stays listed, and the app shows a "Watch
/// on YouTube" button instead of the embedded player.
class PlaybackStatusResult {
  const PlaybackStatusResult({
    required this.status,
    this.viewCount,
    this.likeCount,
    this.commentCount,
    this.youtubeMadeForKids,
    this.youtubeAgeRestricted,
    this.authorBlockedByViewer = false,
  });

  final CommunityPlaybackStatus status;
  final int? viewCount;
  final int? likeCount;
  final int? commentCount;
  final bool? youtubeMadeForKids;
  final bool? youtubeAgeRestricted;

  /// The server opened the work read only because the viewer blocked its
  /// author ([blockedAuthorViewQuery]).
  final bool authorBlockedByViewer;
}

/// The query with which the app asks to read, and only read, a work by an
/// author the viewer blocked (the ranking's "show for now"). The server
/// answers such reads with `authorBlockedByViewer: true`; every other read
/// and every write of that work keeps the block's refusal.
const Map<String, String> blockedAuthorViewQuery = {'blockedAuthor': 'view'};

int? _parseCount(Object? value) {
  if (value is int) return value;
  if (value is String) return int.tryParse(value);
  return null;
}

enum RankingPeriod {
  all('all'),
  year('yearly'),
  month('monthly'),
  week('weekly'),
  day('daily'),
  bookmarks('bookmarks'),
  reposts('reposts'),
  repostYear('yearly', metric: 'reposts'),
  repostMonth('monthly', metric: 'reposts'),
  repostWeek('weekly', metric: 'reposts'),
  repostDay('daily', metric: 'reposts');

  const RankingPeriod(this.pathValue, {this.metric});
  final String pathValue;

  /// Period rankings rank bookmarks unless this names recommendations.
  final String? metric;
}

enum CommunityTagAction { add, remove, rename, lock, unlock }

class CommunityApi {
  final NiarimApiClient _client;

  const CommunityApi(this._client);

  /// Exchanges a verified Google ID token for a long-lived NIARIM login
  /// session (POST /auth/session), so the sign-in survives restarts
  /// without showing Google's account chooser. Returns the raw grant
  /// (`sessionToken`, `niarimUserId`, `expiresAtEpochMs`).
  Future<Map<String, dynamic>> createAuthSession(String googleIdToken) =>
      _client.postJson('/auth/session', bearerToken: googleIdToken);

  /// Revokes a NIARIM login session (DELETE /auth/session) on explicit
  /// logout. Idempotent on the backend.
  Future<void> revokeAuthSession(String sessionToken) async {
    await _client.deleteJson('/auth/session', bearerToken: sessionToken);
  }

  Future<void> report({
    String? workId,
    String? authorId,
    required String reason,
  }) async {
    await _client.postJson(
      '/reports',
      body: {'workId': ?workId, 'authorId': ?authorId, 'reason': reason},
    );
  }

  Future<Set<String>> blockedAuthors() async {
    final response = await _client.getJson('/me/blocks', authenticated: true);
    final ids = response['blockedUserIds'];
    if (ids is! List) throw const FormatException('Invalid block list');
    return ids.whereType<String>().toSet();
  }

  Future<void> setAuthorBlocked(String authorId, bool blocked) async {
    if (blocked) {
      await _client.postJson('/blocks', body: {'blockedUserId': authorId});
    } else {
      await _client.deleteJson('/blocks/${Uri.encodeComponent(authorId)}');
    }
  }

  /// Existing list API remains available for callers needing only one page.
  Future<List<ApiWork>> latestWorks({int? limit, String? cursor}) async =>
      (await latestWorksPage(limit: limit, cursor: cursor)).works;

  Future<ApiWorkPage> latestWorksPage({
    int? limit,
    String? cursor,
    String? query,
    bool tagMode = false,
    bool exact = false,
  }) async {
    final json = await _client.getJson(
      '/works/latest',
      authenticated: true,
      query: {
        if (limit != null) 'limit': '$limit',
        'cursor': ?cursor,
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        if (tagMode) 'tagMode': 'true',
        if (exact) 'exact': 'true',
      },
    );
    return ApiWorkPage.fromJson(json);
  }

  /// YouTube comments are fetched only after an explicit viewer action.
  ///
  /// [blockedAuthorView] reads a work by an author the viewer blocked
  /// ([blockedAuthorViewQuery]).
  Future<Map<String, dynamic>> youtubeComments(
    String workId, {
    bool blockedAuthorView = false,
  }) => _client.getJson(
    '/works/${Uri.encodeComponent(workId)}/youtube-comments',
    authenticated: true,
    query: {'limit': '100', if (blockedAuthorView) ...blockedAuthorViewQuery},
  );

  /// NIARIM-authored description is stored outside the indexing GSIs.
  Future<Map<String, dynamic>> workMetadata(
    String workId, {
    bool blockedAuthorView = false,
  }) => _client.getJson(
    '/works/${Uri.encodeComponent(workId)}/metadata',
    authenticated: true,
    query: blockedAuthorView ? blockedAuthorViewQuery : null,
  );

  Future<Map<String, dynamic>> updateWorkMetadata(
    String workId, {
    required String title,
    required String description,
  }) => _client.patchJson(
    '/works/${Uri.encodeComponent(workId)}/metadata',
    body: {'title': title, 'description': description},
    retries: 1,
  );

  Future<PlaybackStatusResult> playbackStatus(
    String workId, {
    bool blockedAuthorView = false,
  }) async {
    final json = await _client.getJson(
      '/works/${Uri.encodeComponent(workId)}/playback-status',
      authenticated: true,
      query: blockedAuthorView ? blockedAuthorViewQuery : null,
    );
    return PlaybackStatusResult(
      status: switch (json['status']) {
        'available' => CommunityPlaybackStatus.available,
        'deleted' => CommunityPlaybackStatus.deleted,
        'private' => CommunityPlaybackStatus.private,
        'unavailable' => CommunityPlaybackStatus.unavailable,
        _ => CommunityPlaybackStatus.unknown,
      },
      likeCount: _parseCount(json['likeCount']),
      commentCount: _parseCount(json['commentCount']),
      viewCount: _parseCount(json['viewCount']),
      youtubeMadeForKids: json['youtubeMadeForKids'] is bool
          ? json['youtubeMadeForKids'] as bool
          : null,
      youtubeAgeRestricted: json['youtubeAgeRestricted'] is bool
          ? json['youtubeAgeRestricted'] as bool
          : null,
      authorBlockedByViewer: json['authorBlockedByViewer'] == true,
    );
  }

  /// Visibility-only status for ranking slots already on screen.
  /// The backend returns no private titles, author names or thumbnails.
  Future<Set<String>> unavailableRankingIds(List<String> ids) async =>
      (await rankingVisibility(ids)).hidden;

  /// The same check, with the works whose author the viewer blocked (the
  /// server still counts them visible: the ranking keeps their place).
  Future<RankingVisibility> rankingVisibility(List<String> ids) async {
    if (ids.isEmpty) return const RankingVisibility(hidden: {});
    if (ids.length > 50) {
      throw ArgumentError.value(ids.length, 'ids', 'At most 50 IDs');
    }
    final json = await _client.getJson(
      '/ranking/visibility',
      authenticated: true,
      query: {'ids': ids.join(',')},
    );
    final visibility = json['visibility'];
    if (visibility is! Map<String, dynamic>) {
      throw const FormatException('Ranking visibility response is invalid');
    }
    final blocked = json['authorBlockedByViewer'];
    return RankingVisibility(
      hidden: {
        for (final id in ids)
          if (visibility[id] != true) id,
      },
      authorBlockedByViewer: {
        if (blocked is List)
          for (final id in blocked)
            if (id is String && ids.contains(id)) id,
      },
    );
  }

  Future<ApiRankingPage> ranking(
    RankingPeriod period, {
    String? cursor,
    bool ascending = false,
    bool sortBookmarks = false,
  }) async {
    final json = await _client.getJson(
      '/ranking/${period.pathValue}',
      authenticated: true,
      query: {
        'cursor': ?cursor,
        if (ascending) 'ascending': 'true',
        if (sortBookmarks) 'sort': 'bookmarks',
        'metric': ?period.metric,
      },
    );
    return ApiRankingPage.fromJson(json);
  }

  /// OAuth token stays in this single authenticated request and is not saved.
  Future<Map<String, dynamic>> refreshYoutubeChannelInfo(
    String youtubeAccessToken,
  ) => _client.postJson(
    '/me/youtube-channel/refresh',
    body: {'youtubeAccessToken': youtubeAccessToken},
    authenticated: true,
  );

  /// The authenticated user's server-owned coin balance and entitlements.
  /// No user-id parameter: Google ID token resolves the NIARIM ID server-side.
  Future<Map<String, dynamic>> myRewardState() =>
      _client.getJson('/me/rewards', authenticated: true);

  /// Verify readiness before opening the Google Play Billing purchase
  /// sheet. Returns the account-bound obfuscated account id the backend
  /// issued for this signed-in account (passed to Billing as
  /// applicationUserName, so the purchase is bound to the account
  /// before money moves), an empty string when an older backend does
  /// not issue one yet, or null when checkout must not open.
  Future<String?> playPurchasePreflight() async {
    final result = await _client.getJson(
      '/me/premium/play/availability',
      authenticated: true,
    );
    final ready =
        result['enabled'] == true &&
        result['products'] is List &&
        (result['products'] as List).contains('niarim_premium_monthly') &&
        (result['products'] as List).contains('niarim_premium_yearly');
    if (!ready) return null;
    final obfuscated = result['obfuscatedAccountId'];
    return obfuscated is String ? obfuscated : '';
  }

  /// Google Play purchase token is sent only to the authenticated backend.
  Future<Map<String, dynamic>> verifyMyPlaySubscription({
    required String productId,
    required String purchaseToken,
  }) => _client.postJson(
    '/me/premium/play/verify',
    authenticated: true,
    body: {'productId': productId, 'purchaseToken': purchaseToken},
  );

  /// Asks the backend to cancel this account's Google Play subscription.
  /// The backend checks the token against the recorded purchase before it
  /// asks Google; the subscription stays valid until its period ends.
  Future<Map<String, dynamic>> cancelMyPlaySubscription({
    required String productId,
    required String purchaseToken,
  }) => _client.postJson(
    '/me/premium/play/cancel',
    authenticated: true,
    body: {'productId': productId, 'purchaseToken': purchaseToken},
  );

  /// The account's unified subscription premium, whichever store
  /// (Google Play / Microsoft Store) sold it.
  Future<Map<String, dynamic>> myPremium() =>
      _client.getJson('/me/premium', authenticated: true);

  /// Microsoft Store (Windows) purchase preflight: enabled only when
  /// the backend can verify collections with Microsoft.
  Future<Map<String, dynamic>> msStoreAvailability() =>
      _client.getJson('/me/premium/msstore/availability', authenticated: true);

  /// Collections ID key ticket for StoreContext on Windows.
  Future<Map<String, dynamic>> msStoreCollectionsTicket() =>
      _client.postJson('/me/premium/msstore/ticket', authenticated: true);

  /// The Microsoft Store ID key is sent only to the authenticated
  /// backend, which verifies it with Microsoft's collection API.
  Future<Map<String, dynamic>> verifyMyMsStoreSubscription({
    required String storeIdKey,
  }) => _client.postJson(
    '/me/premium/msstore/verify',
    authenticated: true,
    body: {'storeIdKey': storeIdKey},
  );

  /// Read-only server journal. Its opaque cursor remains account-scoped.
  Future<Map<String, dynamic>> myCoinHistory({
    String? cursor,
    int limit = 20,
  }) => _client.getJson(
    '/me/rewards/history',
    authenticated: true,
    query: {'limit': '$limit', 'cursor': ?cursor},
  );

  /// The backend issues a one-time, account-bound, 30-minute AdMob session.
  /// The offer shown before the tap must still match when it is accepted.
  Future<Map<String, dynamic>> beginRewardedAdSession({
    required int rewardCoins,
    required String offerVersion,
  }) => _client.postJson(
    '/me/rewards/ad-session',
    authenticated: true,
    body: {'rewardCoins': rewardCoins, 'offerVersion': offerVersion},
  );

  /// Starts a double-reward ad from the login bonus chain. The ticket comes
  /// from the daily claim (or the previous double reward); the server decides
  /// the amount and refuses a ticket that is used, replaced or out of date.
  Future<Map<String, dynamic>> beginLoginAdDoubleSession({
    required String ticket,
    required int rewardCoins,
    required String offerVersion,
  }) => _client.postJson(
    '/me/login-bonus/ad-session',
    authenticated: true,
    body: {
      'ticket': ticket,
      'rewardCoins': rewardCoins,
      'offerVersion': offerVersion,
    },
  );

  /// GET never creates a grant; consumedAtMs is committed with the wallet.
  Future<Map<String, dynamic>> rewardedAdStatus(String nonce) =>
      _client.getJson(
        '/me/rewards/ad-status',
        authenticated: true,
        query: {'nonce': nonce},
      );

  /// Price from authenticated server catalog. Never use local reference rates.
  Future<Map<String, dynamic>> fullPremiumCoinQuote({int months = 1}) {
    if (months != 1 && months != 12) {
      throw ArgumentError.value(months, 'months', 'Only 1 or 12 allowed');
    }
    return _client.getJson(
      '/me/rewards/quote',
      authenticated: true,
      query: {'target': 'fullPremium', 'months': '$months'},
    );
  }

  /// Exactly-once redemption; the stable request UUID MUST be reused after
  /// network timeout, rather than creating a fresh debit attempt.
  Future<Map<String, dynamic>> redeemFullPremiumCoins({
    required String requestId,
    required String priceVersion,
    int months = 1,
  }) {
    if (months != 1 && months != 12) {
      throw ArgumentError.value(months, 'months', 'Only 1 or 12 allowed');
    }
    return _client.postJson(
      '/me/rewards/redeem',
      authenticated: true,
      body: {
        'target': 'fullPremium',
        'months': months,
        'requestId': requestId,
        'priceVersion': priceVersion,
        'utcOffsetMinutes': redemptionUtcOffsetMinutes(),
      },
    );
  }

  /// Server-authoritative Full Premium quote for any supported shared period.
  Future<Map<String, dynamic>> flexiblePremiumCoinQuote({
    required String duration,
    required int quantity,
  }) => _client.getJson(
    '/me/rewards/quote',
    authenticated: true,
    query: {
      'target': 'fullPremium',
      'duration': duration,
      'quantity': '$quantity',
    },
  );

  /// Coin debit is confirmed only by an authenticated, atomic backend write.
  Future<Map<String, dynamic>> redeemFlexiblePremiumCoins({
    required String duration,
    required int quantity,
    required String requestId,
    required String priceVersion,
  }) => _client.postJson(
    '/me/rewards/redeem',
    authenticated: true,
    body: {
      'target': 'fullPremium',
      'duration': duration,
      'quantity': quantity,
      'requestId': requestId,
      'priceVersion': priceVersion,
      'utcOffsetMinutes': redemptionUtcOffsetMinutes(),
    },
  );

  /// Server-signed catalog quote for an individual or grouped selection.
  /// Enabled is false until entitlement consumers and operators are reviewed.
  Future<Map<String, dynamic>> selectedBenefitCoinQuote({
    required List<String> targets,
    required String duration,
    required int quantity,
  }) => _client.getJson(
    '/me/rewards/quote',
    authenticated: true,
    query: {
      'targets': targets.join(','),
      'duration': duration,
      'quantity': '$quantity',
    },
  );

  /// Atomic debit + feature rights, only after independent server approval.
  /// No client-provided coin amount is ever accepted or sent.
  Future<Map<String, dynamic>> redeemSelectedBenefitCoins({
    required List<String> targets,
    required String duration,
    required int quantity,
    required String requestId,
    required String priceVersion,
  }) => _client.postJson(
    '/me/rewards/redeem',
    authenticated: true,
    body: {
      'targets': targets,
      'duration': duration,
      'quantity': quantity,
      'requestId': requestId,
      'priceVersion': priceVersion,
      'utcOffsetMinutes': redemptionUtcOffsetMinutes(),
    },
  );

  /// Account status by default; specify an owned YouTube video ID to
  /// inspect the once-per-work bookmark and rank claim history.
  /// Advances only a bounded server-owned candidate scan.
  /// This NEVER awards coins; callers may resume without storing any cursor.
  Future<Map<String, dynamic>> scanMyQualifiedWorks({bool restart = false}) =>
      _client.postJson(
        '/me/missions/qualified-works/scan',
        authenticated: true,
        body: {'restart': restart},
      );

  /// Read-only list of achieved milestones, 25 author-owned works per page.
  /// Read-only cross-product of 20 work-count goals and 24 bookmark levels.
  /// Candidate matches are not permission to mint coins.
  Future<Map<String, dynamic>> myWorkCountMissions() =>
      _client.getJson('/me/missions/grid', authenticated: true);

  /// On-demand Home drawer marker. The server owns the counts and claimed bits.
  /// A positive response is an achievement hint, not a coin deposit.
  Future<Map<String, dynamic>> myCreatorMissionAttention() =>
      _client.getJson('/me/missions/attention', authenticated: true);

  /// Newest-first durable milestone history. Never modifies coin balances.
  Future<Map<String, dynamic>> myMissionActivity({
    String? cursor,
    int limit = 30,
    bool includeCommunity = false,
  }) => _client.getJson(
    '/me/missions/activity',
    authenticated: true,
    query: {
      'cursor': ?cursor,
      'limit': '$limit',
      if (includeCommunity) 'includeCommunity': 'true',
    },
  );

  /// Owner-scoped, bounded discovery of historical achievements on bell open.
  Future<Map<String, dynamic>> syncMyMissionActivity({String? workCursor}) =>
      _client.postJson(
        '/me/missions/activity/sync',
        authenticated: true,
        body: {'cursor': ?workCursor},
      );

  Future<Map<String, dynamic>> myWorkMissionAchievements({String? cursor}) =>
      _client.getJson(
        '/me/missions/work-achievements',
        authenticated: true,
        query: {'cursor': ?cursor},
      );

  /// Presents the signed-in account can see now, and the account's age.
  Future<Map<String, dynamic>> myGifts() =>
      _client.getJson('/me/gifts', authenticated: true);

  /// Server-side, once-per-account credit; a repeat answers alreadyClaimed.
  Future<Map<String, dynamic>> claimPresent(String presentId) =>
      _client.postJson(
        '/me/gifts/presents/${Uri.encodeComponent(presentId)}/claim',
        authenticated: true,
        body: const {},
      );

  /// Reuse [requestId] when retrying the same attempt after a lost response:
  /// the server then answers with the first result instead of refusing.
  Future<Map<String, dynamic>> redeemCoupon({
    required String code,
    required String requestId,
  }) => _client.postJson(
    '/me/gifts/coupons/redeem',
    authenticated: true,
    body: {'code': code, 'requestId': requestId},
  );

  /// Record an actual authenticated calendar-day visit. No coins granted.
  Future<Map<String, dynamic>> visitLoginBonus() => _client.postJson(
    '/me/login-bonus/visit',
    authenticated: true,
    body: const {},
  );

  Future<Map<String, dynamic>> myLoginBonus() =>
      _client.getJson('/me/login-bonus', authenticated: true);

  /// Explicit, server-validated claim; duplicate claims cannot mint coins.
  Future<Map<String, dynamic>> claimLoginBonus({
    required String kind,
    int? days,
  }) => _client.postJson(
    '/me/login-bonus/claim',
    authenticated: true,
    body: {'kind': kind, 'days': ?days},
  );

  /// Server-clock time spent on the Works Plaza, including idle viewing.
  /// The client never reports a duration or any coin amount.
  Future<Map<String, dynamic>> myPlazaMissions() =>
      _client.getJson('/me/missions/plaza', authenticated: true);

  Future<Map<String, dynamic>> pulsePlazaMissions(String sessionId) =>
      _client.postJson(
        '/me/missions/plaza/pulse',
        authenticated: true,
        body: {'sessionId': sessionId},
      );

  Future<Map<String, dynamic>> claimPlazaMission(String missionId) =>
      _client.postJson(
        '/me/missions/plaza/claim',
        authenticated: true,
        body: {'missionId': missionId},
      );

  /// Server-counted JST weekly/monthly login milestones; GET never credits.
  Future<Map<String, dynamic>> myRecurringMissions() =>
      _client.getJson('/me/missions/recurring', authenticated: true);

  /// Claim a server-verified period once, with an atomic wallet transaction.
  Future<Map<String, dynamic>> claimRecurringMission({
    required String missionId,
  }) => _client.postJson(
    '/me/missions/recurring/claim',
    authenticated: true,
    body: {'missionId': missionId},
  );

  /// One-time スマホ版×Windows版 linkage mission; the server derives
  /// each visit's platform from the credential, never from the client.
  Future<Map<String, dynamic>> myCrossPlatformMission() =>
      _client.getJson('/me/missions/cross-platform', authenticated: true);

  Future<Map<String, dynamic>> claimCrossPlatformMission() => _client.postJson(
    '/me/missions/cross-platform/claim',
    authenticated: true,
    body: const {},
  );

  Future<Map<String, dynamic>> myCreatorMissions({String? workId}) => _client
      .getJson('/me/missions', authenticated: true, query: {'workId': ?workId});

  /// The server verifies eligibility and credits a qualifying reward atomically.
  Future<Map<String, dynamic>> claimCreatorMission({
    required String missionId,
    String? workId,
  }) => _client.postJson(
    '/me/missions/claim',
    authenticated: true,
    body: {'missionId': missionId, 'workId': ?workId},
  );

  /// Measurement-only pilot: DOES NOT issue coins or verify creative time.
  /// startNonce must be a securely generated UUID. The backend is disabled
  /// unless CREATOR_EDIT_SESSION_PILOT_ENABLED is explicitly enabled.
  Future<Map<String, dynamic>> beginCreatorEditSession(String startNonce) =>
      _client.postJson(
        '/me/missions/edit-session',
        body: {'action': 'start', 'startNonce': startNonce},
        authenticated: true,
      );

  /// Client reports only summarized real-content edits, never strokes/images.
  /// The server clamps to its clock and stores UNVERIFIED candidate seconds.
  Future<Map<String, dynamic>> checkpointCreatorEditSession({
    required String sessionId,
    required int sequence,
    required int activeSeconds,
    required int meaningfulMutations,
    bool stop = false,
  }) => _client.postJson(
    '/me/missions/edit-session',
    body: {
      'action': 'checkpoint',
      'sessionId': sessionId,
      'sequence': sequence,
      'activeSeconds': activeSeconds,
      'meaningfulMutations': meaningfulMutations,
      'stop': stop,
    },
    authenticated: true,
  );

  /// The signed-in account's works, including NIARIM-hidden works.
  /// The backend resolves the generated NIARIM user id from the Google ID token,
  /// so changing Google accounts immediately changes the owner list without a local
  /// author-id cache.
  Future<ApiMyWorks> myWorks({String? cursor}) async {
    final json = await _client.getJson(
      '/me/works',
      authenticated: true,
      query: {'cursor': ?cursor},
    );
    return ApiMyWorks.fromJson(json);
  }

  Future<List<ApiWork>> worksByAuthor(
    String authorId, {
    bool asOwner = false,
  }) async => (await worksByAuthorPage(authorId, asOwner: asOwner)).works;

  Future<ApiWorkPage> worksByAuthorPage(
    String authorId, {
    bool asOwner = false,
    String? cursor,
  }) async {
    final json = await _client.getJson(
      '/users/${Uri.encodeComponent(authorId)}/works',
      authenticated: true,
      query: {'limit': '25', 'cursor': ?cursor, if (!asOwner) 'public': 'true'},
    );
    return ApiWorkPage.fromJson(json);
  }

  /// One page of the signed-in account's private bookmark list.
  /// The server selects the user from the authenticated ID token.
  Future<ApiWorkPage> myBookmarksPage({String? cursor}) async {
    final json = await _client.getJson(
      '/me/bookmarks',
      authenticated: true,
      query: {'limit': '25', 'cursor': ?cursor},
    );
    if (json['works'] is! List ||
        (json['nextCursor'] != null && json['nextCursor'] is! String)) {
      throw const FormatException('Invalid bookmarks response');
    }
    return ApiWorkPage.fromJson(json);
  }

  /// The IDs of everything the signed-in account bookmarked, reposted and
  /// follows (`GET /me/social`), read strongly by the server so it is never
  /// older than the last toggle. Cards are marked from this; the lists with
  /// names and works are read page by page.
  Future<ApiSocialState> socialState() async => ApiSocialState.fromJson(
    await _client.getJson('/me/social', authenticated: true),
  );

  /// One page (25) of a user's reposts, newest first. The signed-in
  /// account's own reposts come from [socialState].
  Future<ApiRepostPage> repostsOfPage(String userId, {String? cursor}) async {
    final json = await _client.getJson(
      '/users/${Uri.encodeComponent(userId)}/reposts',
      authenticated: true,
      query: {'limit': '25', 'cursor': ?cursor},
    );
    return ApiRepostPage.fromJson(json);
  }

  /// What changed for the following feed since [since] (the `asOf` of the
  /// last reply), or only the time and the blocks digest without it
  /// (`GET /me/feed-changes`).
  Future<ApiFeedChanges> feedChanges({String? since}) async =>
      ApiFeedChanges.fromJson(
        await _client.getJson(
          '/me/feed-changes',
          authenticated: true,
          query: {'since': ?since},
        ),
      );

  /// Public totals only. This API does not return any follower identities.
  Future<({int followers, int following})> socialCounts(String userId) async {
    final json = await _client.getJson(
      '/users/${Uri.encodeComponent(userId)}/social-counts',
    );
    final followers = json['followerCount'];
    final following = json['followingCount'];
    return (
      followers: followers is int ? followers : 0,
      following: following is int ? following : 0,
    );
  }

  /// One page (25) of the accounts [userId] follows, in account ID order.
  Future<({List<ApiUserRef> users, String? nextCursor})> followingPage(
    String userId, {
    String? cursor,
  }) async {
    final json = await _client.getJson(
      '/users/${Uri.encodeComponent(userId)}/following',
      authenticated: true,
      query: {'limit': '25', 'cursor': ?cursor},
    );
    final following = json['following'];
    final nextCursor = json['nextCursor'];
    if (following is! List || (nextCursor != null && nextCursor is! String)) {
      throw const FormatException('Invalid following response');
    }
    return (
      users: following
          .whereType<Map<String, dynamic>>()
          .map(ApiUserRef.fromJson)
          .toList(),
      nextCursor: nextCursor as String?,
    );
  }

  Future<({List<ApiUserRef> users, String? nextCursor})> followersOfPage(
    String userId, {
    String? cursor,
  }) async {
    final json = await _client.getJson(
      '/users/${Uri.encodeComponent(userId)}/followers',
      authenticated: true,
      query: {'cursor': ?cursor},
    );
    final followers = json['followers'];
    final nextCursor = json['nextCursor'];
    if (followers is! List || (nextCursor != null && nextCursor is! String)) {
      throw const FormatException('Invalid followers response');
    }
    return (
      users: followers
          .whereType<Map<String, dynamic>>()
          .map(ApiUserRef.fromJson)
          .toList(),
      nextCursor: nextCursor as String?,
    );
  }

  /// Exact owner-only detail read for a cold-start posting notification.
  Future<ApiWork> myWork(String workId) async {
    final response = await _client.getJson(
      '/me/works/${Uri.encodeComponent(workId)}',
      authenticated: true,
    );
    return ApiWork.fromJson(_work(response));
  }

  /// How many more works the signed-in account may post today, and when the
  /// day's posts come back (`GET /me/post-quota`). The app looks before
  /// uploading to YouTube, so an upload never starts when no post is left;
  /// `POST /works` still decides. A suspended account is refused with
  /// `POSTING_SUSPENDED`.
  Future<ApiPostQuota> postQuotaToday() async {
    final json = await _client.getJson('/me/post-quota', authenticated: true);
    final remaining = json['remaining'];
    if (remaining is! int) {
      throw const FormatException('Invalid post quota response');
    }
    return ApiPostQuota(
      remaining: remaining,
      resetsAt: ApiPostQuota.resetsAtIn(json),
    );
  }

  /// Reserves one of today's posts before the video goes to YouTube
  /// (`POST /me/post-reservations`), so the day's limit is decided before
  /// uploading and the video uploaded afterwards is accepted however long
  /// the upload takes. Sending the same [requestId] again returns the same
  /// reservation without taking another post (a reply lost on the way, or
  /// the app closed during the upload). A full day is refused with
  /// `POST_QUOTA_EXCEEDED` (and `resetsAt`); a server without reservations
  /// answers 404.
  ///
  /// [customThumbnail] says whether the app will set the video's thumbnail
  /// itself (`thumbnails.set` and the processing checks), which the server
  /// counts in the day's shared YouTube quota.
  Future<ApiPostReservation> reservePost(
    String requestId, {
    required bool customThumbnail,
  }) async {
    final json = await _client.postJson(
      '/me/post-reservations',
      retries: 1,
      body: {'requestId': requestId, 'customThumbnail': customThumbnail},
    );
    final id = json['reservationId'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Invalid post reservation response');
    }
    final expiresAt = json['expiresAt'];
    return ApiPostReservation(
      reservationId: id,
      expiresAt: expiresAt is String ? DateTime.tryParse(expiresAt) : null,
    );
  }

  /// Gives back the post reserved by [reservationId] when no video was
  /// registered with it (the upload failed or was cancelled). A reservation
  /// already used or given back is left as it is.
  Future<void> cancelPostReservation(String reservationId) =>
      _client.deleteJson(
        '/me/post-reservations/${Uri.encodeComponent(reservationId)}',
      );

  Future<ApiWork> createWork({
    required String youtubeVideoId,
    required String youtubeAccessToken,
    String? reservationId,
    String? title,
    String description = '',
    bool isShort = false,
    DateTime? scheduledPublishAt,
    bool isNiarimPublished = true,
    bool containsGenerativeAiImageOrVideo = false,
    int? projectFps,
    int? projectFrameCount,
    int? projectWorkSeconds,
    DateTime? projectCreatedAt,
    int? projectCanvasWidth,
    int? projectCanvasHeight,
  }) async {
    // POST /works is intentionally special: youtubeVideoId is the backend workId and
    // idempotency key. Retrying once on a timeout/5xx cannot create a second NIARIM
    // work, and lets the client recover when the server committed the first request but
    // its response was lost. Other mutating API calls keep the client's retries=0.
    final json = await _client.postJson(
      '/works',
      retries: 1,
      body: {
        'youtubeVideoId': youtubeVideoId,
        'youtubeAccessToken': youtubeAccessToken,
        'reservationId': ?reservationId,
        'title': ?title,
        'description': description,
        'isShort': isShort,
        if (scheduledPublishAt != null)
          'scheduledPublishAt': scheduledPublishAt.toUtc().toIso8601String(),
        'isNiarimPublished': isNiarimPublished,
        'containsGenerativeAiImageOrVideo': containsGenerativeAiImageOrVideo,
        'projectFps': ?projectFps,
        'projectFrameCount': ?projectFrameCount,
        'projectWorkSeconds': ?projectWorkSeconds,
        if (projectCreatedAt != null)
          'projectCreatedAt': projectCreatedAt.toUtc().toIso8601String(),
        'projectCanvasWidth': ?projectCanvasWidth,
        'projectCanvasHeight': ?projectCanvasHeight,
      },
    );
    return ApiWork.fromJson(_work(json));
  }

  Future<ApiWork> updateWorkVisibility(
    String workId, {
    required bool isNiarimPublished,
  }) async {
    // Setting visibility to an explicit boolean is idempotent. If the backend applies
    // the PATCH but the response is lost, resend the exact same desired state once.
    final json = await _client.patchJson(
      '/works/${Uri.encodeComponent(workId)}',
      retries: 1,
      body: {'isNiarimPublished': isNiarimPublished},
    );
    return ApiWork.fromJson(_work(json));
  }

  Future<ApiWork> updateWorkAiImageVideoDisclosure(
    String workId, {
    required bool containsGenerativeAiImageOrVideo,
  }) async {
    final json = await _client.patchJson(
      '/works/${Uri.encodeComponent(workId)}',
      retries: 1,
      body: {
        'containsGenerativeAiImageOrVideo': containsGenerativeAiImageOrVideo,
      },
    );
    return ApiWork.fromJson(_work(json));
  }

  /// Reserves the YouTube quota the app is about to spend changing the
  /// settings of the owner's posted video (`videos.update`, and
  /// `thumbnails.set` when [thumbnail]). The app calls YouTube only after
  /// this succeeds; a 429 `YOUTUBE_CHECK_PAUSED` means to try later.
  Future<void> reserveYoutubeEdit(String workId, {required bool thumbnail}) =>
      _client.postJson(
        '/me/works/${Uri.encodeComponent(workId)}/youtube-edit',
        body: {'thumbnail': thumbnail},
        authenticated: true,
      );

  /// Reads the owner's video back from YouTube with [youtubeAccessToken] and
  /// files the work the way YouTube now shows it (on or off the Work Plaza,
  /// waiting for a scheduled release). The token is used for this request
  /// only and is not saved.
  Future<ApiWork> syncWorkFromYoutube(
    String workId,
    String youtubeAccessToken,
  ) async {
    final json = await _client.postJson(
      '/me/works/${Uri.encodeComponent(workId)}/youtube-sync',
      body: {'youtubeAccessToken': youtubeAccessToken},
      authenticated: true,
    );
    return ApiWork.fromJson(_work(json));
  }

  /// Moves [workId] to the landscape or the portrait side of the Work Plaza.
  Future<ApiWork> updateWorkOrientation(
    String workId, {
    required bool isShort,
  }) async {
    // An explicit side is idempotent, so one resend is safe.
    final json = await _client.patchJson(
      '/works/${Uri.encodeComponent(workId)}',
      retries: 1,
      body: {'isShort': isShort},
    );
    return ApiWork.fromJson(_work(json));
  }

  Future<ApiWork> updateTag(
    String workId, {
    required CommunityTagAction action,
    required String tag,
    String? newTag,
  }) async {
    final json = await _client.patchJson(
      '/works/${Uri.encodeComponent(workId)}/tags',
      body: {'action': action.name, 'tag': tag, 'newTag': ?newTag},
    );
    return ApiWork.fromJson(_work(json));
  }

  /// Registers or removes one of the poster's tag NG words on their own
  /// work. The reply is the work as the poster sees it, NG list included;
  /// registering also removes any matching tags already on the work.
  Future<ApiWork> updateTagNgWord(
    String workId, {
    required String word,
    required bool remove,
  }) async {
    final json = await _client.patchJson(
      '/works/${Uri.encodeComponent(workId)}/tags',
      body: {'action': remove ? 'removeNgWord' : 'addNgWord', 'word': word},
    );
    return ApiWork.fromJson(_work(json));
  }

  Future<bool> toggleBookmark(String workId) async {
    final json = await _client.postJson(
      '/works/${Uri.encodeComponent(workId)}/bookmark',
    );
    return json['bookmarked'] == true;
  }

  Future<bool> toggleRepost(String workId) async {
    final json = await _client.postJson(
      '/works/${Uri.encodeComponent(workId)}/repost',
    );
    return json['reposted'] == true;
  }

  Future<bool> toggleFollow(String targetUserId) async {
    final json = await _client.postJson(
      '/users/${Uri.encodeComponent(targetUserId)}/follow',
    );
    return json['following'] == true;
  }

  Future<void> reportWork({required String workId, required String reason}) =>
      _client.postJson('/reports', body: {'workId': workId, 'reason': reason});

  Future<void> blockUser(String targetUserId) =>
      _client.postJson('/blocks', body: {'blockedUserId': targetUserId});

  Future<bool> putPushToken(
    String userId, {
    required String token,
    required String platform,
    bool enabled = true,
    bool deviceHandledNotices = false,
  }) async {
    final json = await _client.putJson(
      '/users/${Uri.encodeComponent(userId)}/push-token',
      body: {
        'token': token,
        'platform': platform,
        'enabled': enabled,
        'localizedNotifications': true,
        if (deviceHandledNotices) 'deviceHandledNotices': true,
      },
    );
    return json['registered'] == true;
  }

  Map<String, dynamic> _work(Map<String, dynamic> json) {
    final nested = json['work'];
    return nested is Map<String, dynamic> ? nested : json;
  }
}

/// The buyer's UTC offset in minutes: the server counts calendar months of
/// an exchange on this clock (one month bought on the 1st at 05:00 in Japan
/// ends on the 1st of the next month at 05:00).
int redemptionUtcOffsetMinutes([DateTime? at]) =>
    (at ?? DateTime.now()).timeZoneOffset.inMinutes.clamp(-720, 840);

/// The reply of `GET /ranking/visibility`: [hidden] are the works that may
/// not be opened (missing, private, or by an author who blocked the viewer);
/// [authorBlockedByViewer] are visible works whose author the viewer blocked.
class RankingVisibility {
  const RankingVisibility({
    required this.hidden,
    this.authorBlockedByViewer = const {},
  });

  final Set<String> hidden;
  final Set<String> authorBlockedByViewer;
}
