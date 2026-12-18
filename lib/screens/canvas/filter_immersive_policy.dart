import '../../models/filter_def.dart';

/// On phones the filter parameters get the distraction-free canvas. On PC
/// the filter list and parameters live in the left dock instead (the
/// owner's request, 2026-12-18): no focus mode, no floating window, the
/// preview is the big central canvas. [selectedFilter] stays in the
/// signature so callers keep stating the state the decision was made from.
bool shouldUseImmersiveFilterUi({
  required bool panelOpen,
  required bool desktop,
  required FilterDef? selectedFilter,
}) => panelOpen && !desktop;
