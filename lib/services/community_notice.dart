import '../l10n/app_localizations.dart';

const communityNotificationsRoute = '/community/notifications';
const communityNotificationSettingsRoute = '/settings/notifications';
const communityMyWorksRoute = '/community/my-works';

enum CommunityPushCategory {
  publication,

  /// A work of the account's placed in a closed bookmark ranking.
  ranking;

  String get preferenceKey => 'push_notice_$name';
}

// Feature-local labels follow the same locale selection as the in-app
// activity feed. Android's matching strings cover OS-level notifications.
const _labels = <String, List<String>>{
  'ja': [
    "この端末のプッシュ通知",
    "作品広場やミッションの更新を受け取ります。オフにしてもアプリ内の通知は確認できます。",
    "予約していた作品が公開されました",
    "新しいミッション達成通知があります",
    "作品が投稿されました",
    "作品が公開されました",
    "作品の投稿・公開通知",
    "不適切な内容の可能性がある投稿として、利用実績のあるアクティブユーザーからの通報が基準に達したため、確認まで一時的に非表示にしています。対応の目安は受付から10営業日です。土日祝を除いて日本時間で数えます。",
    "作品広場への投稿を一時的に停止しています。運営からのお知らせを確認してください",
    "運営からのお知らせがあります",
    "内容の確認のため、一時的に非表示にしています。運営が内容を確認し、問題がないか判断いたします。対応の目安は受付から10営業日です。土日祝を除いて日本時間で数えます。",
  ],
  'en': [
    "Push notifications on this device",
    "Get updates from the plaza and missions. Notifications still appear in the app when this is off.",
    "Your scheduled work was published",
    "You have a new mission achievement",
    "Your work was posted",
    "Your work was published",
    "Work posts and publications",
    "Because reports from established, active users reached the threshold for your work as a post that may contain inappropriate content, it has been temporarily hidden until review. Our aim is to respond within 10 business days (excluding weekends and Japanese public holidays).",
    "Posting to the Work Plaza is temporarily suspended. Please check the message from the NIARIM team",
    "You have a message from the NIARIM team",
    "Your work has been temporarily hidden while we review its content. We will check the content and decide whether there is a problem. Our aim is to respond within 10 business days, excluding weekends and Japanese public holidays.",
  ],
  'es': [
    "Notificaciones push en este dispositivo",
    "Recibe novedades de la plaza y las misiones. Las notificaciones siguen disponibles en la aplicación al desactivar esta opción.",
    "Se publicó tu obra programada",
    "Has alcanzado un nuevo objetivo de misión",
    "Se registró tu obra",
    "Se publicó tu obra",
    "Registro y publicación de obras",
    "Los reportes de usuarios activos con trayectoria alcanzaron el umbral sobre tu obra como publicación que podría contener contenido inapropiado, por lo que está oculta temporalmente hasta que termine la revisión. Nuestro objetivo es responder en un plazo de 10 días hábiles, sin contar fines de semana ni festivos japoneses.",
    "La publicación en la plaza está suspendida temporalmente. Revisa el mensaje del equipo",
    "Tienes un mensaje del equipo de NIARIM",
    "Tu obra está oculta temporalmente mientras revisamos su contenido. Revisaremos el contenido y decidiremos si hay algún problema. Nuestro objetivo es responder en un plazo de 10 días hábiles, sin contar fines de semana ni festivos japoneses.",
  ],
  'fr': [
    "Notifications push sur cet appareil",
    "Recevez les mises à jour de la place et des missions. Les notifications restent consultables dans l’application si cette option est désactivée.",
    "Votre œuvre programmée a été publiée",
    "Vous avez accompli un nouvel objectif de mission",
    "Votre œuvre a été enregistrée",
    "Votre œuvre a été publiée",
    "Enregistrement et publication des œuvres",
    "Les signalements d’utilisateurs actifs établis ont atteint le seuil pour votre œuvre comme publication pouvant contenir du contenu inapproprié. Elle est masquée temporairement pendant la vérification. Notre objectif est de répondre sous 10 jours ouvrés, hors week-ends et jours fériés japonais.",
    "La publication sur la place est temporairement suspendue. Veuillez consulter le message reçu.",
    "Vous avez un message de NIARIM.",
    "Votre œuvre est masquée temporairement pendant que nous examinons son contenu. Nous vérifierons le contenu et déciderons s'il pose un problème. Notre objectif est de répondre sous 10 jours ouvrés, hors week-ends et jours fériés japonais.",
  ],
  'ko': [
    "이 기기의 푸시 알림",
    "작품 광장과 미션 소식을 받습니다. 꺼도 앱에서 알림을 확인할 수 있습니다.",
    "예약한 작품이 공개되었습니다",
    "새 미션 달성 알림이 있습니다",
    "작품이 게시되었습니다",
    "작품이 공개되었습니다",
    "작품 게시 및 공개 알림",
    "부적절한 내용을 포함할 가능성이 있는 게시물로, 이용 실적이 있는 활성 사용자의 신고가 기준에 도달하여, 확인이 끝날 때까지 작품이 일시적으로 비공개 처리되었습니다. 주말과 일본 공휴일을 제외한 영업일 기준 10일 이내에 답변하는 것을 목표로 합니다.",
    "작품 광장 게시가 일시적으로 정지되었습니다. 운영팀의 메시지를 확인해 주세요",
    "NIARIM 운영팀의 메시지가 있습니다",
    "내용 확인을 위해 작품이 일시적으로 비공개 처리되었습니다. 운영팀이 내용을 확인하고 문제가 없는지 판단하겠습니다. 주말과 일본 공휴일을 제외한 영업일 기준 10일 이내에 답변하는 것을 목표로 합니다.",
  ],
  'zh': [
    "此设备的推送通知",
    "接收作品广场和任务的新消息。关闭后仍可在应用内查看通知。",
    "你预约的作品已公开",
    "你有新的任务达成通知",
    "你的作品已投稿",
    "你的作品已公开",
    "作品投稿与公开",
    "你的作品作为可能含有不当内容的帖子，收到了经常使用本服务的用户的举报并达到了标准，在确认结束前将暂时隐藏。我们的目标是在10个工作日内（不含周末和日本节假日）回复。",
    "作品广场的发布已暂时停止，请查看运营团队的消息",
    "你有一条来自 NIARIM 运营团队的消息",
    "你的作品因内容确认需要暂时隐藏。我们将确认内容并判断是否存在问题。我们的目标是在10个工作日内（不含周末和日本节假日）回复。",
  ],
  'zh_Hant': [
    "此裝置的推播通知",
    "接收作品廣場和任務的新消息。關閉後仍可在應用程式內查看通知。",
    "你預約的作品已公開",
    "你有新的任務達成通知",
    "你的作品已投稿",
    "你的作品已公開",
    "作品投稿與公開",
    "你的作品作為可能含有不當內容的貼文，收到了有使用紀錄的活躍用戶的檢舉並達到了標準，在確認結束前將暫時隱藏。我們的目標是在10個工作日內（不含週末和日本節假日）回覆。",
    "作品廣場的發佈已暫時停止，請查看營運團隊的訊息",
    "你有一則來自 NIARIM 營運團隊的訊息",
    "你的作品因內容確認需要暫時隱藏。我們將確認內容並判斷是否存在問題。我們的目標是在10個工作日內（不含週末和日本節假日）回覆。",
  ],
};

List<String> _for(AppLocalizations l10n) =>
    _labels[l10n.localeName] ??
    _labels[l10n.localeName.split('_').first] ??
    _labels['en']!;

String devicePushLabel(AppLocalizations l10n) => _for(l10n)[0];

String devicePushDescription(AppLocalizations l10n) => _for(l10n)[1];

const _noticeTextIndices = {
  'scheduledRelease': 2,
  'mission_achievement': 3,
  'workPosted': 4,
  'workPublicationConfirmed': 5,
  'workAutoHidden': 7,
  'workAutoHiddenAi': 10,
  'postingSuspended': 8,
  'moderationFollowUp': 9,
};

const rankingPlacedKind = 'rankingPlaced';

/// The settings category a notice kind belongs to, matching the native
/// side (CommunityNotices.kt): publication and ranking notices can be
/// switched off per category; mission and moderation notices always
/// show. The foreground snackbar must honor the same switches as the
/// OS notification, or turning a category off still pops it up in-app.
CommunityPushCategory? pushCategoryForType(Object? kind) => switch (kind) {
  'workPosted' ||
  'workPublicationConfirmed' ||
  'scheduledRelease' => CommunityPushCategory.publication,
  'rankingPlaced' => CommunityPushCategory.ranking,
  _ => null,
};

bool supportsNotificationType(Object? kind) =>
    kind == null ||
    kind == rankingPlacedKind ||
    _noticeTextIndices.containsKey(kind);

String? communityNoticeText(AppLocalizations l10n, Object? kind) {
  if (kind == rankingPlacedKind) {
    return l10n.communityNoticeRankingPlacedGeneric;
  }
  final index = _noticeTextIndices[kind];
  return index == null ? null : _for(l10n)[index];
}

const _rankingPeriods = {'daily', 'weekly', 'monthly', 'yearly'};
const _rankingSides = {'landscape', 'portrait'};

/// The text of a ranking notice: the work, the period, its place within its
/// side of the plaza and the side. A notice whose period, place or side is
/// missing or unknown gets the text without them.
String rankingNoticeText(AppLocalizations l10n, Map<String, dynamic> event) {
  final period = event['rankPeriod'];
  final side = event['rankSide'];
  final place = event['rankPlace'];
  if (!_rankingPeriods.contains(period) ||
      !_rankingSides.contains(side) ||
      place is! num ||
      place != place.roundToDouble() ||
      place < 1 ||
      place > 50) {
    return l10n.communityNoticeRankingPlacedGeneric;
  }
  final title = event['workTitle'];
  final rank = place.toInt();
  return title is String && title.trim().isNotEmpty
      ? l10n.communityNoticeRankingPlaced(
          title.trim(),
          period as String,
          side as String,
          rank,
        )
      : l10n.communityNoticeRankingPlacedNoTitle(
          period as String,
          side as String,
          rank,
        );
}

String publicationPushLabel(AppLocalizations l10n) => _for(l10n)[6];

String rankingPushLabel(AppLocalizations l10n) =>
    l10n.communityPushRankingLabel;

String? notificationRoute(Object? route) {
  if (route == communityNotificationsRoute ||
      route == communityMyWorksRoute ||
      route == '/creator-missions') {
    return route as String;
  }
  if (route is String &&
      RegExp(r'^/community/work/[A-Za-z0-9_-]{11}$').hasMatch(route)) {
    return route;
  }
  return null;
}
