import '../../models/filter_def.dart';

/// Every filter, including built-in, duplicated, and user-defined entries,
/// gets the same distraction-free canvas while its parameters are active.
///
/// The catalogue itself is the same pop-up on PC as on phones (the owner's
/// request, 2026-12-16): the filter panel never sits in the left/right
/// dock, so opening it — before any filter is chosen — already shows the
/// focus window. [desktop] and [selectedFilter] no longer change the
/// answer; they stay in the signature so callers keep stating the state
/// the decision was made from.
bool shouldUseImmersiveFilterUi({
  required bool panelOpen,
  required bool desktop,
  required FilterDef? selectedFilter,
}) => panelOpen;
