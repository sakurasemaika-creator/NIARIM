import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/services/community_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('ダミー作品でもタグは1作品10件まで', () {
    final service = CommunityService();
    final work = service.works.first;

    expect(CommunityService.maxTagsPerWork, 10);

    for (var i = 0; i < 20; i++) {
      if (service.byId(work.id)!.tags.length >=
          CommunityService.maxTagsPerWork) {
        break;
      }
      service.addTag(work.id, 'limit_test_$i');
    }

    final atLimit = service.byId(work.id)!;
    expect(atLimit.tags.length, CommunityService.maxTagsPerWork);

    service.addTag(work.id, 'overflow_tag');

    final afterOverflow = service.byId(work.id)!;
    expect(afterOverflow.tags.length, CommunityService.maxTagsPerWork);
    expect(afterOverflow.tags, isNot(contains('overflow_tag')));
  });

  test('メールアドレス形式のタグは登録できない', () async {
    final service = CommunityService();
    final work = service.works.first;
    final before = service.byId(work.id)!.tags.length;

    expect(isEmailLikeTag('someone@example.com'), isTrue);
    expect(isEmailLikeTag('#someone@example.com'), isTrue);
    expect(isEmailLikeTag('作画'), isFalse);

    await service.addTag(work.id, 'someone@example.com');
    expect(service.byId(work.id)!.tags.length, before);
    expect(service.byId(work.id)!.tags, isNot(contains('someone@example.com')));
  });
}
