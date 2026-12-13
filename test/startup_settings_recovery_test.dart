import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a damaged size preset must not prevent loading valid settings',
    () async {
      final good = jsonEncode({
        'id': 'kept',
        'name': '保存済み',
        'width': 1920,
        'height': 1080,
      });
      final originals = [good, '{broken', '{"id":42}'];
      SharedPreferences.setMockInitialValues({
        'custom_size_presets': originals,
        'language': 'fr',
        'undo_limit': 80,
      });
      final service = SettingsService();
      addTearDown(service.dispose);
      await service.init();
      expect(service.language, 'fr');
      expect(service.undoLimit, 80);
      expect(service.customSizePresets.map((p) => p.id), ['kept']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('custom_size_presets'), originals);
    },
  );

  test(
    'damaged current theme falls back without overwriting saved JSON',
    () async {
      SharedPreferences.setMockInitialValues({'theme_current_json': '{broken'});
      final service = ThemeService();
      addTearDown(service.dispose);
      await service.init();
      expect(service.presets, isNotEmpty);
      expect(service.current.id, service.presets.first.id);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_current_json'), '{broken');
    },
  );

  test(
    'a damaged saved theme does not discard valid neighboring themes',
    () async {
      final custom = AppThemePreset.defaultLight.copyWith(
        id: 'kept_custom',
        name: '保存済みカスタム',
      );
      final originals = [jsonEncode(custom.toJson()), '{broken', '{"id":42}'];
      SharedPreferences.setMockInitialValues({'theme_presets': originals});
      final service = ThemeService();
      addTearDown(service.dispose);
      await service.init();
      expect(service.presets.any((p) => p.id == 'kept_custom'), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('theme_presets'), originals);
    },
  );

  test(
    'damaged choice settings fall back instead of being used as-is',
    () async {
      // A damaged transfer or saved value must not invent choices the
      // settings screens never offer: a 1-day trash retention would
      // permanently delete trashed works at the next sweep, and an
      // unknown language code has no localization.
      SharedPreferences.setMockInitialValues({
        'default_fps': 0,
        'trash_auto_delete': 1,
        'language': 'xx',
      });
      final service = SettingsService();
      addTearDown(service.dispose);
      await service.init();
      expect(service.defaultFps, 12);
      expect(service.trashAutoDeleteDays, 0);
      expect(
        service.language,
        isIn(['ja', 'en', 'zh', 'ko', 'zh_Hant', 'fr', 'es']),
      );
      // The saved values are left alone, like the undo limit.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('default_fps'), 0);
      expect(prefs.getInt('trash_auto_delete'), 1);
      expect(prefs.getString('language'), 'xx');
    },
  );

  test('invalid choice settings are not saved by their setters', () async {
    SharedPreferences.setMockInitialValues({
      'default_fps': 24,
      'trash_auto_delete': 30,
      'language': 'fr',
    });
    final service = SettingsService();
    addTearDown(service.dispose);
    await service.init();

    await service.setDefaultFps(-8);
    await service.setTrashAutoDelete(1);
    await service.setLanguage('xx');

    expect(service.defaultFps, 24);
    expect(service.trashAutoDeleteDays, 30);
    expect(service.language, 'fr');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('default_fps'), 24);
    expect(prefs.getInt('trash_auto_delete'), 30);
    expect(prefs.getString('language'), 'fr');
  });

  test('damaged numeric settings are kept inside their ranges', () async {
    SharedPreferences.setMockInitialValues({
      'default_drawing_area_scale': double.nan,
      'bucket_tolerance': 9999.0,
      'bucket_expand_px': -3,
      'hold_eyedropper_seconds': double.infinity,
      'timeline_preview_height_fraction': 2.0,
      'timeline_track_height_level': 99,
      'desktop_panel_width': double.nan,
      'desktop_tool_panel_width': 10.0,
    });
    final service = SettingsService();
    addTearDown(service.dispose);
    await service.init();

    expect(service.defaultDrawingAreaScale, 2.0);
    expect(service.bucketTolerance, 100.0);
    expect(service.bucketExpandPx, 0);
    expect(service.holdEyedropperSeconds, 0.5);
    expect(
      service.timelinePreviewHeightFraction,
      SettingsService.maxTimelinePreviewFraction,
    );
    expect(service.timelineTrackHeightLevel, 5);
    expect(service.desktopPanelWidth, 280.0);
    expect(service.desktopToolPanelWidth, 200.0);
  });
}
