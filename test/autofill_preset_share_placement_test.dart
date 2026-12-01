import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/engine/niapro_serializer.dart';
import 'package:niarim/models/autofill_preset.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/project.dart';
import 'package:niarim/models/scene.dart';
import 'package:niarim/services/autofill_preset_service.dart';
import 'package:niarim/widgets/autofill_share_import.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 受け取った自動塗り設定（.niashareに入れた設定・.niafill）をこの端末へ入れる
/// 決まり（[AutofillPresetService.placeShared]）。分担作業で同じ設定が何度も
/// 行き来しても、作品のレイヤーのパーツの割り当てが切れないこと。
AutofillPreset _team({
  int skin = 0xFFFFD5B0,
  int hair = 0xFF4A3728,
  bool withHair = true,
  String name = 'チーム',
}) => AutofillPreset(
  id: 'team',
  name: name,
  parts: [
    AutofillPart(id: 'team_skin', name: '肌', color: skin),
    if (withHair) AutofillPart(id: 'team_hair', name: '髪', color: hair),
  ],
);

Future<AutofillPresetService> _device({
  List<AutofillPreset> extra = const [],
}) async {
  SharedPreferences.setMockInitialValues({});
  final service = AutofillPresetService();
  await service.init();
  for (final preset in extra) {
    await service.addPreset(preset);
  }
  return service;
}

AutofillPreset _here(AutofillPresetService service, String id) =>
    service.presets.singleWhere((p) => p.id == id);

AutofillPreset _copyOf(AutofillPreset received) =>
    received.copyWith(name: '${received.name} (2)', nameCustomized: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a setting this device does not have keeps its IDs', () async {
    final service = await _device();
    final placement = await service.placeShared([_team()], asNew: _copyOf);
    expect(placement.added, ['team']);
    expect(placement.partIds, isEmpty, reason: 'レイヤーはそのままパーツを見つける');
    expect(_here(service, 'team').sameSharedContent(_team()), isTrue);
    expect(service.findPart('team_skin')?.color, 0xFFFFD5B0);
  });

  test('the same content is used as it is and nothing is asked', () async {
    final service = await _device(extra: [_team()]);
    // この端末で付けたお気に入りは中身として比べない。
    await service.updatePreset(
      _here(service, 'team').copyWith(isFavorite: true),
    );
    final before = service.presets.length;
    expect(service.sharedConflicts([_team()]), isEmpty);
    final placement = await service.placeShared([_team()], asNew: _copyOf);
    expect(placement.unchanged, ['team']);
    expect(placement.added, isEmpty);
    expect(service.presets.length, before);
    expect(_here(service, 'team').isFavorite, isTrue);
  });

  test('overwrite keeps the ID, this device\'s favourite and picture, and '
      'parts its works use', () async {
    final service = await _device(
      extra: [
        _team().copyWith(
          isFavorite: true,
          parts: [
            ..._team().parts,
            const AutofillPart(id: 'team_eye', name: '目', color: 0xFF0000FF),
            const AutofillPart(id: 'team_old', name: '古い', color: 0xFF00FF00),
          ],
        ),
      ],
    );
    // 受け取った設定には髪・目・古いパーツが無い。目だけをこの端末の作品が使う。
    final received = _team(skin: 0xFFE0A080, withHair: false);
    final conflicts = service.sharedConflicts(
      [received],
      partIdsInUse: {'team_skin', 'team_eye'},
    );
    expect(conflicts.single.received.id, 'team');
    final placement = await service.placeShared(
      [received],
      choices: {'team': AutofillConflictChoice.overwrite},
      partIdsInUse: {'team_skin', 'team_eye'},
      asNew: _copyOf,
    );
    expect(placement.updated, ['team']);
    final here = _here(service, 'team');
    expect([for (final p in here.parts) p.id], ['team_skin', 'team_eye']);
    expect(here.parts.first.color, 0xFFE0A080);
    expect(here.isFavorite, isTrue, reason: 'お気に入りはこの端末の整理');
    expect(placement.changedPartIds, {'team_skin'});
    expect(service.findPart('team_hair'), isNull, reason: 'どの作品も使っていない');
    // もう一度同じ設定を受け取っても、聞かない（残したパーツで中身が違って
    // 見えない）。
    expect(
      service.sharedConflicts([received], partIdsInUse: {'team_eye'}),
      isEmpty,
    );
  });

  test('add as new: new IDs, this device\'s setting stays, and the received '
      'work points to the copy', () async {
    final service = await _device(extra: [_team()]);
    final received = _team(skin: 0xFF112233);
    final placement = await service.placeShared(
      [received],
      choices: {'team': AutofillConflictChoice.addAsNew},
      asNew: _copyOf,
    );
    expect(_here(service, 'team').sameSharedContent(_team()), isTrue);
    final copyId = placement.presetIds['team']!;
    expect(copyId, isNot('team'));
    final copy = _here(service, copyId);
    expect(copy.name, 'チーム (2)');
    expect(copy.parts.first.color, 0xFF112233);
    expect(placement.partIds['team_skin'], copy.parts[0].id);
    expect(placement.partIds['team_hair'], copy.parts[1].id);

    final work = NiaproData(
      project: Project(
        id: 'w',
        name: 'w',
        fps: 12,
        durationSeconds: 1,
        backgroundColor: 0xFFFFFFFF,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        totalWorkSeconds: 0,
        enabledAutofillPresetIds: const ['team', 'p1'],
      ),
      scenes: [
        Scene(
          id: 'Scene0001',
          index: 0,
          frames: [
            Frame(
              index: 0,
              layers: [
                Layer(
                  id: 'L1',
                  name: 'line',
                  type: LayerType.autoFillLineart,
                  partId: 'team_skin',
                ),
                Layer(
                  id: 'L2',
                  name: 'paper',
                  type: LayerType.autoFillLineart,
                  partId: 'p1_hair_base',
                ),
              ],
            ),
          ],
        ),
      ],
      tileData: const {},
    );
    final placed = withPlacedAutofillPresets(work, placement);
    final layers = placed.scenes.single.frames.single.layers;
    expect(layers[0].partId, copy.parts[0].id, reason: '前からある設定を指さない');
    expect(layers[1].partId, 'p1_hair_base');
    expect(placed.project.enabledAutofillPresetIds, [copyId, 'p1']);
  });

  test(
    'without a choice a different setting is added, never overwritten',
    () async {
      final service = await _device(extra: [_team()]);
      final placement = await service.placeShared([
        _team(skin: 0xFF445566),
      ], asNew: _copyOf);
      expect(placement.updated, isEmpty);
      expect(placement.added.single, isNot('team'));
      expect(_here(service, 'team').sameSharedContent(_team()), isTrue);
    },
  );

  test('received part IDs another setting here uses get new IDs', () async {
    final service = await _device(
      extra: [
        const AutofillPreset(
          id: 'other',
          name: 'ほか',
          parts: [AutofillPart(id: 'team_skin', name: '肌', color: 1)],
        ),
      ],
    );
    final placement = await service.placeShared([_team()], asNew: _copyOf);
    final skin = _here(service, 'team').parts.first.id;
    expect(skin, isNot('team_skin'));
    expect(placement.partIds, {'team_skin': skin});
    expect(service.findPart('team_skin')?.color, 1, reason: 'ほかの設定のパーツはそのまま');
  });

  test(
    'the same ID twice in one import adds the second as a new setting',
    () async {
      final service = await _device();
      final placement = await service.placeShared([
        _team(),
        _team(skin: 0xFF000001),
      ], asNew: _copyOf);
      expect(placement.added.length, 2);
      expect(placement.presetIds['team'], 'team');
      expect(placement.partIds, isEmpty, reason: 'レイヤーは1つ目の設定のパーツを使う');
    },
  );

  test('the presets a work uses', () async {
    final service = await _device(extra: [_team()]);
    final project = Project(
      id: 'w',
      name: 'w',
      fps: 12,
      durationSeconds: 1,
      backgroundColor: 0xFFFFFFFF,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      totalWorkSeconds: 0,
    );
    final scenes = [
      Scene(
        id: 'Scene0001',
        index: 0,
        frames: [
          Frame(
            index: 0,
            layers: [
              Layer(
                id: 'L1',
                name: 'line',
                type: LayerType.autoFillLineart,
                partId: 'team_hair',
              ),
            ],
          ),
        ],
      ),
    ];
    expect(
      [for (final p in service.presetsUsedBy(project, scenes)) p.id],
      ['team'],
    );
    expect(
      [
        for (final p in service.presetsUsedBy(
          project.copyWith(enabledAutofillPresetIds: ['p2']),
          const [],
        ))
          p.id,
      ],
      ['p2'],
    );
    expect(service.presetsUsedBy(project, const []), isEmpty);
  });
}
