import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/community_notice.dart';
import 'package:niarim/services/push_notification_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('device push opt-out survives reopening the app', () async {
    SharedPreferences.setMockInitialValues({});
    final initial = SettingsService();
    await initial.init();
    expect(initial.pushNotificationsEnabled, isTrue);
    await initial.setPushNotificationsEnabled(false);
    initial.dispose();
    final reopened = SettingsService();
    await reopened.init();
    expect(reopened.pushNotificationsEnabled, isFalse);
    await reopened.setPushNotificationsEnabled(true);
    reopened.dispose();
    final restored = SettingsService();
    await restored.init();
    expect(restored.pushNotificationsEnabled, isTrue);
    restored.dispose();
  });

  test('simulated FCM delivery accepts only NIARIM-owned deep links', () {
    // Data and notification fields are constructed with the real Firebase
    // Messaging model, but never deliver a production push or register a token.
    final mission = RemoteMessage(
      messageId: 'simulated-mission',
      data: const {'targetRoute': '/creator-missions'},
      notification: RemoteNotification(title: 'ミッション達成', body: 'アプリ内の内容を確認'),
    );
    expect(
      PushNotificationService.routeForData({
        'targetRoute': '/community/my-works',
      }),
      '/community/my-works',
    );
    final work = RemoteMessage(
      messageId: 'simulated-work',
      data: const {'targetRoute': '/community/work/Ab_12345678'},
    );
    final hostile = RemoteMessage(
      messageId: 'simulated-invalid-link',
      data: const {'targetRoute': '/community/work/Ab_12345678?admin=true'},
    );
    expect(
      PushNotificationService.routeForData(mission.data),
      '/creator-missions',
    );
    expect(
      PushNotificationService.routeForData(work.data),
      '/community/work/Ab_12345678',
    );
    expect(PushNotificationService.routeForData(hostile.data), isNull);
    expect(
      PushNotificationService.routeForData({
        'targetRoute': '/community/notifications',
      }),
      '/community/notifications',
    );
    for (final disallowed in [
      '/community/notifications?account=other',
      '/community/notifications/extra',
      'https://example.invalid/creator-missions',
      '//example.invalid',
      '/community/work/../admin',
      '/community/work/Ab_12345678/extra',
      '/settings',
      '',
    ]) {
      final message = RemoteMessage(data: {'targetRoute': disallowed});
      expect(
        PushNotificationService.routeForData(message.data),
        isNull,
        reason: 'Rejected unsafe or unknown FCM route: $disallowed',
      );
    }
  });

  test('unsupported notification types do not open any screen', () {
    for (final kind in ['unknown', 'newFollower', 'newBookmark', 'newRepost']) {
      expect(
        PushNotificationService.routeForData({
          'type': kind,
          'targetRoute': '/community/work/Ab_12345678',
        }),
        isNull,
      );
    }
  });

  test('only expected NIARIM push routes are navigable', () {
    expect(
      PushNotificationService.routeForData({
        'targetRoute': '/creator-missions',
      }),
      '/creator-missions',
    );
    expect(
      PushNotificationService.routeForData({
        'targetRoute': '/community/work/Ab_12345678',
      }),
      '/community/work/Ab_12345678',
    );
    expect(
      PushNotificationService.routeForData({'targetRoute': '/settings'}),
      isNull,
    );
    expect(
      PushNotificationService.routeForData({
        'targetRoute': 'https://evil.example/',
      }),
      isNull,
    );
    expect(
      PushNotificationService.routeForData({
        'targetRoute': '/community/work/../admin',
      }),
      isNull,
    );
  });

  test('notice kinds map to the category switches the settings offer', () {
    // The foreground snackbar honors the same per-category switches as
    // the OS notification (CommunityNotices.kt): turning publication or
    // ranking off must not still pop those notices up in-app, while
    // mission and moderation notices always show.
    for (final kind in [
      'workPosted',
      'workPublicationConfirmed',
      'scheduledRelease',
    ]) {
      expect(pushCategoryForType(kind), CommunityPushCategory.publication);
    }
    expect(pushCategoryForType('rankingPlaced'), CommunityPushCategory.ranking);
    for (final kind in [
      'mission_achievement',
      'workAutoHidden',
      'workAutoHiddenAi',
      'postingSuspended',
      'moderationFollowUp',
      null,
    ]) {
      expect(pushCategoryForType(kind), isNull, reason: '$kind');
    }
  });

  test('a switched-off category stays off across reopening', () async {
    SharedPreferences.setMockInitialValues({});
    final initial = SettingsService();
    await initial.init();
    await initial.setPushCategory(CommunityPushCategory.ranking, false);
    expect(initial.pushEnabledFor(CommunityPushCategory.ranking), isFalse);
    expect(initial.pushEnabledFor(CommunityPushCategory.publication), isTrue);
    initial.dispose();

    final reopened = SettingsService();
    await reopened.init();
    expect(reopened.pushEnabledFor(CommunityPushCategory.ranking), isFalse);
    reopened.dispose();
  });
}
