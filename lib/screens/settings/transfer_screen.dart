import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
// MaterialTypeはflutter/material.dart（Material widgetの描画種別）と
// models/material_asset.dart（画像/動画/音声の素材種別）の双方に同名の型が
// 存在するため、こちらでは使わないflutter側をhideして曖昧さを解消する。
import 'package:flutter/material.dart' hide MaterialType;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../engine/archive_security.dart';
import '../../engine/niapro_serializer.dart';
import '../../engine/niatra_asset_bundle.dart';
import '../../engine/niatra_serializer.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/community_plaza_labels.dart';
import '../../models/material_asset.dart' show MaterialType;
import '../../services/autofill_preset_service.dart';
import '../../services/brush_service.dart';
import '../../services/custom_automation_service.dart';
import '../../services/export_share_service.dart';
import '../../services/filter_service.dart';
import '../../services/first_use_tooltip_service.dart';
import '../../services/font_service.dart';
import '../../services/material_service.dart';
import '../../services/palette_service.dart';
import '../../services/pixel_art_palette_service.dart';
import '../../services/project_service.dart';
import '../../services/quick_tool_service.dart';
import '../../services/settings_service.dart';
import '../../services/community_service.dart';
import '../../services/shortcut_service.dart';
import '../../services/stamp_service.dart';
import '../../services/theme_service.dart';
import '../../services/tone_service.dart';
import '../../services/watermark_service.dart';
import '../../services/workspace_preset_service.dart';
import '../../utils/app_error_reporter.dart';
import '../../utils/transfer_merge.dart';
import '../../widgets/bottom_action_bar.dart';
import '../../widgets/export_share_feedback.dart';
import '../../widgets/first_that_fits.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/responsive.dart';
import '../../widgets/help_button.dart';
import '../../widgets/projects_load_failure_notice.dart';
import '../home/widgets/project_list_widget.dart' show buildFontShareBundle;
import 'shortcut_settings_screen.dart' show shortcutDisplayLabel;

class TransferScreen extends StatefulWidget {
  const TransferScreen({super.key});

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  // キー自体はNiatraSerializer.export()/applyTo()が内部で
  // selectedItems['設定']等と直接照合するための固定識別子であり、
  // UI表示用の文字列ではないため翻訳しない（表示ラベルは_itemLabel()で
  // 別途ローカライズする）。
  final Map<String, bool> _items = {
    '設定': true,
    '端末保存データ': true,
    '素材': true,
    'ブラシ': true,
    'プリセット': true,
    'UIテーマ': true,
    'パレット': true,
  };
  // 制作中プロジェクトは他項目と異なりデフォルトOFF・プロジェクトごとに
  // 個別選択できる別枠のチェックボックス群として扱う（他カテゴリは
  // ON/OFFひとつのみだが、プロジェクトは複数存在し得るため）。
  final Set<String> _selectedProjectIds = {};
  bool _isBusy = false;
  // 読み込みの途中か（待ちの印を、押した「読み込み」に出す。以前は書き出しの
  // ボタンに出た）。
  bool _importing = false;

  static const Widget _busyMark = SizedBox(
    width: 16,
    height: 16,
    child: CircularProgressIndicator(strokeWidth: 2),
  );

  String _itemLabel(AppLocalizations l10n, String key) => switch (key) {
    '設定' => l10n.transferItemSettings,
    '端末保存データ' => CommunityPlazaLabels.of(context).localData,
    '素材' => l10n.transferItemMaterials,
    'ブラシ' => l10n.transferItemBrush,
    'プリセット' => l10n.transferItemPresets,
    'UIテーマ' => l10n.transferItemTheme,
    'パレット' => l10n.transferItemPalette,
    _ => key,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final projectService = context.watch<ProjectService>();
    final projects = projectService.projects;
    final projectIds = {for (final project in projects) project.id};
    final selectedProjectIds = _selectedProjectIds.intersection(projectIds);
    final folderNames = {
      for (final folder in projectService.folders) folder.id: folder.name,
    };
    final lastSaved = DateFormat.yMMMd(l10n.localeName).add_jms();
    void selectAll() => setState(() {
      _items.updateAll((_, _) => true);
      _selectedProjectIds.addAll(projectIds);
    });
    void deselectAll() => setState(() {
      _items.updateAll((_, _) => false);
      _selectedProjectIds.clear();
    });

    final instruction = messageText(
      l10n.transferInstructionHint,
      style: TextStyle(
        fontSize: 13,
        height: 1.45,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
    // 音声モデルの注意は「全選択・全解除」の段の下に置く。説明と一緒に
    // 段の文にしていた頃は、文字2倍で注意が長く折り返し、段が画面の
    // 下の方へ押し下げられて、浮かぶ知らせ（読み込みの失敗等）の下に
    // 入って押せなかった。
    final voiceModelNote = Text(
      switch (Localizations.localeOf(context).languageCode) {
        'ja' =>
          '音声読み上げのボイスモデル・元音源は、この引き継ぎファイルには含まれません。設定の「音声読み上げ」から、ボイスモデル（.niavoice）を個別に共有・読み込みしてください。元音源はボイスモデルとは別に保存できます。',
        'es' =>
          'Los modelos de voz y sus audios originales no se incluyen en este archivo de transferencia. Compártelos o impórtalos por separado como .niavoice desde Ajustes > Lectura en voz alta. El audio original se guarda por separado del modelo.',
        'fr' =>
          'Les modèles vocaux et leurs fichiers audio originaux ne sont pas inclus dans ce fichier de transfert. Partagez-les ou importez-les séparément au format .niavoice depuis Paramètres > Lecture vocale. Les originaux peuvent être enregistrés séparément du modèle.',
        'ko' =>
          '음성 읽기 모델과 원본 오디오는 이 전송 파일에 포함되지 않습니다. 설정 > 음성 읽기에서 .niavoice 파일로 별도 공유하거나 가져오세요. 원본 오디오는 모델과 별도로 저장할 수 있습니다.',
        'zh' =>
          '此迁移文件不包含语音朗读模型及其原始音频。请在设置 > 语音朗读中单独分享或导入 .niavoice 文件。原始音频可与模型分开保存。',
        _ =>
          'Voice narration models and original audio are not included in this transfer file. Share or import .niavoice files separately from Settings > Voice narration. Original audio can be saved separately from the model.',
      },
      style: TextStyle(
        fontSize: 13,
        height: 1.45,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
    final selection = FirstThatFits(
      children: [
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed: _isBusy ? null : selectAll,
              child: Text(l10n.homeSelectionAllSelect),
            ),
            TextButton(
              onPressed: _isBusy ? null : deselectAll,
              child: Text(l10n.homeSelectionAllDeselect),
            ),
          ],
        ),
        Wrap(
          spacing: 4,
          children: [
            IconButton(
              tooltip: l10n.homeSelectionAllSelect,
              onPressed: _isBusy ? null : selectAll,
              icon: const Icon(Icons.select_all),
            ),
            IconButton(
              tooltip: l10n.homeSelectionAllDeselect,
              onPressed: _isBusy ? null : deselectAll,
              icon: const Icon(Icons.deselect),
            ),
          ],
        ),
      ],
    );
    // 書き出す項目と作品は、それぞれ1枚の面に行として並べる（行ごとに影の
    // ついたカードを浮かせない）。作品の説明は作品の面の下。
    final dataSections = <Widget>[
      GroupedSheet(
        children: [
          for (final key in _items.keys)
            CheckboxListTile(
              // 日本語の語・韓国語の語は途中で折らない（「ドッ / ト絵専用」）。
              title: keepTogetherWords(
                _itemLabel(l10n, key),
                keep: const [],
                japaneseWords:
                    Localizations.localeOf(context).languageCode == 'ja',
              ),
              value: _items[key],
              // 書き出し・読み込みの間は選び直せない（作品の
              // 選択と同じ。途中で変えた項目が今の処理に
              // 入ったか分からなくなる）。
              onChanged: _isBusy
                  ? null
                  : (v) => setState(() => _items[key] = v!),
            ),
        ],
      ),
      const SizedBox(height: 24),
      // 保存先を読めなかったときは知らせて読み直せるようにし、
      // 「プロジェクトがありません。」とは言わない（引き継げる
      // 作品が無いように見える）。
      Consumer<ProjectService>(
        builder: (context, projectService, _) =>
            projectService.projectsLoadFailed
            ? Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ProjectsLoadFailureNotice(
                  key: const Key('transferProjectsLoadFailed'),
                  onRetry: projectService.retryLoadProjects,
                ),
              )
            : const SizedBox.shrink(),
      ),
      Consumer<ProjectService>(
        builder: (context, projectService, _) {
          if (projects.isEmpty && projectService.projectsLoadFailed) {
            return const SizedBox.shrink();
          }
          return GroupedSheet(
            title: l10n.transferProjectsSectionTitle,
            footer: l10n.transferProjectsHint,
            children: [
              if (projects.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.transferProjectsEmpty,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              for (final p in projects)
                CheckboxListTile(
                  key: ValueKey('transfer-project-${p.id}'),
                  title: Text(p.name),
                  subtitle: Text(
                    [
                      ?folderNames[p.folderId],
                      lastSaved.format(p.updatedAt.toLocal()),
                    ].join(' · '),
                  ),
                  value: selectedProjectIds.contains(p.id),
                  onChanged: _isBusy
                      ? null
                      : (v) => setState(() {
                          if (v == true) {
                            _selectedProjectIds.add(p.id);
                          } else {
                            _selectedProjectIds.remove(p.id);
                          }
                        }),
                ),
            ],
          );
        },
      ),
    ];

    return Scaffold(
      // topicはヘルプ画面側の項目タイトル（日本語固定の内部検索キー）と
      // 一致させる必要があるため翻訳しない。
      appBar: AppBar(
        // 画面名は入らなければ出さない（省略記号で切らない、ほかの画面と同じ）。
        title: FitOrHideTitle(l10n.transferScreenTitle),
        actions: const [HelpButton(topic: '引き継ぎ（.niatra）')],
      ),
      // ボタンの段は本文ではなく画面の下の段（bottomNavigationBar）に置く。
      // 本文の列の最後に置いていた頃は、浮かぶ知らせ（読み込みの結果等）が
      // 段の上に重なり、出ている間「書き出し」等を押せなかった。Scaffoldは
      // 知らせをこの段の上へ浮かべる。
      bottomNavigationBar: BottomActionBar(
        child: Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              onPressed: _isBusy ? null : _import,
              icon: _importing ? _busyMark : const Icon(Icons.file_download),
              label: Text(l10n.transferImport),
            ),
            FilledButton.icon(
              onPressed:
                  (!_isBusy &&
                      (_items.values.any((v) => v) ||
                          selectedProjectIds.isNotEmpty))
                  ? _export
                  : null,
              icon: _isBusy && !_importing
                  ? _busyMark
                  : const Icon(Icons.file_upload),
              label: Text(l10n.transferExport),
            ),
          ],
        ),
      ),
      body: desktopCentered(
        context,
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide =
                constraints.maxWidth >= 560 && constraints.maxHeight < 360;
            if (sideBySide) {
              return Row(
                children: [
                  Expanded(
                    child: ListView(
                      primary: false,
                      padding: const EdgeInsets.fromLTRB(16, 12, 12, 16),
                      children: [
                        selection,
                        const SizedBox(height: 8),
                        instruction,
                        const SizedBox(height: 8),
                        voiceModelNote,
                      ],
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    flex: 2,
                    child: ListView(
                      primary: false,
                      padding: const EdgeInsets.fromLTRB(12, 16, 16, 16),
                      children: dataSections,
                    ),
                  ),
                ],
              );
            }
            // 説明と「全選択・全解除」を1行目に並べ（入らなければ説明の下）、
            // その下に面を置く。説明は面の中の行の文字と同じ位置から。
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
                  child: ActionBesideOrBelow(
                    gap: 8,
                    spacing: 4,
                    text: instruction,
                    action: selection,
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
                  child: voiceModelNote,
                ),
                const SizedBox(height: 8),
                ...dataSections,
              ],
            );
          },
        ),
      ),
    );
  }

  /// 選択されたプロジェクトごとに.niashare（素材・フォント同梱のフルバンドル）
  /// バイト列を生成する。個々のプロジェクトで素材/フォント同梱の要否を都度
  /// 選択させると煩雑になり「同梱を忘れて壊れた引き継ぎ」を招きやすいため、
  /// _createNiashare()（プロジェクト詳細画面の共有）と異なりダイアログは出さず
  /// 常にフルバンドル（全素材種別＋使用中フォント）で書き出す。
  /// 生成した.niashareは一時ファイルとしてしか使わないため、バイト列を
  /// 読み終えたら都度削除する。
  Future<Map<String, Uint8List>> _buildProjectFiles(
    ProjectService projectService,
  ) async {
    if (_selectedProjectIds.isEmpty) return const {};
    final materialService = context.read<MaterialService>();
    final fontService = context.read<FontService>();
    final files = <String, Uint8List>{};
    final currentIds = {
      for (final project in projectService.projects) project.id,
    };
    final temporary = await (await getTemporaryDirectory()).createTemp(
      'niarim-transfer-',
    );
    try {
      for (final id in _selectedProjectIds.intersection(currentIds)) {
        final project = projectService.projects
            .where((p) => p.id == id)
            .firstOrNull;
        if (project == null) continue;
        final scenes = projectService.scenesOf(id);
        final tileManager = projectService.tileManagerOf(id);
        final bundle = await materialService.buildShareBundle(
          id,
          MaterialType.values.toSet(),
        );
        final fontBundle = await buildFontShareBundle(
          projectService,
          fontService,
          id,
          forSharing: false,
        );
        final file = await NiaproSerializer.saveShare(
          project: project,
          scenes: scenes,
          tileManager: tileManager,
          outputDir: temporary.path,
          materialFiles: bundle.files.isEmpty ? null : bundle.files,
          materialsManifest: bundle.manifest,
          fontFiles: fontBundle.files.isEmpty ? null : fontBundle.files,
          fontsManifest: fontBundle.manifest,
        );
        try {
          files['$id.niashare'] = await file.readAsBytes();
        } finally {
          if (await file.exists()) await file.delete();
        }
      }
    } finally {
      try {
        await temporary.delete(recursive: true);
      } on FileSystemException catch (error, stackTrace) {
        AppErrorReporter.record(error, stackTrace);
      }
    }
    return files;
  }

  /// .niatraを作ってから共有する。作るのに失敗したことと、共有できない端末・
  /// 共有の失敗は別のことなので、別の文で知らせる。
  Future<void> _export() async {
    // ボタンが押せない見た目になる前（同じフレーム）の二度目は始めない。
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final Uint8List bytes;
      try {
        final projectService = context.read<ProjectService>();
        final brushService = context.read<BrushService>();
        final toneService = context.read<ToneService>();
        final stampService = context.read<StampService>();
        final watermarkService = context.read<WatermarkService>();
        final projectFiles = await _buildProjectFiles(projectService);
        if (!mounted) return;
        // まず既存Serializerで設定・プリセット・プロジェクト等を生成し、そのZIPへ
        // カスタムブラシ／トーン／スタンプ画像本体と完全なモデルJSONを追加する。
        // これにより別端末でも元端末の絶対ファイルパスに依存しない。
        final rawBytes = await NiatraSerializer.export(
          selectedItems: _items,
          settings: context.read<SettingsService>(),
          brush: brushService,
          tone: toneService,
          stamp: stampService,
          autofillPresets: context.read<AutofillPresetService>(),
          theme: context.read<ThemeService>(),
          palette: context.read<PaletteService>(),
          pixelArtPalette: context.read<PixelArtPaletteService>(),
          projectFiles: projectFiles,
        );
        bytes = await NiatraAssetBundle.enrichExport(
          rawBytes,
          selectedItems: _items,
          brush: brushService,
          tone: toneService,
          stamp: stampService,
          watermarks: watermarkService,
        );
      } catch (error, stack) {
        AppErrorReporter.record(error, stack);
        if (!mounted) return;
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.transferExportFileFailed)));
        return;
      }
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      final fileName = 'niarim_${DateTime.now().millisecondsSinceEpoch}.niatra';
      final result = await shareFilesWithNotice(
        context,
        [
          XFile.fromData(
            bytes,
            name: fileName,
            mimeType: 'application/octet-stream',
          ),
        ],
        key: 'niatra',
        // バイト列から作るファイルは、Web以外では`name`が使われず
        // 「（ランダムな名前）.bin」になる。読み込みは.niatraだけを受け付ける
        // ので、渡すファイルの名前をここで決める。
        fileNameOverrides: [fileName],
      );
      // 共有できなかったときは上の呼び出しが知らせている。共有シートを
      // 閉じただけのときは、渡していないので「書き出しました」と言わない。
      if (result == null ||
          result.status == ShareResultStatus.dismissed ||
          !mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.transferExportSuccessSnackbar)),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _import() async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _importing = true;
    });
    var currentStep = -1;
    late List<String> steps;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['niatra'],
        withData: kIsWeb,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      final picked = result.files.first;
      ArchiveSecurity.validateFileSize(
        picked.size,
        limits: ArchiveLimits.receivedWork,
      );
      if (picked.path == null && picked.bytes == null) return;
      final data = picked.bytes != null
          ? NiatraSerializer.loadFromBytes(picked.bytes!)
          : await NiatraSerializer.load(picked.path!);
      if (!mounted) return;
      NiatraSerializer.validateMetadata(data);
      NiatraSerializer.validateProjects(data);
      await NiatraAssetBundle.validateEmbeddedImages(data);
      if (!mounted) return;

      final brushService = context.read<BrushService>();
      final toneService = context.read<ToneService>();
      final stampService = context.read<StampService>();
      // この端末の項目を残して足す複製の名前（「名前 (コピー)」）の言語。
      final copyLanguage = AppLocalizations.of(context)!;
      steps = [
        copyLanguage.transferItemMaterials,
        copyLanguage.transferImportStepSettings,
        copyLanguage.transferImportStepDeviceData,
        copyLanguage.transferImportStepProjects,
      ];
      // 足した複製の名前（読み込みの後に知らせる）。
      final report = TransferImportReport();
      // 新形式のカスタム画像を先にアプリ領域へ展開する。処理済みカテゴリは
      // data.rawから除かれるため、その後のapplyTo()で二重追加されない。
      // どちらも一覧の項目はIDで突き合わせ、この端末の内容を残す（同じIDで
      // 中身が違えば受け取った方を複製として足す）ので、同じファイルを
      // 読み直しても増えない。
      currentStep = 0;
      await NiatraAssetBundle.restoreEmbeddedAssets(
        data,
        brush: brushService,
        tone: toneService,
        stamp: stampService,
        autofillPresets: context.read<AutofillPresetService>(),
        l10n: copyLanguage,
        report: report,
      );
      if (!mounted) return;
      currentStep = 1;
      await NiatraSerializer.applyTo(
        data,
        settings: context.read<SettingsService>(),
        brush: brushService,
        tone: toneService,
        stamp: stampService,
        autofillPresets: context.read<AutofillPresetService>(),
        theme: context.read<ThemeService>(),
        palette: context.read<PaletteService>(),
        pixelArtPalette: context.read<PixelArtPaletteService>(),
        l10n: copyLanguage,
        report: report,
      );
      if (!mounted) return;
      // 端末保存データは、上の項目が一覧と突き合わせて取り込む保存
      // （ブラシ・テーマ等）とこの端末の作品・ゴミ箱・フォルダ等の記録を
      // 書き換えない。利用者が作った物の一覧は、動いているサービスが
      // この端末の一覧へ足す。
      currentStep = 2;
      await NiatraSerializer.restoreLocalPreferences(
        data,
        lists: TransferredSavedLists(
          workspacePresets: context.read<WorkspacePresetService>(),
          customAutomations: context.read<CustomAutomationService>(),
          quickTools: context.read<QuickToolService>(),
          shortcuts: context.read<ShortcutService>(),
          settings: context.read<SettingsService>(),
          filters: context.read<FilterService>(),
          firstUseTooltips: context.read<FirstUseTooltipService>(),
          watermarks: context.read<WatermarkService>(),
        ),
        l10n: copyLanguage,
        report: report,
      );
      if (!mounted) return;
      await context.read<CommunityService>().reloadLocalContentFilters();
      if (!mounted) return;
      // ホームの一覧の並び順・絞り込みも読み込んだ値にする（開いている
      // 一覧にもすぐ当てる）。
      await context.read<SettingsService>().reloadHomeListFilters();
      if (!mounted) return;
      // プロジェクトの復元はファイルI/Oを伴う非同期処理のため、他項目の
      // 同期的なapplyTo()とは別にawaitする。同じ中身の作品は足さず、同じ
      // 名前の別の作品は複製の名前で足して知らせる。
      currentStep = 3;
      await NiatraSerializer.restoreProjects(
        data,
        context.read<ProjectService>(),
        l10n: copyLanguage,
        report: report,
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      // この端末と中身の違った項目があれば、どちらも残したことと、読み込んだ
      // 方に付けた名前を知らせる（名前の後ろの「(コピー)」だけでは、
      // どちらがもう1台の物か分からない）。
      final copies = report.addedCopies;
      // 同じキーをこの端末で別の操作に使っているので足さなかった、もう1台の
      // ショートカット（黙って捨てない）。
      final shortcuts = report.notAddedShortcuts;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          // 長い文なので、読み終えるまで出しておく（知らせは5秒以内）。
          duration: copies.isEmpty && shortcuts.isEmpty
              ? const Duration(seconds: 4)
              : const Duration(seconds: 5),
          content: Text(
            [
              copies.isEmpty
                  ? l10n.transferImportSuccessSnackbar
                  : l10n.transferImportAddedCopiesSnackbar(
                      copies.length,
                      copies.first,
                    ),
              if (shortcuts.isNotEmpty)
                l10n.transferImportShortcutsNotAddedSnackbar(
                  shortcuts.length,
                  shortcutDisplayLabel(
                    l10n,
                    shortcuts.first,
                    brushes: context.read<BrushService>().brushes,
                  ),
                  shortcuts.first.comboLabel,
                ),
            ].join('\n'),
          ),
        ),
      );
    } catch (error, stack) {
      AppErrorReporter.record(error, stack);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      if (currentStep < 0) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.transferImportFileFailed)));
      } else {
        await showDialog<void>(
          context: context,
          builder: (dialog) => AlertDialog(
            scrollable: true,
            title: Text(l10n.transferImport),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.transferImportInterrupted),
                if (currentStep > 0) ...[
                  const SizedBox(height: 12),
                  Text(l10n.transferImportCompletedSteps),
                  for (final step in steps.take(currentStep)) Text(step),
                ],
                const SizedBox(height: 12),
                Text(l10n.transferImportFailedStep),
                Text(steps[currentStep]),
                if (currentStep + 1 < steps.length) ...[
                  const SizedBox(height: 12),
                  Text(l10n.transferImportPendingSteps),
                  for (final step in steps.skip(currentStep + 1)) Text(step),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(l10n.commonClose),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _importing = false;
        });
      }
    }
  }
}
