import 'package:flutter/widgets.dart';

/// Tracks modal dialogs/bottom sheets opened through the root navigator, and
/// the long tasks (export, filters on many frames, ...) under way.
///
/// On release builds banners are suppressed while a modal obscures the
/// publisher content. This avoids serving ads on alert/confirmation-only
/// screens or leaving clickable banners behind dialogs. A processing popup
/// (an export's progress, see `AdProcessingScope`) is the exception: free
/// users keep the screen's banner while they wait, and the popup carries its
/// own ad.
/// Debug builds can still exercise both placements as Google TEST ads.
class AdModalVisibilityObserver extends NavigatorObserver {
  /// Any popup is showing (the floating preview hides under it).
  final ValueNotifier<bool> isModalVisible = ValueNotifier<bool>(false);

  /// A popup other than a processing popup is showing: release builds hide
  /// the top banner.
  final ValueNotifier<bool> hidesBanner = ValueNotifier<bool>(false);

  /// A long task runs on the current page itself, without a popup (the
  /// making video's export): the page shows the top banner meanwhile, even
  /// where it normally has none.
  final ValueNotifier<bool> pageTaskRunning = ValueNotifier<bool>(false);

  final Set<Route<dynamic>> _modals = <Route<dynamic>>{};

  /// The route each running task is shown in (null: not in a route).
  final Map<Object, Route<dynamic>?> _tasks = <Object, Route<dynamic>?>{};
  bool _updateScheduled = false;

  void _scheduleUpdate() {
    if (_updateScheduled) return;
    _updateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateScheduled = false;
      _update();
    });
  }

  void _update() {
    // A modal whose Navigator is gone (the app tree was rebuilt or torn
    // down with a dialog open) never gets its didPop/didRemove. Keeping it
    // would hide the floating preview and the banner for good, so drop
    // routes that are no longer attached to a Navigator.
    _modals.removeWhere((route) => route.navigator == null);
    final processing = _tasks.values.whereType<PopupRoute<dynamic>>().toSet();
    isModalVisible.value = _modals.isNotEmpty;
    hidesBanner.value = _modals.any((route) => !processing.contains(route));
    pageTaskRunning.value = _tasks.values.any(
      (route) => route is! PopupRoute<dynamic> && (route?.isCurrent ?? true),
    );
  }

  /// [owner]'s task runs in [route]. In a popup, the popup is a processing
  /// popup; in a page, the page shows the banner while it is the current one.
  void beginTask(Object owner, Route<dynamic>? route) {
    if (_tasks.containsKey(owner) && identical(_tasks[owner], route)) return;
    _tasks[owner] = route;
    _scheduleUpdate();
  }

  void endTask(Object owner) {
    if (!_tasks.containsKey(owner)) return;
    _tasks.remove(owner);
    _scheduleUpdate();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute<dynamic>) _modals.add(route);
    // A page pushed over a page with a task hides the task's page.
    _scheduleUpdate();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _modals.remove(route);
    _scheduleUpdate();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _modals.remove(route);
    _scheduleUpdate();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _modals.remove(oldRoute);
    if (newRoute is PopupRoute<dynamic>) _modals.add(newRoute);
    _scheduleUpdate();
  }
}

/// Shared with GoRouter's root Navigator and the app-wide ad placement.
final adModalVisibilityObserver = AdModalVisibilityObserver();
