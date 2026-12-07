import 'package:flutter/widgets.dart';

import '../services/ad_modal_visibility_observer.dart';

/// Marks a long task in progress (an export, a filter on many frames, an
/// automation run) for the app-wide banner, while this widget is shown.
///
/// In a popup (the progress popup), the popup does not hide the screen's top
/// banner: free users keep it while they wait. On a page (the making video's
/// export, which shows its progress on the page), the page shows the top
/// banner meanwhile, even where it normally has none. Premium members and the
/// ad-free perks still see no banner (the banner frame decides that).
class AdProcessingScope extends StatefulWidget {
  const AdProcessingScope({super.key, required this.child, this.observer});

  final Widget child;

  /// Defaults to the app-wide observer of the root navigator.
  final AdModalVisibilityObserver? observer;

  @override
  State<AdProcessingScope> createState() => _AdProcessingScopeState();
}

class _AdProcessingScopeState extends State<AdProcessingScope> {
  AdModalVisibilityObserver? _registeredWith;

  AdModalVisibilityObserver get _observer =>
      widget.observer ?? adModalVisibilityObserver;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _register();
  }

  @override
  void didUpdateWidget(AdProcessingScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.observer, widget.observer)) _register();
  }

  void _register() {
    final observer = _observer;
    if (!identical(_registeredWith, observer)) {
      _registeredWith?.endTask(this);
      _registeredWith = observer;
    }
    // Rebuilt when the route becomes or stops being the current one.
    observer.beginTask(this, ModalRoute.of(context));
  }

  @override
  void dispose() {
    _registeredWith?.endTask(this);
    _registeredWith = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
