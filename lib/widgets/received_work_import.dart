import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../engine/niapro_serializer.dart';
import '../l10n/app_localizations.dart';
import '../services/autofill_preset_service.dart';
import '../services/font_service.dart';
import '../services/project_service.dart';
import '../utils/file_failure_reason.dart';
import 'autofill_share_import.dart';

/// ほかのアプリから受け取った作品（.niashare）を、確かめてから「共有」の
/// 受け取った作品として取り込む（ホームが、OSから共有ファイルを開いたときに
/// 呼ぶ）。
///
/// 作品に自動塗り設定が入っていれば、作品より先にこの端末へ入れる
/// （[placeReceivedAutofillPresets]：中身の違う同じ設定は「上書きして更新」か
/// 「別の設定として追加」かを聞き、取り消したら作品も取り込まない）。
/// 取り込む作品のレイヤーは、入れた先の設定・パーツを使う
/// （[withPlacedAutofillPresets]）。同梱フォントの登録と不足フォントの
/// 知らせは今までどおり。取り込めたらtrue（取り消した・失敗したらfalse）。
Future<bool> importReceivedWork(BuildContext context, NiaproData data) async {
  final l10n = AppLocalizations.of(context)!;
  final proceed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.homeShareFileDialogTitle),
      content: Text(l10n.homeShareFileDialogContent),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l10n.commonSave),
        ),
      ],
    ),
  );
  if (proceed != true || !context.mounted) return false;
  final projectService = context.read<ProjectService>();
  final fontService = context.read<FontService>();
  final messenger = ScaffoldMessenger.of(context);
  try {
    var work = data;
    AutofillPresetPlacement? placement;
    if (data.autofillPresets.isNotEmpty &&
        context.read<AutofillPresetService?>() != null) {
      placement = await placeReceivedAutofillPresets(
        context,
        data.autofillPresets,
        workScenes: data.scenes,
      );
      // 取り消した：設定も作品も変えない。
      if (placement == null) return false;
      work = withPlacedAutofillPresets(data, placement);
    }
    // 設定を入れた後は、画面が無くなっていても作品まで取り込む（設定だけが
    // 入って作品が無い、にしない）。
    final project = await projectService.importSharedProject(work);
    // 同梱フォント（「フォントを含める」選択時）を取り込み登録する。
    final bundledFonts = NiaproSerializer.bundledFonts(data);
    for (final font in bundledFonts) {
      await fontService.importBundledFont(
        id: font.id,
        displayName: font.displayName,
        fileName: font.fileName,
        bytes: font.bytes,
        licenseNotice: font.licenseNotice,
      );
    }
    // 不足フォント検出（「不足フォントがあります。○○」を表示）：
    // プロジェクトが使用するユーザー追加フォントのうち、同梱もされておらず
    // 端末側にも存在しないものを警告する。
    if (!context.mounted) return true;
    final usedFamilies = projectService.usedFontFamiliesOf(project.id);
    final installedFamilies = fontService.fonts
        .map(fontService.familyNameOf)
        .toSet();
    final missing = usedFamilies.where(
      (f) => f.startsWith('UserFont_') && !installedFamilies.contains(f),
    );
    final presetsChanged =
        placement != null &&
        (placement.added.isNotEmpty || placement.updated.isNotEmpty);
    // 不足フォントは取り込んだ知らせに続けて書く（新しい知らせは出ている
    // 知らせとすぐ入れ替わるので、2つに分けると不足フォントの知らせが
    // 見えない）。
    final lines = [
      presetsChanged
          ? l10n.homeSharedImportedWithAutofillSnackbar
          : l10n.homeSharedImportedSnackbar,
    ];
    if (missing.isNotEmpty) {
      final sharedFontNames = NiaproSerializer.fontNames(data.fontsManifest);
      final names = missing
          .map((family) {
            final id = family.replaceFirst('UserFont_', '');
            return sharedFontNames[id] ?? id;
          })
          .join(l10n.commonListSeparator);
      lines.add(l10n.homeMissingFontsSnackbar(names));
    }
    messenger.showSnackBar(SnackBar(content: Text(lines.join('\n'))));
    return true;
  } catch (e) {
    if (!context.mounted) return false;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          l10n.homeSharedImportFailedSnackbar(fileFailureReason(l10n, e)),
        ),
      ),
    );
    return false;
  }
}
