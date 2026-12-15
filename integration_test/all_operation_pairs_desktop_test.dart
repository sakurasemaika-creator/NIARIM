// Run every production-screen operation suite's focused regression pairs
// on the real Linux desktop Flutter engine. The complete 8,778-pair matrix
// remains in the isolated widget-test runner; this file repeats its
// historically failing and representative operations against the desktop
// engine so hit-testing, route transitions and platform rendering are covered.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/canvas_operation_pairs_test.dart' as canvas;
import '../test/community_operation_pairs_test.dart' as community;
import '../test/export_save_operation_pairs_test.dart' as export_save;
import '../test/home_operation_pairs_test.dart' as home;
import '../test/home_tabs_operation_pairs_test.dart' as home_tabs;
import '../test/project_detail_operation_pairs_test.dart' as project_detail;
import '../test/rewards_operation_pairs_test.dart' as rewards;
import '../test/settings_operation_pairs_test.dart' as settings;
import '../test/timeline_operation_pairs_test.dart' as timeline;
import '../test/timeline_paste_clip_length_test.dart'
    as timeline_paste_clip_length;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // A group per source suite keeps each suite's setup/teardown hooks isolated.
  group('Canvas operations', canvas.main);
  group('Timeline operations', timeline.main);
  group('Timeline clip paste boundaries', timeline_paste_clip_length.main);
  group('Home operations', home.main);
  group('Community operations', community.main);
  group('Home collection, sharing and trash operations', home_tabs.main);
  group('Project detail operations', project_detail.main);
  group('Rewards and membership operations', rewards.main);
  group('Settings operations', settings.main);
  group('Export and save operations', export_save.main);
}
