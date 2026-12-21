// The double-reward ad chain's server and ad network, faked for widget tests
// with the backend's rules (see backend/src/api/routes/rewardedAd.ts).
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/api/community_api.dart';
import 'package:niarim/services/api/niarim_api_client.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';
import 'package:niarim/services/google_auth_service.dart';

class LoginAdDoubleTestAccount implements GoogleSignInAccount {
  @override
  String get id => 'login-ad-double-account';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class LoginAdDoubleSignedIn extends GoogleAuthService {
  @override
  final GoogleSignInAccount account = LoginAdDoubleTestAccount();
}

String loginAdDoubleTestUuid(int n) =>
    '00000000-0000-4000-8000-${n.toRadixString(16).padLeft(12, '0')}';

/// The server's side of the chain, with the backend's rules: a ticket per
/// step, bound to the latest session, spent only by a verified reward, at
/// most fifteen double rewards a day.
class LoginAdDoubleServer {
  static const limit = 15;
  int granted = 0;
  int _ids = 0;
  late String? ticket = loginAdDoubleTestUuid(++_ids);
  String? boundNonce;
  int rewardCoins = 20;
  String offerVersion = 'launch-v1-10-coins';
  int sessions = 0;
  int pendingChecks = 0;
  final List<Object> startErrors = [];
  final Map<String, Map<String, dynamic>> settled = {};
  bool dailyClaimed = false;

  Map<String, dynamic>? offerJson() => ticket == null || granted >= limit
      ? null
      : {
          'ticket': ticket,
          'rewardCoins': rewardCoins,
          'offerVersion': offerVersion,
          'remaining': limit - granted,
          'limit': limit,
          'expiresAtEpochMs': 0,
        };

  Map<String, dynamic> start(String t, int coins, String version) {
    if (startErrors.isNotEmpty) throw startErrors.removeAt(0);
    if (t != ticket || granted >= limit) {
      throw const NiarimApiException(
        409,
        'ended',
        code: 'LOGIN_AD_DOUBLE_ENDED',
      );
    }
    if (coins != rewardCoins || version != offerVersion) {
      throw NiarimApiException(
        409,
        'changed',
        code: 'REWARDED_AD_OFFER_CHANGED',
        body: {'rewardCoins': rewardCoins, 'offerVersion': offerVersion},
      );
    }
    final nonce = loginAdDoubleTestUuid(1000 + ++sessions);
    boundNonce = nonce;
    return {
      'adUnitId': 'ca-app-pub-1111111111111111/2222222222',
      'customData': 'v1.N${'a' * 32}.$nonce',
      'rewardCoins': rewardCoins,
      'offerVersion': offerVersion,
    };
  }

  /// Google's signed callback for a watched ad.
  void verified(String nonce) {
    if (nonce == boundNonce && ticket != null && granted < limit) {
      granted++;
      ticket = granted < limit ? loginAdDoubleTestUuid(++_ids) : null;
      boundNonce = null;
      settled[nonce] = {
        'credited': true,
        'status': 'credited',
        'creditedCoins': rewardCoins,
        'doubled': true,
        'adDouble': offerJson(),
      };
    } else {
      settled[nonce] = {
        'credited': true,
        'status': 'credited',
        'creditedCoins': 10,
        'doubled': false,
        'adDouble': null,
      };
    }
  }

  Map<String, dynamic> status(String nonce) {
    if (pendingChecks > 0) {
      pendingChecks--;
      return {'credited': false, 'status': 'pending'};
    }
    return settled[nonce] ?? {'credited': false, 'status': 'pending'};
  }
}

class LoginAdDoubleApi extends CommunityApi {
  LoginAdDoubleApi(this.server)
    : super(
        NiarimApiClient(
          baseUrl: 'https://example.invalid',
          tokenProvider: () async => 'login-ad-double-token',
          maxGetRetries: 0,
          httpClient: MockClient((_) async => http.Response('{}', 404)),
        ),
      );

  final LoginAdDoubleServer server;

  @override
  Future<Map<String, dynamic>> beginLoginAdDoubleSession({
    required String ticket,
    required int rewardCoins,
    required String offerVersion,
  }) async => server.start(ticket, rewardCoins, offerVersion);

  @override
  Future<Map<String, dynamic>> rewardedAdStatus(String nonce) async =>
      server.status(nonce);

  @override
  Future<Map<String, dynamic>> visitLoginBonus() async => {};

  @override
  Future<Map<String, dynamic>> myLoginBonus() async => {
    'totalDays': 3,
    'visitedToday': true,
    'dailyClaimed': server.dailyClaimed,
    'dailyCoins': 10,
    'rewardEnabled': true,
    'milestones': const [],
  };

  @override
  Future<Map<String, dynamic>> claimLoginBonus({
    required String kind,
    int? days,
  }) async {
    server.dailyClaimed = true;
    return {
      'claimed': true,
      'awardedCoins': 10,
      'kind': kind,
      'adDouble': server.offerJson(),
    };
  }
}

class LoginAdDoubleAds extends AdvertisingService {
  LoginAdDoubleAds({required super.premiumService, required this.server});

  final LoginAdDoubleServer server;
  bool canShow = true;
  final List<RewardedAdResult> results = [];
  int shown = 0;

  @override
  bool get canOfferRewardedAds => canShow;

  @override
  Future<RewardedAdResult> showRewardedCoinAd({
    required String adUnitId,
    required String customData,
    bool Function()? shouldShow,
    Future<void>? cancelSignal,
    void Function()? onAdShown,
  }) async {
    if (!(shouldShow?.call() ?? true)) return RewardedAdResult.notShown;
    shown++;
    final result = results.isEmpty
        ? RewardedAdResult.rewarded
        : results.removeAt(0);
    if (result == RewardedAdResult.rewarded) {
      server.verified(customData.split('.').last);
    }
    return result;
  }
}
