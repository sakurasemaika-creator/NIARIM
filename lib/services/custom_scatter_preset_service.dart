import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/custom_scatter_settings.dart';

/// Named custom-scatter settings kept on this device, plus the JSON shape
/// share cards carry (kind `customScatter`).
class CustomScatterPreset {
  const CustomScatterPreset({required this.name, required this.settings});

  final String name;
  final CustomScatterSettings settings;

  Map<String, dynamic> toJson() => {
    'name': name,
    'settings': settings.toJson(),
  };

  factory CustomScatterPreset.fromJson(Map<dynamic, dynamic> json) {
    final settings = json['settings'];
    return CustomScatterPreset(
      name: json['name'] is String ? json['name'] as String : '',
      settings: settings is Map
          ? CustomScatterSettings.fromJson(settings)
          : const CustomScatterSettings(),
    );
  }
}

class CustomScatterPresetService {
  const CustomScatterPresetService._();

  static const _prefsKey = 'custom_scatter_presets_v1';
  static const shareCardKind = 'customScatter';

  static Future<List<CustomScatterPreset>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final entry in decoded)
          if (entry is Map) CustomScatterPreset.fromJson(entry),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Saves [settings] under [name], replacing a preset of the same name.
  static Future<void> save(String name, CustomScatterSettings settings) async {
    final presets = [...await load()];
    final index = presets.indexWhere((p) => p.name == name);
    final preset = CustomScatterPreset(name: name, settings: settings);
    if (index >= 0) {
      presets[index] = preset;
    } else {
      presets.add(preset);
    }
    await _write(presets);
  }

  static Future<void> delete(String name) async {
    final presets = [...await load()]..removeWhere((p) => p.name == name);
    await _write(presets);
  }

  static Future<void> _write(List<CustomScatterPreset> presets) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode([for (final p in presets) p.toJson()]),
    );
  }
}
