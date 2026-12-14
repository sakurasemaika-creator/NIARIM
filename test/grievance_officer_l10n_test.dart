// インドIT Rules 2021の苦情担当者（氏名・連絡先・手順）が
// 7言語のヘルプに公表されていることを守る。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('苦情担当者の氏名・email・手順が7言語にある', () {
    for (final locale in ['ja', 'en', 'es', 'fr', 'ko', 'zh', 'zh_Hant']) {
      final data =
          json.decode(File('lib/l10n/app_$locale.arb').readAsStringSync())
              as Map<String, dynamic>;
      final desc = data['helpGrievanceOfficerDesc'] as String;
      expect(data['helpGrievanceOfficerTitle'], isNotEmpty, reason: locale);
      expect(desc, contains('Mizuki Nakura'), reason: locale);
      expect(desc, contains('support@miranima-studio.com'), reason: locale);
      expect(desc, contains('24'), reason: locale);
      expect(desc, contains('7'), reason: locale);
    }
    final screen = File('lib/screens/help/help_screen.dart').readAsStringSync();
    expect(screen, contains('helpGrievanceOfficerTitle'));
  });
}
