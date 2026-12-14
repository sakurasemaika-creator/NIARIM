// Run the complete primary-route screenshot/layout audit inside a real Linux
// desktop Flutter engine. The shared audit lives under test/ so the same
// route list and visual assertions stay in one place for widget and desktop
// runs.
import 'package:integration_test/integration_test.dart';

import '../test/all_routes_screenshot_audit_test.dart' as route_audit;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  route_audit.main();
}
