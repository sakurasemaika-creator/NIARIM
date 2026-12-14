import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/autofill_preset.dart';
import '../models/project.dart';
import '../models/scene.dart';
import '../utils/saved_list_reader.dart';
import '../utils/tolerant_preferences.dart';
import '../utils/transfer_merge.dart';
import 'app_directories.dart';

/// 受け取った自動塗り設定（.niashare・.niafill）と同じIDの設定がこの端末に
/// あって、中身が違うときの選び方。
enum AutofillConflictChoice {
  /// IDはそのままで、受け取った中身に置き換える（作品のレイヤーのパーツの
  /// 割り当てはそのままで、次の自動塗りから新しい色で塗る）。
  overwrite,

  /// この端末の設定はそのまま残し、受け取った中身を新しいIDの設定として
  /// 足す。
  addAsNew,
}

/// 受け取った自動塗り設定を、この端末のどの設定・パーツが持つことになったか
/// （[AutofillPresetService.placeShared]の結果）。
class AutofillPresetPlacement {
  /// 受け取った設定のIDごとの、それを持つこの端末の設定のID（同じIDの
  /// ときも入る）。
  final Map<String, String> presetIds = {};

  /// 受け取ったパーツのIDのうち、この端末では別のIDになったものの行き先。
  final Map<String, String> partIds = {};

  /// 足した設定（この端末のID）。
  final List<String> added = [];

  /// 上書きした設定。
  final List<String> updated = [];

  /// 中身が同じなので何も変えなかった設定。
  final List<String> unchanged = [];

  /// 上書きで中身が変わった・増えたパーツ（この端末のID）。
  final Set<String> changedPartIds = {};

  /// 受け取った設定の数（同じIDのものを1つと数える）。
  int get count => presetIds.length;
}

/// 自動塗りプリセットの管理サービス。
/// プロジェクト保存とは独立してプリセットを保持し、SharedPreferencesへ
/// 永続化する（端末単位。プロジェクトファイルには含めない）。
/// レイヤーパネルからのパーツ割り当てUIと、プリセット編集画面の双方から参照する。
class AutofillPresetService extends ChangeNotifier {
  static const _prefsKey = 'autofill_presets';

  /// このサービスが持つ保存のキー。引き継ぎ（.niatra）の「端末保存データ」
  /// では扱わない（「自動塗り設定」の項目が[mergeTransferred]で一覧と
  /// 突き合わせて取り込む。保存を直接書き換えると、動いている一覧の次の
  /// 保存で戻り、起動し直すとこの端末にしか無いプリセットが消える）。
  static const Set<String> savedPreferenceKeys = {_prefsKey};

  final List<AutofillPreset> _presets = [];

  List<AutofillPreset> get presets => List.unmodifiable(_presets);

  /// [base]のHSLを操作して陰影・ハイライト色を作る（アニメ塗りの定番手法：
  /// 影は明度を下げつつ彩度をやや上げる、ハイライトは明度を上げつつ彩度を
  /// 下げる）。サンプルプリセットの「1影・2影・ハイライト」を色相の近い
  /// 一貫した配色で機械的に生成するために使う。サンプルは使い方を学んで
  /// もらうためのものなので、すべてのパーツにきちんと陰影を用意する。
  static int _shade(
    int argb, {
    required double lightnessDelta,
    double saturationDelta = 0,
  }) {
    final a = (argb >> 24) & 0xFF;
    final r = ((argb >> 16) & 0xFF) / 255.0;
    final g = ((argb >> 8) & 0xFF) / 255.0;
    final b = (argb & 0xFF) / 255.0;
    final maxV = [r, g, b].reduce((x, y) => x > y ? x : y);
    final minV = [r, g, b].reduce((x, y) => x < y ? x : y);
    var l = (maxV + minV) / 2;
    double h = 0, s = 0;
    if (maxV != minV) {
      final d = maxV - minV;
      s = l > 0.5 ? d / (2 - maxV - minV) : d / (maxV + minV);
      if (maxV == r) {
        h = ((g - b) / d) % 6;
      } else if (maxV == g) {
        h = (b - r) / d + 2;
      } else {
        h = (r - g) / d + 4;
      }
      h *= 60;
      if (h < 0) h += 360;
    }
    l = (l + lightnessDelta).clamp(0.0, 1.0);
    s = (s + saturationDelta).clamp(0.0, 1.0);
    final c = (1 - (2 * l - 1).abs()) * s;
    final x = c * (1 - ((h / 60) % 2 - 1).abs());
    final m = l - c / 2;
    double rr, gg, bb;
    if (h < 60) {
      rr = c;
      gg = x;
      bb = 0;
    } else if (h < 120) {
      rr = x;
      gg = c;
      bb = 0;
    } else if (h < 180) {
      rr = 0;
      gg = c;
      bb = x;
    } else if (h < 240) {
      rr = 0;
      gg = x;
      bb = c;
    } else if (h < 300) {
      rr = x;
      gg = 0;
      bb = c;
    } else {
      rr = c;
      gg = 0;
      bb = x;
    }
    final nr = ((rr + m) * 255).round().clamp(0, 255);
    final ng = ((gg + m) * 255).round().clamp(0, 255);
    final nb = ((bb + m) * 255).round().clamp(0, 255);
    return (a << 24) | (nr << 16) | (ng << 8) | nb;
  }

  static int _shadow1(int base) =>
      _shade(base, lightnessDelta: -0.12, saturationDelta: 0.05);
  static int _shadow2(int base) =>
      _shade(base, lightnessDelta: -0.26, saturationDelta: 0.08);
  static int _highlight(int base) =>
      _shade(base, lightnessDelta: 0.20, saturationDelta: -0.15);

  /// 髪・肌・服の各パーツ用に、基本色＋1影＋2影＋ハイライトの4パーツを
  /// まとめて生成する（サンプルのすべてのパーツにこれらを用意する）。
  static List<AutofillPart> _shadedSet(
    String idPrefix,
    String name,
    int base,
  ) => [
    AutofillPart(id: '${idPrefix}_base', name: name, color: base),
    AutofillPart(
      id: '${idPrefix}_s1',
      name: '${name}1影',
      color: _shadow1(base),
    ),
    AutofillPart(
      id: '${idPrefix}_s2',
      name: '${name}2影',
      color: _shadow2(base),
    ),
    AutofillPart(
      id: '${idPrefix}_hl',
      name: '$nameハイライト',
      color: _highlight(base),
    ),
  ];

  /// 瞳（白目・瞳孔・虹彩本体・虹彩の影・キャッチライト）をまとめて生成する。
  /// 白目・瞳孔・キャッチライトは実際の作画でも陰影を付けずフラットに
  /// 塗ることが多いため単色のみ、虹彩本体のみ1影を用意する。瞳だけだと
  /// ざっくりしすぎるため、白目や瞳孔の色も別パーツとして持たせている。
  static List<AutofillPart> _eyeSet(String idPrefix, int irisBase) => [
    AutofillPart(id: '${idPrefix}_white', name: '白目', color: 0xFFFAFAF8),
    AutofillPart(id: '${idPrefix}_pupil', name: '瞳孔', color: 0xFF1A1410),
    AutofillPart(id: '${idPrefix}_iris', name: '瞳', color: irisBase),
    AutofillPart(
      id: '${idPrefix}_iris_s1',
      name: '瞳1影',
      color: _shadow1(irisBase),
    ),
    AutofillPart(
      id: '${idPrefix}_iris_hl',
      name: '瞳キャッチライト',
      color: 0xFFFFFFFF,
    ),
  ];

  /// 初回起動時（保存データが存在しない場合）のみ使用するサンプルプリセット。
  /// 各パーツへ1影・2影・ハイライトを用意し、瞳は白目・瞳孔・キャッチライト
  /// まで、服はトップス／ボトムス／シューズへ細分化した、実際の塗り方が
  /// 学べる内容にしている。
  static const AutofillPreset _grayUnderpaintPreset = AutofillPreset(
    id: 'builtin_gray_underpaint',
    name: 'グレー単色の下塗り',
    parts: [
      AutofillPart(
        id: 'builtin_gray_underpaint_base',
        name: '下塗り',
        color: 0xFF808080,
      ),
    ],
  );

  static List<AutofillPreset> _defaultPresets() => [
    _grayUnderpaintPreset,
    AutofillPreset(
      id: 'p1',
      name: '主人公',
      parts: [
        ..._shadedSet('p1_hair', '髪', 0xFF4A3728),
        ..._shadedSet('p1_skin', '肌', 0xFFFFD5B0),
        ..._eyeSet('p1_eye', 0xFF3A6EA5),
        ..._shadedSet('p1_top', 'トップス', 0xFF2C5F8A),
        ..._shadedSet('p1_bottom', 'ボトムス', 0xFF33302E),
        ..._shadedSet('p1_shoes', 'シューズ', 0xFF4A3020),
      ],
    ),
    AutofillPreset(
      id: 'p2',
      name: 'ヒロイン',
      parts: [
        ..._shadedSet('p2_hair', '髪', 0xFFE8C4A0),
        ..._shadedSet('p2_skin', '肌', 0xFFFFE0C8),
        ..._eyeSet('p2_eye', 0xFF8B4513),
        ..._shadedSet('p2_top', 'トップス', 0xFFFF6B9D),
        ..._shadedSet('p2_bottom', 'ボトムス', 0xFFFF8CB0),
        ..._shadedSet('p2_shoes', 'シューズ', 0xFFD94F7A),
        ..._shadedSet('p2_ribbon', 'リボン', 0xFFFF1493),
      ],
    ),
  ];

  static final _samplesById = {
    for (final preset in _defaultPresets()) preset.id: preset,
  };
  static final _samplePartsById = {
    for (final preset in _samplesById.values)
      for (final part in preset.parts) part.id: part,
  };

  // Older saves do not record who named an item. The shipped ID and name
  // together identify untouched default labels.
  static bool hasDefaultPresetName(AutofillPreset preset) =>
      !preset.nameCustomized && _samplesById[preset.id]?.name == preset.name;

  static bool hasDefaultPartName(AutofillPart part) =>
      !part.nameCustomized && _samplePartsById[part.id]?.name == part.name;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.readStringList(_prefsKey);
    _presets.clear();
    if (raw == null) {
      // 初回起動：サンプルプリセットを投入して即座に永続化する。
      // 読めない型の値が入っているときは、既定の内容で動かすだけで
      // 保存は書き換えない。
      _presets.addAll(_defaultPresets());
      if (!prefs.containsKey(_prefsKey)) await _persist();
    } else {
      var intact = true;
      _presets.addAll(
        readSavedJsonList(
          listKey: _prefsKey,
          raw,
          AutofillPreset.fromJson,
          onSkipped: () => intact = false,
        ),
      );
      var changed = _dedupeIds();
      if (_upgradeSampleContent()) changed = true;
      if (_presets.every((preset) => preset.id != _grayUnderpaintPreset.id)) {
        _presets.insert(0, _grayUnderpaintPreset);
        changed = true;
      }
      if (changed) _dedupeIds();
      // 読めない項目があった保存は、起動では書き換えない（後の版でなら
      // 読めるかもしれない自作の内容を、起動しただけで消さない。その一覧を
      // 次に変えたときに、読めた分だけで保存し直される）。
      if (changed && intact) await _persist();
    }
  }

  /// 既存ユーザーが持っているサンプルプリセット（id: 'p1'/'p2'）が、まだ
  /// 旧仕様（ベースカラーのみ・4〜5パーツ）のままの場合、新しい内容
  /// （1影・2影・ハイライト・瞳の細分化・服の細分化を含む）へ差し替える。
  /// パーツ数がそれより多い場合は既にユーザーが手を加えたとみなし触らない。
  bool _upgradeSampleContent() {
    var changed = false;
    for (int i = 0; i < _presets.length; i++) {
      final preset = _presets[i];
      final fresh = _samplesById[preset.id];
      if (fresh == null) continue;
      if (preset.parts.length <= 7 &&
          preset.parts.length < fresh.parts.length &&
          hasDefaultPresetName(preset)) {
        // Keep saved parts when filling out early samples, including any
        // user-supplied names or settings on an existing part.
        final existing = {for (final part in preset.parts) part.id: part};
        final defaults = {for (final part in fresh.parts) part.id};
        _presets[i] = preset.copyWith(
          parts: [
            for (final part in fresh.parts) existing[part.id] ?? part,
            for (final part in preset.parts)
              if (!defaults.contains(part.id)) part,
          ],
        );
        changed = true;
      }
    }
    return changed;
  }

  /// プリセットID・パーツID（プリセット全体）の重複を検出し、2件目以降を
  /// 新しいIDへ差し替えて自己修復する。過去に同一ミリ秒での連続タップ等で
  /// ID採番（'p_${DateTime.now().millisecondsSinceEpoch}'）が衝突すると、
  /// パーツ一覧のReorderableListViewが`part.id`をキーに使っているため
  /// 「Duplicate GlobalKeys detected」の例外でパーツ一覧が完全に壊れる。
  /// 一度保存されてしまった重複IDは再起動しても直らないため、起動時に
  /// 検出して修復する。戻り値は修復が発生したかどうか（trueなら
  /// 呼び出し元で再永続化が必要）。
  bool _dedupeIds() {
    var changed = false;
    final seenPresetIds = <String>{};
    final seenPartIds = <String>{};
    final reservedPartIds = {
      for (final preset in _presets)
        for (final part in preset.parts) part.id,
    };
    final repairStamp = DateTime.now().microsecondsSinceEpoch;
    for (int i = 0; i < _presets.length; i++) {
      var preset = _presets[i];
      if (!seenPresetIds.add(preset.id)) {
        preset = preset.copyWith(
          id: 'p_${DateTime.now().microsecondsSinceEpoch}_$i',
        );
        changed = true;
      }
      final parts = <AutofillPart>[];
      var partsChanged = false;
      for (int j = 0; j < preset.parts.length; j++) {
        var part = preset.parts[j];
        if (!seenPartIds.add(part.id)) {
          // Keep the first matching part so existing project references
          // still resolve the same way as they did before this repair.
          final base = 'part_${repairStamp}_${i}_$j';
          var replacement = base;
          for (var suffix = 2; !reservedPartIds.add(replacement); suffix++) {
            replacement = '${base}_$suffix';
          }
          seenPartIds.add(replacement);
          part = part.copyWith(id: replacement);
          partsChanged = true;
        }
        parts.add(part);
      }
      if (partsChanged) {
        preset = preset.copyWith(parts: parts);
        changed = true;
      }
      _presets[i] = preset;
    }
    return changed;
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setSavedJsonList(
      _prefsKey,
      _presets.map((p) => jsonEncode(p.toJson())).toList(),
    );
  }

  AutofillPart? findPart(String partId) {
    for (final preset in _presets) {
      for (final part in preset.parts) {
        if (part.id == partId) return part;
      }
    }
    return null;
  }

  /// [scenes]のレイヤーが割り当てているパーツのID。
  static Set<String> partIdsIn(Iterable<Scene> scenes) => {
    for (final scene in scenes)
      for (final frame in scene.frames)
        for (final layer in frame.layers) ?layer.partId,
  };

  /// [project]（シーンは[scenes]）が使う自動塗り設定（この端末の一覧の順）：
  /// レイヤーが割り当てたパーツを持つ設定と、プロジェクトで使う設定を
  /// 絞り込んでいればその設定（絞り込んでいない＝すべての設定は数えない）。
  List<AutofillPreset> presetsUsedBy(Project project, Iterable<Scene> scenes) {
    final partIds = partIdsIn(scenes);
    final enabled = project.enabledAutofillPresetIds?.toSet() ?? const {};
    return [
      for (final preset in _presets)
        if (enabled.contains(preset.id) ||
            preset.parts.any((part) => partIds.contains(part.id)))
          preset,
    ];
  }

  /// この端末の[local]を、受け取った[received]で上書きしたときの中身。IDは
  /// この端末のまま、名前とパーツ（パーツのIDも）は受け取ったもの。
  /// 受け取った設定に無いこの端末だけのパーツは、どれも消さずに後ろに並べる
  /// （この端末の内容を失わない。作品だけでなく、手動の保存・自動保存の
  /// レイヤーもパーツをIDで指していて、後で読み込んだ保存が無いパーツを
  /// 指すことになるため）。お気に入りとサムネイルの画像はこの端末のまま
  /// （パーツのお気に入りも、同じIDのパーツのまま）。
  static AutofillPreset overwritten(
    AutofillPreset local,
    AutofillPreset received,
  ) {
    final localParts = {for (final part in local.parts) part.id: part};
    final receivedIds = {for (final part in received.parts) part.id};
    return local.copyWith(
      name: received.name,
      nameCustomized: received.nameCustomized,
      parts: [
        for (final part in received.parts)
          part.copyWith(isFavorite: localParts[part.id]?.isFavorite ?? false),
        for (final part in local.parts)
          if (!receivedIds.contains(part.id)) part,
      ],
    );
  }

  /// 受け取った設定のうち、同じIDの設定がこの端末にあり、受け取った中身を
  /// この端末の設定が持っていないもの（[placeShared]の前に、どうするかを聞く
  /// 設定。比べ方は[AutofillPreset.holdsSharedContentOf]：この端末だけの
  /// パーツは比べないので、上書きした後に同じファイルを受け取り直しても
  /// 聞かない）。受け取った順で、同じIDは最初の1つだけ。
  List<({AutofillPreset local, AutofillPreset received})> sharedConflicts(
    List<AutofillPreset> received,
  ) {
    final seen = <String>{};
    final conflicts = <({AutofillPreset local, AutofillPreset received})>[];
    for (final preset in received) {
      if (!seen.add(preset.id)) continue;
      final local = _presets.where((p) => p.id == preset.id).firstOrNull;
      if (local == null) continue;
      if (local.holdsSharedContentOf(preset)) continue;
      conflicts.add((local: local, received: preset));
    }
    return conflicts;
  }

  /// 受け取った設定（.niashareに入れた設定・.niafill）をこの端末の一覧へ
  /// 入れる。
  ///
  /// - 同じIDの設定がこの端末に無い：IDのまま足す（作品のレイヤーが、
  ///   送った端末と同じIDでパーツを見つける）。
  /// - 同じIDで、受け取った中身をこの端末の設定がもう持っている
  ///   （[AutofillPreset.holdsSharedContentOf]）：何も変えない。
  /// - 同じIDで中身が違う：[choices]の選び方で、上書き（[overwritten]）か
  ///   別の設定として足す（新しい設定のIDとパーツのID。[asNew]が名前などを
  ///   整える）。選び方が無ければ別の設定として足す（この端末の内容を
  ///   黙って失わない）。
  /// - 同じ読み込みの中で前に出てきたIDの設定は、別の設定として足す。
  ///
  /// 受け取ったパーツのIDが、この端末のほかの設定のパーツと同じなら、新しい
  /// IDに変える（同じIDのパーツが2つあると、レイヤーがどちらのパーツを
  /// 使うか決まらない）。IDを変えたパーツは結果の
  /// [AutofillPresetPlacement.partIds]に入るので、一緒に受け取った作品の
  /// レイヤーはそちらへ付け替えること。
  Future<AutofillPresetPlacement> placeShared(
    List<AutofillPreset> received, {
    Map<String, AutofillConflictChoice> choices = const {},
    required AutofillPreset Function(AutofillPreset received) asNew,
  }) async {
    final placement = AutofillPresetPlacement();
    final stamp = DateTime.now().microsecondsSinceEpoch;
    var serial = 0;
    String freshPresetId() {
      while (true) {
        final id = 'p_${stamp}_${serial++}';
        if (_presets.every((p) => p.id != id)) return id;
      }
    }

    // [preset]のパーツのうち、ほかの設定のパーツ（[ownerIndex]の設定は除く）
    // と同じIDのものを新しいIDにする。[sources]は、パーツの受け取ったときの
    // ID（[placement]の行き先を書くため）。
    AutofillPreset withFreePartIds(
      AutofillPreset preset,
      int ownerIndex,
      List<String?> sources,
    ) {
      final taken = <String>{
        for (var i = 0; i < _presets.length; i++)
          if (i != ownerIndex)
            for (final part in _presets[i].parts) part.id,
      };
      final parts = <AutofillPart>[];
      var changed = false;
      for (var j = 0; j < preset.parts.length; j++) {
        var part = preset.parts[j];
        if (!taken.add(part.id)) {
          var id = '${preset.id}_part_${stamp}_$j';
          for (var n = 2; !taken.add(id); n++) {
            id = '${preset.id}_part_${stamp}_${j}_$n';
          }
          part = part.copyWith(id: id);
          changed = true;
        }
        final source = j < sources.length ? sources[j] : null;
        if (source != null && source != part.id) {
          placement.partIds[source] = part.id;
        }
        parts.add(part);
      }
      return changed ? preset.copyWith(parts: parts) : preset;
    }

    AutofillPreset unmarked(AutofillPreset preset) => preset.copyWith(
      thumbnailPath: null,
      isFavorite: false,
      parts: [
        for (final part in preset.parts) part.copyWith(isFavorite: false),
      ],
    );

    String partContent(AutofillPart part) =>
        jsonEncode(part.toJson()..remove('isFavorite'));

    var changed = false;
    final seen = <String>{};
    for (final incoming in received) {
      final firstTime = seen.add(incoming.id);
      // 同じ読み込みで2つ目に出てきた設定のパーツは、作品のレイヤーの行き先に
      // しない（レイヤーは1つ目の設定のパーツを使う）。
      final receivedPartIds = firstTime
          ? [for (final part in incoming.parts) part.id]
          : const <String>[];
      if (firstTime) {
        final index = _presets.indexWhere((p) => p.id == incoming.id);
        if (index < 0) {
          final added = withFreePartIds(
            unmarked(incoming),
            _presets.length,
            receivedPartIds,
          );
          _presets.add(added);
          placement.presetIds[incoming.id] = added.id;
          placement.added.add(added.id);
          changed = true;
          continue;
        }
        final local = _presets[index];
        if (local.holdsSharedContentOf(incoming)) {
          placement.presetIds[incoming.id] = local.id;
          placement.unchanged.add(local.id);
          continue;
        }
        if (choices[incoming.id] == AutofillConflictChoice.overwrite) {
          final updated = withFreePartIds(
            overwritten(local, incoming),
            index,
            receivedPartIds,
          );
          final before = {
            for (final part in local.parts) part.id: partContent(part),
          };
          for (final part in updated.parts) {
            if (before[part.id] != partContent(part)) {
              placement.changedPartIds.add(part.id);
            }
          }
          _presets[index] = updated;
          placement.presetIds[incoming.id] = local.id;
          placement.updated.add(local.id);
          changed = true;
          continue;
        }
      }
      // 別の設定として足す（新しい設定のIDと、それに合わせたパーツのID）。
      final copy = withFreePartIds(
        unmarked(
          asNew(incoming),
        ).copyWithNewId(id: freshPresetId(), isFavorite: false),
        _presets.length,
        receivedPartIds,
      );
      _presets.add(copy);
      placement.presetIds.putIfAbsent(incoming.id, () => copy.id);
      placement.added.add(copy.id);
      changed = true;
    }
    if (changed) {
      await _persist();
      notifyListeners();
    }
    return placement;
  }

  Future<void> addPreset(AutofillPreset preset) async {
    _presets.add(preset);
    // Imported presets keep IDs that can restore existing layer references.
    // Only IDs already in use need to be replaced on the added copy.
    _dedupeIds();
    await _persist();
    notifyListeners();
  }

  /// 引き継ぎ（.niatra）で受け取ったプリセットを、この端末の一覧へ合わせて
  /// 保存する。この端末の内容は黙って失わない（決まりは
  /// [mergeTransferredItems]）：同じIDで中身が違えば、この端末のプリセットを
  /// 残し、受け取った方を「名前 (コピー)」（新しいプリセットIDとパーツID）と
  /// して足す。見本（「主人公」等、どの端末にもあるID）は、この端末で見本の
  /// ままなら受け取った方で置き換える。ただし、この端末のパーツが1つでも
  /// 無くなるとき（作品のレイヤーがパーツをIDで指している）と、この端末で
  /// サムネイルを付けているとき（この端末の画像を替えない）は置き換えない。
  ///
  /// パーツが使うトーンは、合わせた後でもう1台のトーンの中身を持つこの端末の
  /// トーンにする（[toneIds]、[transferredItemId]）。比べるときは、もう1台の
  /// トーンと、引き継ぎでその版を足したこの端末の複製を同じトーンとみなす
  /// （[TransferCopyRecord.origin]）。サムネイルの画像は比べない：受け取った
  /// 画像が無ければ同じIDのプリセットのこの端末の画像を使い、同じ中身の
  /// プリセットがこの端末で画像を持っていなければ受け取った画像を付ける
  /// （この端末の画像は替えない）。
  ///
  /// 受け取ったプリセットのIDごとの、合わせた後でその中身を持つこの端末の
  /// プリセットのIDを[placed]へ、そのパーツのIDごとの、そのプリセットの同じ
  /// 位置のパーツのIDを[placedParts]へ書く（移した作品が使うプリセットと
  /// パーツを合わせるため）。受け取ったプリセットの中身を持つことになった
  /// この端末のプリセット（複製・名前に番号を付けて足したプリセット・同じ
  /// 中身で別のIDのプリセット）とそのパーツは、受け取ったプリセット・パーツの
  /// 版を持つ項目として書き留める（[TransferCopyRecord.autofillPresets]・
  /// [TransferCopyRecord.autofillParts]）。
  /// 変えたときだけ保存する。
  Future<void> mergeTransferred(
    List<AutofillPreset> incoming, {
    required TransferCopyNames copyNames,
    Map<String, String> toneIds = const {},
    Map<String, String>? placed,
    Map<String, String>? placedParts,
  }) async {
    final shipped = {for (final p in _defaultPresets()) p.id: p};
    final resolved = [
      for (final preset in incoming)
        preset.copyWith(
          thumbnailPath: _fileExists(preset.thumbnailPath)
              ? preset.thumbnailPath
              : _presets
                    .where((p) => p.id == preset.id)
                    .firstOrNull
                    ?.thumbnailPath,
          parts: [
            for (final part in preset.parts)
              part.toneId == null
                  ? part
                  : part.copyWith(
                      toneId: transferredItemId(part.toneId, toneIds),
                    ),
          ],
        ),
    ];
    final tones = await TransferCopyRecord.read(TransferCopyRecord.tones);
    // Keep transfer identity compatible with records written before localized
    // sample names. The flag only controls how the saved name is displayed.
    Object? contentOf(AutofillPreset p) => [
      for (final part in p.parts)
        part.toJson()
          ..remove('id')
          ..remove('nameCustomized')
          ..['toneId'] = part.toneId == null
              ? null
              : tones.origin(part.toneId!),
    ];
    final where = placed ?? <String, String>{};
    final idsBefore = {for (final p in _presets) p.id};
    // 前の読み込みでもう1台の版を足した複製（名前を変えていても見つける）。
    final copies = await TransferCopyRecord.read(
      TransferCopyRecord.autofillPresets,
    );
    var changed = mergeTransferredItems(
      _presets,
      resolved,
      TransferMergeRules<AutofillPreset>(
        idOf: (p) => p.id,
        nameOf: (p) => p.name,
        contentOf: contentOf,
        organizationOf: (p) =>
            (favorite: p.isFavorite, tags: const [], folderId: null),
        withOrganization: (p, o) => p.copyWith(isFavorite: o.favorite),
        asCopy: (p, id, name) => p.copyWithNewId(id: id, name: name),
        newId: (attempt) =>
            'p_${DateTime.now().microsecondsSinceEpoch}_$attempt',
        copyNames: copyNames,
        shippedOf: (id) => shipped[id],
        canReplaceShipped: (local, theirs) {
          if (_fileExists(local.thumbnailPath)) return false;
          final kept = {for (final part in theirs.parts) part.id};
          return local.parts.every((part) => kept.contains(part.id));
        },
      ),
      placed: where,
      copies: copies,
    );
    if (changed) _dedupeIds();
    // 受け取ったプリセットの中身を別のパーツのIDで持つこの端末のプリセット
    // （複製として足したプリセット、名前に番号を付けて足したプリセット〔ID
    // はそのままでもパーツのIDは新しい〕、同じ中身で別のIDのこの端末の
    // プリセット）のパーツは、受け取ったパーツの版を持つパーツ。
    final parts = await TransferCopyRecord.read(
      TransferCopyRecord.autofillParts,
    );
    for (final preset in resolved) {
      final heldBy = where[preset.id];
      if (heldBy == null ||
          (heldBy == preset.id && idsBefore.contains(heldBy))) {
        continue;
      }
      final holder = _presets.where((p) => p.id == heldBy).firstOrNull;
      if (holder == null) continue;
      for (var i = 0; i < preset.parts.length && i < holder.parts.length; i++) {
        if (preset.parts[i].id == holder.parts[i].id) continue;
        parts.add(preset.parts[i].id, holder.parts[i].id);
      }
    }
    await copies.save();
    await parts.save();
    for (final preset in resolved) {
      final index = _presets.indexWhere((p) => p.id == where[preset.id]);
      if (index < 0) continue;
      final local = _presets[index];
      // 画像の無い同じプリセットへは、受け取った画像を付ける。
      if (_fileExists(preset.thumbnailPath) &&
          !_fileExists(local.thumbnailPath)) {
        _presets[index] = local.copyWith(thumbnailPath: preset.thumbnailPath);
        changed = true;
      }
      // パーツは同じ中身のプリセットの同じ位置のパーツ（もう1台で同じIDの
      // パーツを持つプリセットが2つあれば、作品が使っていた前の方）。
      if (placedParts == null ||
          jsonEncode(contentOf(local)) != jsonEncode(contentOf(preset))) {
        continue;
      }
      for (var i = 0; i < preset.parts.length; i++) {
        placedParts.putIfAbsent(preset.parts[i].id, () => local.parts[i].id);
      }
    }
    if (!changed) return;
    await _persist();
    notifyListeners();
  }

  static bool _fileExists(String? path) {
    if (path == null || path.isEmpty) return false;
    try {
      return File(path).existsSync();
    } on UnsupportedError {
      return false;
    } on FileSystemException {
      return false;
    }
  }

  Future<void> updatePreset(AutofillPreset updated) async {
    final idx = _presets.indexWhere((p) => p.id == updated.id);
    if (idx >= 0) {
      _presets[idx] = updated;
      await _persist();
      notifyListeners();
    }
  }

  Future<void> removePreset(String id) async {
    _presets.removeWhere((p) => p.id == id);
    await _persist();
    notifyListeners();
  }

  Future<Directory> _thumbnailsDir() async {
    final base = await appDocumentsDirectory();
    final dir = Directory('${base.path}/niarim/autofill_thumbnails');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  /// [pngBytes]（1:1トリミング済みのPNG）をプリセットのサムネイル画像として
  /// 登録する。アプリ専用領域へ保存して永続化する。
  Future<void> setPresetThumbnailBytes(
    String presetId,
    Uint8List pngBytes,
  ) async {
    final idx = _presets.indexWhere((p) => p.id == presetId);
    if (idx < 0) return;
    final dir = await _thumbnailsDir();
    // A preset id from a shared card can contain path separators;
    // the thumbnail name must stay inside the thumbnails folder.
    final safeId = presetId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final fileName = '${safeId}_${DateTime.now().microsecondsSinceEpoch}.png';
    final destPath = '${dir.path}/$fileName';
    await File(destPath).writeAsBytes(pngBytes);
    final oldPath = _presets[idx].thumbnailPath;
    _presets[idx] = _presets[idx].copyWith(thumbnailPath: destPath);
    await _deleteUnusedThumbnail(oldPath);
    await _persist();
    notifyListeners();
  }

  Future<void> clearPresetThumbnail(String presetId) async {
    final idx = _presets.indexWhere((p) => p.id == presetId);
    if (idx < 0) return;
    final oldPath = _presets[idx].thumbnailPath;
    _presets[idx] = _presets[idx].copyWith(thumbnailPath: null);
    await _deleteUnusedThumbnail(oldPath);
    await _persist();
    notifyListeners();
  }

  /// 前のサムネイルの画像を消す。ほかのプリセットが使っている画像は消さない
  /// （複製したプリセット・引き継ぎで足した複製は、元のプリセットと同じ
  /// 画像のファイルを使うことがある）。
  Future<void> _deleteUnusedThumbnail(String? path) async {
    if (path == null || _presets.any((p) => p.thumbnailPath == path)) return;
    // Only ever delete inside the thumbnails folder: a stored path
    // from a received file must not name an arbitrary file to remove.
    final dir = await _thumbnailsDir();
    if (!path.startsWith('${dir.path}/')) return;
    final file = File(path);
    if (file.existsSync()) {
      try {
        await file.delete();
      } catch (_) {}
    }
  }
}
