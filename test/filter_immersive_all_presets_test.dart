import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/filter_def.dart';
import 'package:niarim/screens/canvas/filter_immersive_policy.dart';
import 'package:niarim/services/filter_service.dart';

void main() {
  test('Desktop filters live in the left dock, never immersive', () {
    final filters = FilterService.builtInFilters;
    expect(filters.length, greaterThan(15));
    for (final filter in filters) {
      expect(
        shouldUseImmersiveFilterUi(
          panelOpen: true,
          desktop: true,
          selectedFilter: filter,
        ),
        isFalse,
        reason: '${filter.id}: ${filter.name} must stay in the left dock',
      );
    }
  });

  test('Custom filters and instant inversion use the same dock rule', () {
    final custom = FilterDef(
      id: 'custom-focus',
      name: 'User filter',
      kind: FilterKind.gaussianBlur,
    );
    for (final filter in [
      custom,
      FilterService.builtInFilters.firstWhere((f) => f.id == 'Filter0025'),
    ]) {
      expect(
        shouldUseImmersiveFilterUi(
          panelOpen: true,
          desktop: true,
          selectedFilter: filter,
        ),
        isFalse,
      );
    }
  });

  test('Closing adjustment restores chrome; the desktop catalogue lives '
      'in the left dock, phones keep the focus window', () {
    final filter = FilterService.builtInFilters.first;
    expect(
      shouldUseImmersiveFilterUi(
        panelOpen: false,
        desktop: true,
        selectedFilter: filter,
      ),
      isFalse,
    );
    expect(
      shouldUseImmersiveFilterUi(
        panelOpen: true,
        desktop: true,
        selectedFilter: null,
      ),
      isFalse,
    );
    expect(
      shouldUseImmersiveFilterUi(
        panelOpen: true,
        desktop: false,
        selectedFilter: null,
      ),
      isTrue,
    );
  });
}
