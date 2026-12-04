import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_error_text.dart';
import 'package:niarim/services/api/niarim_api_exception.dart';

/// The backend refuses an age-restricted video at posting time with 400 and
/// the code `VIDEO_AGE_RESTRICTED` (backend/src/api/routes/worksCreate.ts).
/// The embedded player refuses such videos, so they can never be shown in
/// the plaza. The app shows its own message in the viewer's language, never
/// the server's Japanese text.
void main() {
  const locales = {
    'ja': Locale('ja'),
    'en': Locale('en'),
    'es': Locale('es'),
    'fr': Locale('fr'),
    'ko': Locale('ko'),
    'zh': Locale('zh'),
    'zh_Hant': Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  };
  const expected = {
    'ja': 'この動画は YouTube で年齢制限がかかっているため、作品広場には投稿できません',
    'en':
        'This video is age-restricted on YouTube, so it can’t be posted to the Work Plaza.',
    'es':
        'Este video tiene restricción de edad en YouTube, por lo que no se puede publicar en la plaza de obras.',
    'fr':
        'Cette vidéo est soumise à une limite d’âge sur YouTube, elle ne peut donc pas être publiée sur la place des œuvres.',
    'ko': '이 동영상은 YouTube에서 연령 제한이 걸려 있어 작품 광장에 게시할 수 없습니다.',
    'zh': '此视频在 YouTube 上设有年龄限制，因此无法发布到作品广场。',
    'zh_Hant': '這部影片在 YouTube 上設有年齡限制，因此無法發佈到作品廣場。',
  };
  const refused = NiarimApiException(
    400,
    'この動画は YouTube で年齢制限がかかっているため、作品広場には投稿できません',
    code: 'VIDEO_AGE_RESTRICTED',
  );

  for (final entry in locales.entries) {
    test('VIDEO_AGE_RESTRICTED has its own message (${entry.key})', () {
      final l10n = lookupAppLocalizations(entry.value);
      expect(communityErrorText(l10n, refused), expected[entry.key]);
      expect(
        communityApiErrorCodeText(l10n, 'VIDEO_AGE_RESTRICTED'),
        expected[entry.key],
      );
      expect(l10n.communityErrorVideoAgeRestricted, expected[entry.key]);
      if (entry.key != 'ja') {
        expect(communityErrorText(l10n, refused), isNot(refused.message));
      }
    });
  }
}
