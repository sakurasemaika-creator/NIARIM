import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/utils/progress_display.dart';

void main() {
  group('進捗表示は100%にならない', () {
    test('バーは最大0.99まで', () {
      expect(displayProgressValue(0), 0);
      expect(displayProgressValue(0.5), 0.5);
      expect(displayProgressValue(0.995), 0.99);
      expect(displayProgressValue(1), 0.99);
      expect(displayProgressValue(1.2), 0.99);
    });

    test('パーセントは最大99まで', () {
      expect(displayProgressPercent(0), 0);
      expect(displayProgressPercent(0.5), 50);
      expect(displayProgressPercent(0.995), 99);
      expect(displayProgressPercent(1), 99);
      expect(displayPercentValue(100), 99);
      expect(displayPercentValue(42), 42);
    });
  });
}
