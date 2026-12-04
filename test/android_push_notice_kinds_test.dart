// Every notice the server pushes to the app as a device-handled (data-only)
// message is shown by Android's CommunityNotices, which drops any `type` it
// does not know. These checks read the server's list of kinds and the Kotlin
// and string resources, so a kind added on one side cannot be dropped on the
// device without a failing test.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/services/community_notice.dart';

const _kotlin =
    'android/app/src/main/kotlin/com/niarim/niarim/CommunityNotices.kt';
const _server = 'backend/src/lib/communityNotifications.ts';
const _resourceDirs = [
  'values',
  'values-ja',
  'values-es',
  'values-fr',
  'values-ko',
  'values-zh-rCN',
  'values-zh-rTW',
];

List<String> _quoted(String text) =>
    RegExp(r'"([A-Za-z_]+)"').allMatches(text).map((m) => m.group(1)!).toList();

void main() {
  final kotlin = File(_kotlin).readAsStringSync();
  final server = File(_server).readAsStringSync();
  final serverKinds = _quoted(
    RegExp(
      r'export const communityKinds = \[([^\]]*)\]',
    ).firstMatch(server)!.group(1)!,
  );
  final moderationKinds = _quoted(
    RegExp(
      r'export const moderationNoticeKinds = \[([^\]]*)\]',
    ).firstMatch(server)!.group(1)!,
  );
  final notices = {
    for (final m in RegExp(
      r'"([A-Za-z_]+)" to Notice\(([^,]+), R\.string\.([a-z_]+)\)',
    ).allMatches(kotlin))
      m.group(1)!: (category: m.group(2)!.trim(), string: m.group(3)!),
  };

  test('Android shows every kind the server pushes', () {
    expect(serverKinds, isNotEmpty);
    expect(moderationKinds, isNotEmpty);
    for (final kind in [...serverKinds, 'mission_achievement']) {
      expect(notices.keys, contains(kind), reason: kind);
    }
  });

  test(
    'moderation notices are not tied to the publication setting and open the own works list',
    () {
      for (final kind in moderationKinds) {
        expect(notices[kind]?.category, 'null', reason: kind);
      }
      final route = RegExp(
        r'private fun routeValid\(kind: String, route: String\) = when \(kind\) \{([^}]*)\}',
      ).firstMatch(kotlin)!.group(1)!;
      expect(route, contains('in moderationKinds -> route == MY_WORKS'));
      final declared = RegExp(
        r'private val moderationKinds = setOf\(([^)]*)\)',
      ).firstMatch(kotlin)!.group(1)!;
      expect(_quoted(declared).toSet(), moderationKinds.toSet());
    },
  );

  test('every notice text exists in all seven languages', () {
    for (final dir in _resourceDirs) {
      final xml = File(
        'android/app/src/main/res/$dir/push_notifications.xml',
      ).readAsStringSync();
      for (final notice in notices.values) {
        expect(
          xml,
          contains('name="${notice.string}"'),
          reason: '$dir ${notice.string}',
        );
      }
    }
  });

  test('each notice setting Android reads is a switch in the app', () {
    // Android reads `push_notice_<category>`, the key the app's switch
    // writes; a category without a switch could never be turned off.
    final appKeys = {
      for (final category in CommunityPushCategory.values)
        category.preferenceKey,
    };
    for (final notice in notices.values) {
      if (notice.category == 'null') continue;
      final name = notice.category.replaceAll('"', '');
      expect(appKeys, contains('push_notice_$name'), reason: name);
    }
    expect(notices['rankingPlaced']?.category, '"ranking"');
  });

  test(
    'the ranking notice names its period, place and side in all seven languages',
    () {
      // The fields the server's push carries, read by Android.
      for (final field in ['rankPeriod', 'rankPlace', 'rankSide']) {
        expect(server, contains('$field: '), reason: field);
        expect(kotlin, contains('data["$field"]'), reason: field);
      }
      for (final dir in _resourceDirs) {
        final xml = File(
          'android/app/src/main/res/$dir/push_notifications.xml',
        ).readAsStringSync();
        for (final period in ['daily', 'weekly', 'monthly', 'yearly']) {
          expect(kotlin, contains('R.plurals.push_ranking_placed_$period'));
          final plural = RegExp(
            '<plurals name="push_ranking_placed_$period">(.*?)</plurals>',
            dotAll: true,
          ).firstMatch(xml);
          expect(plural, isNotNull, reason: '$dir $period');
          final items = RegExp(
            r'<item quantity="([a-z]+)">([^<]*)</item>',
          ).allMatches(plural!.group(1)!).toList();
          expect(
            items.map((item) => item.group(1)),
            contains('other'),
            reason: '$dir $period',
          );
          for (final item in items) {
            expect(item.group(2), contains(r'%1$d'), reason: '$dir $period');
            expect(item.group(2), contains(r'%2$s'), reason: '$dir $period');
          }
        }
        for (final side in ['landscape', 'portrait']) {
          expect(xml, contains('name="push_ranking_side_$side"'));
        }
      }
    },
  );
}
