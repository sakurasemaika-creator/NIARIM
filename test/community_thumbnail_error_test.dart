import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/community_error_text.dart';
import 'package:niarim/services/youtube_thumbnail_service.dart';

/// A custom thumbnail YouTube refuses (a channel that cannot use custom
/// thumbnails, an image it rejects) used to fall through to the generic
/// message and block Work Plaza registration forever: every retry failed
/// at the thumbnail step before POST /works. The failure now has its own
/// message in every language, and registration proceeds with the automatic
/// thumbnail.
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
  const refused = YoutubeThumbnailException(
    'サムネイルを設定できませんでした（HTTP 403）',
    statusCode: 403,
  );

  for (final entry in locales.entries) {
    test('thumbnail refusal has its own message (${entry.key})', () {
      final l10n = lookupAppLocalizations(entry.value);
      expect(
        communityErrorText(l10n, refused),
        l10n.communityErrorYoutubeThumbnail,
      );
      expect(
        communityErrorText(l10n, refused),
        isNot(l10n.communityErrorGeneric),
      );
    });
  }

  test('a thumbnail failure does not block registration', () {
    final post = File(
      'lib/screens/community/community_post_screen.dart',
    ).readAsStringSync();
    final thumbnail = post.indexOf('await thumbnail.setThumbnail(');
    final register = post.indexOf('api.createWork(');
    expect(thumbnail, greaterThan(0));
    expect(register, greaterThan(thumbnail));
    // The thumbnail step catches its own failure, drops the chosen image
    // (including the pending note) and still registers, warning after.
    final step = post.substring(thumbnail, register);
    expect(step, contains('thumbnailFailed = true;'));
    expect(step, contains('await prefs.remove(_pendingThumbnailPathKey);'));
    expect(post, contains('thumbnailFailed: thumbnailFailed,'));
    expect(post, contains('if (thumbnailFailed)'));
  });
}
