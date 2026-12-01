import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/signal_colors.dart';
import '../engine/niapro_serializer.dart';
import '../l10n/app_localizations.dart';
import '../l10n/autofill_names.dart';
import '../models/autofill_preset.dart';
import '../models/layer.dart';
import '../models/scene.dart';
import '../services/autofill_preset_service.dart';
import '../services/project_service.dart';
import '../utils/duplicate_name.dart';
import 'keep_together_text.dart';
import 'typing_dialog_inset.dart';

/// この端末の作品（ゴミ箱の作品も）のレイヤーが割り当てているパーツのID。
/// 受け取った自動塗り設定で上書きするとき、受け取った設定に無くても残す
/// パーツ（[AutofillPresetService.overwritten]）。
Set<String> autofillPartIdsOnDevice(ProjectService? projects) {
  if (projects == null) return {};
  return {
    for (final project in [...projects.projects, ...projects.trash])
      ...AutofillPresetService.partIdsIn(projects.scenesOf(project.id)),
  };
}

/// 受け取った自動塗り設定（.niashareに入れた設定・.niafill）をこの端末へ
/// 入れる（[AutofillPresetService.placeShared]）。
///
/// 同じIDの設定がこの端末にあって中身が違うものは、入れる前に1つずつ
/// 「上書きして更新」か「別の設定として追加」かを聞く。どれかで取り消したら
/// 何も変えずにnullを返す（作品も受け取らない）。中身が同じ設定は聞かずに
/// この端末の設定を使い、この端末に無い設定はIDのまま足す。
///
/// [workScenes]は一緒に受け取った作品のシーン（.niafillでは空）。その作品の
/// レイヤーが使うパーツも、上書きのとき残すパーツに数える。上書きで中身が
/// 変わったパーツは、この端末の作品の自動塗りレイヤーに更新マークを付ける
/// （作品を受け取る前に付けるので、受け取った作品の塗りには付かない）。
Future<AutofillPresetPlacement?> placeReceivedAutofillPresets(
  BuildContext context,
  List<AutofillPreset> received, {
  List<Scene> workScenes = const [],
}) async {
  final presets = context.read<AutofillPresetService>();
  final projects = context.read<ProjectService?>();
  final l10n = AppLocalizations.of(context)!;
  final inUse = {
    ...autofillPartIdsOnDevice(projects),
    ...AutofillPresetService.partIdsIn(workScenes),
  };
  final choices = <String, AutofillConflictChoice>{};
  for (final conflict in presets.sharedConflicts(
    received,
    partIdsInUse: inUse,
  )) {
    if (!context.mounted) return null;
    final choice = await showAutofillConflictDialog(
      context,
      name: conflict.received.displayName(l10n),
      withWork: workScenes.isNotEmpty,
    );
    if (choice == null) return null;
    choices[conflict.received.id] = choice;
  }
  final taken = {
    for (final preset in presets.presets) ...[
      preset.name,
      preset.displayName(l10n),
    ],
  };
  final placement = await presets.placeShared(
    received,
    choices: choices,
    partIdsInUse: inUse,
    asNew: (preset) {
      final name = uniqueNumberedName(preset.displayName(l10n), taken);
      taken.add(name);
      return preset
          .withShownNames(l10n)
          .copyWith(name: name, nameCustomized: true);
    },
  );
  for (final partId in placement.changedPartIds) {
    projects?.markAutofillUpdateForPartId(partId);
  }
  return placement;
}

/// [data]のレイヤーのパーツと、プロジェクトで使う設定の絞り込み
/// （`enabledAutofillPresetIds`）を、[placement]が受け取った設定を入れた先
/// （この端末の設定・パーツ）へ付け替えた作品。「別の設定として追加」を
/// 選んだ設定は新しいIDなので、受け取った作品はこの端末の前からある設定
/// ではなく、足した設定を使う。変えるところが無ければ[data]のまま。
NiaproData withPlacedAutofillPresets(
  NiaproData data,
  AutofillPresetPlacement placement,
) {
  var changed = false;
  Layer placed(Layer layer) {
    final partId = placement.partIds[layer.partId];
    if (partId == null) return layer;
    changed = true;
    return layer.copyWith(partId: partId);
  }

  final scenes = [
    for (final scene in data.scenes)
      scene.copyWith(
        frames: [
          for (final frame in scene.frames)
            frame.copyWith(layers: [for (final l in frame.layers) placed(l)]),
        ],
      ),
  ];
  final enabled = data.project.enabledAutofillPresetIds;
  final enabledHere = enabled == null
      ? null
      : <String>{
          for (final id in enabled) placement.presetIds[id] ?? id,
        }.toList();
  if (enabled != null && enabledHere!.join('\n') != enabled.join('\n')) {
    changed = true;
  }
  if (!changed) return data;
  return data.copyWith(
    project: data.project.copyWith(enabledAutofillPresetIds: enabledHere),
    scenes: scenes,
  );
}

/// 受け取った自動塗り設定「[name]」と同じIDの設定がこの端末にあり、中身が
/// 違うときに、どうするかを聞く。取り消すとnull。[withWork]は作品と一緒に
/// 受け取ったとき（「別の設定として追加」で、受け取った作品のレイヤーが
/// 足した設定を使うことも伝える）。
Future<AutofillConflictChoice?> showAutofillConflictDialog(
  BuildContext context, {
  required String name,
  bool withWork = false,
}) {
  final l10n = AppLocalizations.of(context)!;
  return showDialog<AutofillConflictChoice>(
    context: context,
    // 外側を押しただけで受け取りをやめない（取り消しは「キャンセル」）。
    barrierDismissible: false,
    builder: (ctx) {
      final heading = Theme.of(ctx).textTheme.titleSmall;
      return AlertDialog(
        key: const Key('autofillShareConflictDialog'),
        insetPadding: dialogInsetPadding(ctx),
        scrollable: true,
        // 3つのボタンが1行に入らず縦に並ぶときも、ボタンどうしを離す。
        actionsOverflowButtonSpacing: 8,
        title: Text(l10n.autofillShareConflictTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            messageText(l10n.autofillShareConflictBody(name)),
            const SizedBox(height: 16),
            Text(l10n.autofillShareConflictOverwrite, style: heading),
            const SizedBox(height: 4),
            messageText(l10n.autofillShareConflictOverwriteHint),
            const SizedBox(height: 12),
            Text(l10n.autofillShareConflictAddNew, style: heading),
            const SizedBox(height: 4),
            messageText(l10n.autofillShareConflictAddNewHint),
            if (withWork) ...[
              const SizedBox(height: 4),
              messageText(l10n.autofillShareConflictAddNewWorkHint),
            ],
          ],
        ),
        actions: [
          TextButton(
            key: const Key('autofillShareConflictCancel'),
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          OutlinedButton(
            key: const Key('autofillShareAddNew'),
            onPressed: () =>
                Navigator.pop(ctx, AutofillConflictChoice.addAsNew),
            child: Text(l10n.autofillShareConflictAddNew),
          ),
          FilledButton(
            key: const Key('autofillShareOverwrite'),
            style: warningFilledButtonStyle(ctx),
            onPressed: () =>
                Navigator.pop(ctx, AutofillConflictChoice.overwrite),
            child: Text(l10n.autofillShareConflictOverwrite),
          ),
        ],
      );
    },
  );
}
