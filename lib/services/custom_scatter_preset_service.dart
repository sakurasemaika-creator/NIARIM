import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/custom_scatter_settings.dart';
import '../utils/tolerant_preferences.dart';
import '../utils/transfer_merge.dart';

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

  /// 端末保存データ（.niatra）では、利用者が作った物の一覧として移す
  /// （NiatraSerializerのmergedListKeys）。ほかのマージ対象と違い、
  /// 文字列の一覧ではなくJSONの1つの文字列で保存している。
  static const prefsKey = 'custom_scatter_presets_v1';
  static const shareCardKind = 'customScatter';

  static Future<List<CustomScatterPreset>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return _decode(prefs.readString(prefsKey)) ?? const [];
  }

  // Saves/deletes are load-modify-write: run them one at a time so two
  // quick saves of different names do not overwrite each other.
  static Future<void> _queue = Future<void>.value();

  static Future<void> _serialized(Future<void> Function() work) {
    final run = _queue.then((_) => work());
    _queue = run.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return run;
  }

  /// The stored presets, or null when the saved value is unreadable:
  /// writing then would destroy presets a later version might read
  /// (the same rule mergeTransferred already follows).
  static Future<List<CustomScatterPreset>?> _loadForWrite() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.get(prefsKey);
    if (saved != null && saved is! String) return null;
    return _decode(saved as String?);
  }

  /// [raw]（保存されていたJSON）の中のプリセット。未設定・空なら空の一覧、
  /// 読めない形ならnull（保存を書き換えてはいけない印）。
  static List<CustomScatterPreset>? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return [
        for (final entry in decoded)
          if (entry is Map) CustomScatterPreset.fromJson(entry),
      ];
    } catch (_) {
      return null;
    }
  }

  /// Saves [settings] under [name], replacing a preset of the same name.
  static Future<void> save(String name, CustomScatterSettings settings) {
    if (name.trim().isEmpty) return Future<void>.value();
    return _serialized(() async {
      final stored = await _loadForWrite();
      if (stored == null) return;
      final presets = [...stored];
      final index = presets.indexWhere((p) => p.name == name);
      final preset = CustomScatterPreset(name: name, settings: settings);
      if (index >= 0) {
        presets[index] = preset;
      } else {
        presets.add(preset);
      }
      await _write(presets);
    });
  }

  /// Renames the preset [from] to [to], keeping its place in the list.
  /// A preset already called [to] is replaced (the caller confirms the
  /// overwrite first), so the list never holds two of one name.
  static Future<void> rename(String from, String to) {
    if (to.trim().isEmpty || from == to) return Future<void>.value();
    return _serialized(() async {
      final stored = await _loadForWrite();
      if (stored == null) return;
      final index = stored.indexWhere((p) => p.name == from);
      if (index < 0) return;
      final presets = [...stored]
        ..removeWhere((p) => p.name == to && p.name != from);
      final at = presets.indexWhere((p) => p.name == from);
      presets[at] = CustomScatterPreset(
        name: to,
        settings: stored[index].settings,
      );
      await _write(presets);
    });
  }

  static Future<void> delete(String name) {
    return _serialized(() async {
      final stored = await _loadForWrite();
      if (stored == null) return;
      final presets = [...stored]..removeWhere((p) => p.name == name);
      await _write(presets);
    });
  }

  /// 端末保存データで受け取ったプリセット（保存されていたJSONのまま）を、
  /// この端末の一覧へ足す。この端末のプリセットは書き換えない：同じ名前で
  /// 同じ設定（複製の名前で足したものを含む）は足さず、同じ名前で設定が
  /// 違うものは複製の名前で足す。同じファイルを読み直しても増えない。
  /// この端末の保存が読めない形のときは、消してしまわないよう書かない。
  static Future<void> mergeTransferred(
    String raw, {
    required TransferCopyNames copyNames,
  }) async {
    final incoming = _decode(raw);
    if (incoming == null || incoming.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.get(prefsKey);
    if (saved != null && saved is! String) return;
    final local = _decode(saved as String?);
    if (local == null) return;
    String content(CustomScatterPreset preset) =>
        jsonEncode(preset.settings.toJson());
    final merged = [...local];
    var changed = false;
    for (final preset in incoming) {
      final already = merged.any(
        (p) =>
            TransferCopyNames.related(p.name, preset.name) &&
            content(p) == content(preset),
      );
      if (already) continue;
      if (merged.any((p) => p.name == preset.name)) {
        merged.add(
          CustomScatterPreset(
            name: copyNames.next(preset.name, {for (final p in merged) p.name}),
            settings: preset.settings,
          ),
        );
      } else {
        merged.add(preset);
      }
      changed = true;
    }
    if (changed) await _write(merged);
  }

  static Future<void> _write(List<CustomScatterPreset> presets) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      prefsKey,
      jsonEncode([for (final p in presets) p.toJson()]),
    );
  }
}
