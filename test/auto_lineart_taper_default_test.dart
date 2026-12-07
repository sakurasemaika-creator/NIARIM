import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/custom_automation_builtin_presets.dart';
import 'package:niarim/models/filter_def.dart';
import 'package:niarim/services/filter_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 自動線画の入り抜きは既定で切る（所有者の依頼、2026-12-04「自動線画
/// フィルターはデフォルトでは入り抜きオフにしてください。任意で切り替え
/// られる状態にはしてほしいですが」）。前の版が保存した組み込みの自動線画は
/// 1回だけ切り、その後に利用者が入れた入り抜きと利用者の複製は残す。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  FilterDef autoLineart(FilterService service) => service.filters.firstWhere(
    (f) => f.id == FilterService.autoLineartFilterId,
  );

  Future<List<String>> savedFilters() async {
    SharedPreferences.setMockInitialValues({});
    final defaults = FilterService();
    await defaults.init();
    return [
      for (final f in defaults.filters)
        jsonEncode(
          (f.id == FilterService.autoLineartFilterId
                  ? f.copyWith(autoLineartTaper: true)
                  : f)
              .toJson(),
        ),
    ];
  }

  test(
    'a new install starts with the taper off and can switch it on',
    () async {
      SharedPreferences.setMockInitialValues({});
      final service = FilterService();
      await service.init();
      expect(autoLineart(service).autoLineartTaper, isFalse);
      // The taper length is kept, so turning the switch on uses it.
      expect(autoLineart(service).autoLineartTaperLength, 8);
      service.updateFilterParams(
        FilterService.autoLineartFilterId,
        autoLineartTaper: true,
      );
      expect(autoLineart(service).autoLineartTaper, isTrue);
      expect(
        const FilterDef(
          id: 'x',
          name: 'x',
          kind: FilterKind.autoLineart,
        ).autoLineartTaper,
        isFalse,
      );
    },
  );

  test(
    'the built-in saved by an earlier version is switched off once',
    () async {
      final saved = await savedFilters();
      SharedPreferences.setMockInitialValues({
        'draw_filters': [
          ...saved,
          jsonEncode(
            const FilterDef(
              id: 'user-copy',
              name: '自動線画 (コピー)',
              kind: FilterKind.autoLineart,
              autoLineartTaper: true,
            ).toJson(),
          ),
        ],
      });
      final service = FilterService();
      await service.init();
      expect(autoLineart(service).autoLineartTaper, isFalse);
      expect(
        service.filters.firstWhere((f) => f.id == 'user-copy').autoLineartTaper,
        isTrue,
        reason: "the user's own copy keeps its taper",
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(FilterService.autoLineartTaperOffKey), isTrue);
      final stored = prefs
          .getStringList('draw_filters')!
          .map((s) => FilterDef.fromJson(jsonDecode(s) as Map<String, dynamic>))
          .firstWhere((f) => f.id == FilterService.autoLineartFilterId);
      expect(stored.autoLineartTaper, isFalse, reason: 'written back');

      // Turned on again by the user, it stays on after the next launch.
      service.updateFilterParams(
        FilterService.autoLineartFilterId,
        autoLineartTaper: true,
      );
      await Future<void>.delayed(Duration.zero);
      final relaunched = FilterService();
      await relaunched.init();
      expect(autoLineart(relaunched).autoLineartTaper, isTrue);
    },
  );

  test('a filter saved before the switch existed still tapers', () {
    final json = const FilterDef(
      id: 'old',
      name: '自動線画',
      kind: FilterKind.autoLineart,
    ).toJson()..remove('autoLineartTaper');
    expect(FilterDef.fromJson(json).autoLineartTaper, isTrue);
  });

  test('the official automation uses the auto line-art without taper', () {
    final steps = [
      for (final preset in CustomAutomationBuiltinPresets.all())
        for (final step in preset.steps)
          if (step.args['filter'] case final Map raw)
            if (raw['id'] == FilterService.autoLineartFilterId)
              FilterDef.fromJson(Map<String, dynamic>.from(raw)),
    ];
    expect(steps, isNotEmpty);
    for (final filter in steps) {
      expect(filter.autoLineartTaper, isFalse);
    }
  });
}
