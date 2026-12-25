import '../../config/signal_colors.dart';
import '../../services/app_directories.dart';
import '../../services/shared_asset_card_service.dart';

import 'package:niarim/services/theme_service.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/autofill_names.dart';
import '../../l10n/creative_preset_labels.dart';
import '../../models/autofill_gradient.dart';
import '../../models/autofill_preset.dart';
import '../../models/layer.dart' show LayerBlendMode, LayerType;
import '../../utils/blend_mode_label.dart';
import '../../utils/duplicate_name.dart';
import '../../utils/portable_file_name.dart';
import '../../services/autofill_preset_service.dart';
import '../../services/export_share_service.dart';
import '../../services/project_service.dart';
import '../../services/tone_service.dart';
import '../../widgets/autofill_share_import.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/confirm_delete.dart';
import '../../widgets/ad_banner_mock_widget.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/name_entry_dialog.dart';
import '../../widgets/typing_aware_shortcuts.dart';
import '../../widgets/export_share_feedback.dart';
import '../../widgets/first_that_fits.dart';
import '../../widgets/empty_state_placeholder.dart';
import '../../widgets/responsive.dart';
import '../../widgets/labeled_slider.dart';
import '../../widgets/help_button.dart';
import '../../widgets/image_eyedropper_dialog.dart';
import '../../widgets/info_icon_tooltip.dart';
import '../../widgets/square_image_crop_dialog.dart';
import '../../widgets/tone_preview_thumb.dart';
import '../canvas/widgets/color_picker_panel.dart';
import 'reference_image_panel.dart';
import '../../config/font_fallback.dart';
import '../../widgets/scrollable_sheet_body.dart';
import '../../config/accent_text_theme.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/typing_dialog_inset.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/menu_surface.dart';
import '../../widgets/menu_action_label.dart';
import '../../widgets/menu_card.dart';
import '../../utils/file_failure_reason.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/secondary_click_menu.dart';
import '../../widgets/fallback_back_button.dart';

/// [taken]と重ならない複製の名前を付け、[taken]に加える（まとめて複製する
/// ときに、同じ名前の複製を並べない）。
String _takeCopyName(AppLocalizations l10n, String name, Set<String> taken) {
  final copy = numberedCopyName(l10n, name, taken);
  taken.add(copy);
  return copy;
}

String? _partUsageWarning(BuildContext context, Iterable<AutofillPart> parts) {
  final ids = {for (final part in parts) part.id};
  if (ids.isEmpty) return null;
  final projects = context.read<ProjectService>();
  var projectCount = 0;
  var layerCount = 0;
  for (final project in projects.projects) {
    final matchingLayers = {
      for (final scene in projects.scenesOf(project.id))
        for (final frame in scene.frames)
          for (final layer in frame.layers)
            if (layer.type == LayerType.autoFillLineart &&
                ids.contains(layer.partId))
              (scene.id, layer.id),
    };
    if (matchingLayers.isEmpty) continue;
    projectCount++;
    layerCount += matchingLayers.length;
  }
  return layerCount == 0
      ? null
      : AppLocalizations.of(
          context,
        )!.autofillDeleteUsage(projectCount, layerCount);
}

class AutofillPresetScreen extends StatefulWidget {
  const AutofillPresetScreen({super.key});

  @override
  State<AutofillPresetScreen> createState() => _AutofillPresetScreenState();
}

class _AutofillPresetScreenState extends State<AutofillPresetScreen> {
  String _searchQuery = '';
  bool _isSearching = false;
  // お気に入りのみ絞り込み。プリセット単位のお気に入り登録・絞り込みに使う。
  bool _showFavoritesOnly = false;

  // 複数選択モード（他画面と同じく長押しでON、全選択／全解除ボタンあり）。
  bool _isSelectionMode = false;
  final Set<String> _selectedIds = {};
  // 「複製」で作られたコピーをこのセッション内のクリップボードにも
  // 保持しておき、「貼り付け」で選択なしにいつでも再度貼り付けられる
  // ようにする（アプリを離れると保持しない、画面内のみのUI状態）。
  final List<AutofillPreset> _presetClipboard = [];

  // context.watch()をgetter（_presets/_filtered）に入れ、それを
  // ListView.builderの各行のタップ用コールバック（onEdit/onDelete/onTap）
  // 内からも呼ぶと、タップした瞬間（build外）にcontext.watch()が評価されて
  // Providerのアサーション例外が発生し、プリセット詳細画面へ遷移できなく
  // なる。build()内でのみ一度取得し、以降はフィルタ処理を純粋な関数にして
  // コールバックへは確定済みの値（preset自体）だけを渡す。
  List<AutofillPreset> _filter(
    List<AutofillPreset> presets,
    AppLocalizations l10n,
  ) {
    var list = _searchQuery.isEmpty
        ? presets
        : presets
              .where(
                (p) => p
                    .displayName(l10n)
                    .toLowerCase()
                    .contains(_searchQuery.toLowerCase()),
              )
              .toList();
    if (_showFavoritesOnly) list = list.where((p) => p.isFavorite).toList();
    return list;
  }

  /// The row shown while choosing presets: select all, deselect all, the
  /// count and the actions on the chosen presets, on one line.
  ///
  /// Text is never shrunk. Where the row does not fit, select all / deselect
  /// all become icons (their names in the tooltip and screen-reader label),
  /// then the count becomes a short count with the full text as its tooltip,
  /// and as a last resort the row wraps onto a second line. Every action stays
  /// on screen.
  Widget _selectionBar(AppLocalizations l10n, List<AutofillPreset> filtered) {
    void selectAll() =>
        setState(() => _selectedIds.addAll(filtered.map((p) => p.id)));
    void deselectAll() => _endSelection();
    final textButtons = [
      TextButton(
        onPressed: selectAll,
        child: Text(l10n.homeSelectionAllSelect),
      ),
      TextButton(
        onPressed: deselectAll,
        child: Text(l10n.homeSelectionAllDeselect),
      ),
    ];
    final iconButtons = [
      IconButton(
        icon: const Icon(Icons.select_all),
        tooltip: l10n.homeSelectionAllSelect,
        onPressed: selectAll,
      ),
      IconButton(
        icon: const Icon(Icons.deselect),
        tooltip: l10n.homeSelectionAllDeselect,
        onPressed: deselectAll,
      ),
    ];
    final countText = l10n.homeSelectionCount(_selectedIds.length);
    final fullCount = Text(countText, maxLines: 1, softWrap: false);
    // The number alone, next to a check-box glyph; the full text is in the
    // tooltip (long press / hover) and read out by screen readers.
    final shortCount = Tooltip(
      message: countText,
      excludeFromSemantics: true,
      child: Semantics(
        label: countText,
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_box_outlined, size: 18),
            const SizedBox(width: 2),
            Text('${_selectedIds.length}', maxLines: 1, softWrap: false),
          ],
        ),
      ),
    );
    final actions = <Widget>[
      if (_selectedIds.isNotEmpty) ...[
        IconButton(
          icon: const Icon(Icons.content_copy),
          onPressed: () => _bulkDuplicate(filtered),
          tooltip: l10n.commonDuplicate,
        ),
        IconButton(
          icon: const Icon(Icons.content_paste),
          onPressed: _presetClipboard.isEmpty ? null : _bulkPaste,
          tooltip: l10n.commonPaste,
        ),
        IconButton(
          icon: Icon(Icons.ios_share),
          // 前の書き出しと共有が終わるまでは押せない。
          onPressed: ExportShareService.isRunning(_niafillExportKey)
              ? null
              : () => _bulkExport(filtered),
          tooltip: l10n.autofillPresetExportMenuItem,
        ),
        IconButton(
          icon: const Icon(Icons.image_outlined),
          onPressed: ExportShareService.isRunning(_niafillExportKey)
              ? null
              : () => _bulkExportCards(filtered),
          tooltip: l10n.shareCardExportMenu,
        ),
        IconButton(
          icon: const Icon(Icons.delete),
          onPressed: () => _bulkDelete(filtered),
          tooltip: l10n.commonDelete,
        ),
      ],
    ];
    Widget line(List<Widget> select, Widget count) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: select),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 件数は操作のアイコンどうし（24px）より離し、別のまとまりに
            // 見せる（すぐ後ろに置くと複製のアイコンに接して見えた）。前は
            // 全選択・全解除との間が行の残りで空くので、余白を足さない。
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 14),
              child: count,
            ),
            ...actions,
          ],
        ),
      ],
    );
    return FirstThatFits(
      children: [
        line(textButtons, fullCount),
        line(iconButtons, fullCount),
        line(iconButtons, shortCount),
        // Last resort: two lines, the count beside select / deselect (it may
        // wrap, never shrink) and the actions on the line below.
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                ...iconButtons,
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 8),
                    child: Text(countText, textAlign: TextAlign.end),
                  ),
                ),
              ],
            ),
            if (actions.isNotEmpty)
              Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
          ],
        ),
      ],
    );
  }

  /// The screen's own focus, so Esc reaches the screen while presets are
  /// chosen. It is not given to [TypingAwareShortcuts.screenFocus]: that
  /// takes focus back when a focused control is hidden, and the choosing
  /// bar's [FirstThatFits] moves focus to the same control in its new form
  /// when the width changes.
  final _screenFocus = FocusNode(debugLabel: 'autofillPresetScreen');

  /// Gives the screen keyboard focus when no control inside it has it (a
  /// long press with a finger or the mouse, the search field closed).
  void _holdKeys() {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == _screenFocus ||
        (primary?.ancestors.contains(_screenFocus) ?? false)) {
      return;
    }
    _screenFocus.requestFocus();
  }

  /// Stops choosing presets (the same as deselect all).
  void _endSelection() => setState(() {
    _selectedIds.clear();
    _isSelectionMode = false;
  });

  @override
  void dispose() {
    _screenFocus.dispose();
    super.dispose();
  }

  // While presets are chosen, the system back, the app bar's back and Esc
  // end choosing and stay on the screen, as on Home. Before, back left the
  // screen (and Esc did nothing) with the choosing bar still up.
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isSelectionMode,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _isSelectionMode) _endSelection();
    },
    child: TypingAwareShortcuts(
      bindings: {
        if (_isSelectionMode)
          const SingleActivator(
            LogicalKeyboardKey.escape,
            includeRepeats: false,
          ): _endSelection,
      },
      child: Focus(
        focusNode: _screenFocus,
        autofocus: true,
        child: _buildScreen(context),
      ),
    ),
  );

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    const gutter = 16.0;
    final filtered = _filter(
      context.watch<AutofillPresetService>().presets,
      l10n,
    );
    return Scaffold(
      appBar: AppBar(
        leading: const FallbackBackButton(fallbackPath: '/settings'),
        titleSpacing: desktopCenteredTitleSpacing(context),
        title: _isSearching
            ? TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: l10n.autofillPresetSearchHint,
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              )
            : FitOrHideTitle(l10n.autofillPresetScreenTitle),
        actions: [
          // 共有カード（画像）と.niafillを複数選んで一気に読み込める。
          IconButton(
            icon: const Icon(Icons.file_upload_outlined),
            tooltip: l10n.timelineEffectScatterImportCard,
            onPressed: _importPresets,
          ),
          const HelpButton(topic: '自動塗り'),
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            tooltip: _isSearching ? l10n.commonClose : l10n.commonSearch,
            onPressed: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) _searchQuery = '';
              });
              if (!_isSearching) _holdKeys();
            },
          ),
        ],
      ),
      body: desktopCentered(
        context,
        Column(
          children: [
            if (_isSelectionMode)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: _selectionBar(l10n, filtered),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 6, gutter, 2),
              child: Row(
                children: [
                  FilterChip(
                    label: Text(
                      l10n.homeFavoritesOnly,
                      style: localizedHeadingStyle(context, const TextStyle()),
                    ),
                    selected: _showFavoritesOnly,
                    onSelected: (v) => setState(() => _showFavoritesOnly = v),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? EmptyStatePlaceholder(
                      icon: Icons.palette_outlined,
                      title: _showFavoritesOnly
                          ? l10n.autofillPresetEmptyFavorites
                          : l10n.autofillPresetEmpty,
                      hint: l10n.autofillPresetEmptyHint,
                      clearFloatingButtons: true,
                    )
                  // 設定は1枚の面（GroupedSheetと同じメニューの背景色・細い線・
                  // 角16・影なし）に並べ、行の間は細い線で分ける（以前は設定
                  // ごとに浮かぶカードを8pxずつ空けて積んでいた）。行は今までどおり
                  // 見える分だけ作る。
                  : CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            gutter,
                            8,
                            gutter,
                            88,
                          ),
                          sliver: DecoratedSliver(
                            decoration: _presetSheetDecoration(context),
                            sliver: SliverList.separated(
                              itemCount: filtered.length,
                              // 線は面の右の端まで（ほかの面と同じ）。
                              separatorBuilder: (context, _) => const Divider(
                                height: 1,
                                thickness: 1,
                                indent: GroupedSheet.rowInset,
                              ),
                              itemBuilder: (context, index) {
                                final preset = filtered[index];
                                return _PresetCard(
                                  isFirst: index == 0,
                                  isLast: index == filtered.length - 1,
                                  preset: preset,
                                  isSelectionMode: _isSelectionMode,
                                  isSelected: _selectedIds.contains(preset.id),
                                  onToggleFavorite: () => context
                                      .read<AutofillPresetService>()
                                      .updatePreset(
                                        preset.copyWith(
                                          isFavorite: !preset.isFavorite,
                                        ),
                                      ),
                                  onEdit: () => _showEditDialog(preset),
                                  onDuplicate: () => _duplicate([preset]),
                                  onDelete: () => _confirmDelete(preset),
                                  onSetThumbnail: () =>
                                      _showThumbnailDialog(preset),
                                  onExport: () => _exportPresets([preset]),
                                  onExportCard: () =>
                                      SharedAssetCardService.exportSettings(
                                        context,
                                        kind: 'autofill',
                                        name: preset.displayName(l10n),
                                        settings: {
                                          ...preset.toJson(),
                                          'thumbnailPath':
                                              preset.thumbnailPath == null
                                              ? null
                                              : 'image',
                                        },
                                        sourceImagePath: preset.thumbnailPath,
                                      ),
                                  onLongPress: () {
                                    setState(() {
                                      _isSelectionMode = true;
                                      _selectedIds.add(preset.id);
                                    });
                                    _holdKeys();
                                  },
                                  onTap: () {
                                    if (_isSelectionMode) {
                                      setState(() {
                                        if (!_selectedIds.remove(preset.id)) {
                                          _selectedIds.add(preset.id);
                                        }
                                        if (_selectedIds.isEmpty) {
                                          _isSelectionMode = false;
                                        }
                                      });
                                    } else {
                                      _showPresetDetail(preset);
                                    }
                                  },
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: desktopCenteredFloatingAction(
        context,
        FloatingActionButton(
          tooltip: l10n.commonAdd,
          onPressed: _showAddOrImportChoice,
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  /// ＋ボタン：以前はタップで即座に新規作成ダイアログへ入っていたが、
  /// 「新規作成」か「読み込み」かを選べるボトムシートを挟む。
  void _showAddOrImportChoice() {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ScrollableSheetBody(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(l10n.autofillPresetNewDialogTitle),
              onTap: () {
                Navigator.pop(ctx);
                _showAddDialog();
              },
            ),
            ListTile(
              leading: const Icon(Icons.file_upload_outlined),
              title: Text(l10n.timelineEffectScatterImportCard),
              subtitle: const Text('.niafill'),
              onTap: () {
                Navigator.pop(ctx);
                _importPresets();
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 選択中のプリセットを複製する（一覧へ即座に追加し、いつでも再度
  /// 貼り付けられるようクリップボードにも保持する）。
  void _bulkDuplicate(List<AutofillPreset> filtered) => _duplicate([
    for (final p in filtered)
      if (_selectedIds.contains(p.id)) p,
  ]);

  /// Duplicates [selected] (from a preset's own menu too: there was no way
  /// to copy one setting without the selection mode, U43).
  void _duplicate(List<AutofillPreset> selected) {
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<AutofillPresetService>();
    // ブラシ・作品の複製・引き継ぎで足す複製と同じ形の名前（同じ名前が
    // あれば番号を付ける）。
    final taken = {
      for (final p in service.presets) ...[p.name, p.displayName(l10n)],
    };
    final copies = [
      for (final p in selected)
        _materializePresetNames(p, l10n).copyWithNewId(
          id: 'p_${DateTime.now().microsecondsSinceEpoch}_${p.id}',
          name: _takeCopyName(l10n, p.displayName(l10n), taken),
          isFavorite: false,
        ),
    ];
    for (final copy in copies) {
      service.addPreset(copy);
    }
    setState(() {
      _presetClipboard
        ..clear()
        ..addAll(copies);
      _selectedIds.clear();
      _isSelectionMode = false;
    });
  }

  // Duplicated and imported presets belong to the user. Keep the names
  // shown at creation even once they no longer carry the shipped IDs.
  AutofillPreset _materializePresetNames(
    AutofillPreset preset,
    AppLocalizations l10n,
  ) => preset.withShownNames(l10n);

  /// クリップボードの内容を新しいIDで貼り付ける（何度でも繰り返せる）。
  void _bulkPaste() {
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<AutofillPresetService>();
    final taken = {
      for (final p in service.presets) ...[p.name, p.displayName(l10n)],
    };
    for (final p in _presetClipboard) {
      service.addPreset(
        p.copyWithNewId(
          id: 'p_${DateTime.now().microsecondsSinceEpoch}_${p.id}',
          name: _takeCopyName(l10n, p.displayName(l10n), taken),
        ),
      );
    }
    setState(() {
      _selectedIds.clear();
      _isSelectionMode = false;
    });
  }

  /// 選択中のプリセットを一括削除する（お気に入り登録中のものは除外し、
  /// 1件でも除外があった場合はスナックバーで知らせる）。
  Future<void> _bulkDelete(List<AutofillPreset> filtered) async {
    final l10n = AppLocalizations.of(context)!;
    final selected = filtered
        .where((p) => _selectedIds.contains(p.id))
        .toList();
    final deletable = selected.where((p) => !p.isFavorite).toList();
    final usage = _partUsageWarning(
      context,
      deletable.expand((preset) => preset.parts),
    );
    final message = usage == null
        ? null
        : '${l10n.confirmDeleteGenericBody}\n\n$usage';
    if (!await confirmDelete(context, message: message)) return;
    if (!mounted) return;
    final projectService = context.read<ProjectService>();
    final service = context.read<AutofillPresetService>();
    for (final preset in deletable) {
      for (final part in preset.parts) {
        projectService.markAutofillUpdateForPartId(part.id);
      }
      service.removePreset(preset.id);
    }
    if (deletable.length < selected.length) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.commonFavoriteDeleteBlocked)));
    }
    setState(() {
      _selectedIds.clear();
      _isSelectionMode = false;
    });
  }

  /// 選択中のプリセットをまとめて.niafillファイルへ書き出し、1回の共有で
  /// まとめて渡す。
  Future<void> _bulkExport(List<AutofillPreset> filtered) async {
    final selected = filtered
        .where((p) => _selectedIds.contains(p.id))
        .toList();
    // 前の書き出しと共有がまだ終わっていなければ、選択もそのまま残す。
    if (!await _exportPresets(selected)) return;
    if (!mounted) return;
    setState(() {
      _selectedIds.clear();
      _isSelectionMode = false;
    });
  }

  /// [presets]をそれぞれ独立した.niafillファイルへ書き出し、1回の共有操作で
  /// まとめて渡す（プリセット単体の書き出しもこれを1件呼び出すだけで済む）。
  /// 書き出しの失敗と、共有できない端末・共有の失敗は別の文で知らせる。
  /// 書き出しと共有は一度に1つ（同じ名前の.niafillを同時に書かない）。前の
  /// 書き出しと共有がまだ終わっていないときは何もせずfalseを返す。
  Future<bool> _exportPresets(List<AutofillPreset> presets) async {
    if (presets.isEmpty) return true;
    final l10n = AppLocalizations.of(context)!;
    final ran = await ExportShareService.runExclusive(
      _niafillExportKey,
      () async {
        // 終わるまで、まとめて書き出すボタンを押せない見た目にする。
        if (mounted) setState(() {});
        final files = <XFile>[];
        try {
          final dir = await getTemporaryDirectory();
          final names = <String>{};
          for (final preset in presets) {
            final safeName = portableFileStem(
              preset.displayName(l10n),
              fallback: 'autofill',
            );
            final fileName = uniqueNumberedName(safeName, names);
            names.add(fileName);
            final file = File('${dir.path}/$fileName.niafill');
            // IDのまま書く（読み込んだ端末で、同じ設定の作品のレイヤーが
            // 同じパーツを見つける）。この端末の画像の場所とお気に入りは
            // 入れない。
            await file.writeAsString(jsonEncode(preset.toSharedJson()));
            files.add(XFile(file.path));
          }
        } catch (e) {
          if (!mounted) return;
          final l10n = AppLocalizations.of(context)!;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                l10n.autofillPresetExportFailedSnackbar(
                  fileFailureReason(l10n, e),
                ),
              ),
            ),
          );
          return;
        }
        if (!mounted) return;
        await shareFilesWithNotice(context, files, key: _niafillExportKey);
      },
    );
    if (ran && mounted) setState(() {});
    return ran;
  }

  /// 選択中のプリセットをそれぞれ共有カード（画像1枚）にして、1回の
  /// 共有でまとめて渡す。行の三点メニューの共有カードと同じカード。
  Future<void> _bulkExportCards(List<AutofillPreset> filtered) async {
    final selected = filtered
        .where((p) => _selectedIds.contains(p.id))
        .toList();
    if (selected.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final ran = await ExportShareService.runExclusive(
      _niafillExportKey,
      () async {
        if (mounted) setState(() {});
        final files = <XFile>[];
        try {
          for (final preset in selected) {
            final card = await SharedAssetCardService.makeSettingsCard(
              kind: 'autofill',
              name: preset.displayName(l10n),
              settings: {
                ...preset.toJson(),
                'thumbnailPath': preset.thumbnailPath == null ? null : 'image',
              },
              sourceImagePath: preset.thumbnailPath,
              l10n: l10n,
            );
            files.add(XFile(card.path));
          }
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                l10n.shareCardSaveFailedSnackbar(fileFailureReason(l10n, e)),
              ),
            ),
          );
          return;
        }
        if (!mounted) return;
        await shareFilesWithNotice(context, files, key: _niafillExportKey);
      },
    );
    if (ran && mounted) {
      setState(() {
        _selectedIds.clear();
        _isSelectionMode = false;
      });
    }
  }

  /// .niafillファイル（と設定のカードの画像）を複数選択して一括で読み込む。
  ///
  /// 設定はIDのまま入れる（[placeReceivedAutofillPresets]）：この端末に無い
  /// 設定はそのまま足し、同じ中身の設定は今の設定を使い、同じIDで中身の
  /// 違う設定は「上書きして更新」か「別の設定として追加」かを聞く（以前は
  /// いつも新しいIDで足したので、色を決める人が直した設定を返しても、作品の
  /// レイヤーは前の設定のパーツを指したままだった）。カードの画像は、
  /// 入れた先の設定に画像が無いときだけ付ける。
  Future<void> _importPresets() async {
    final l10n = AppLocalizations.of(context)!;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['niafill', 'png'],
      allowMultiple: true,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    if (!mounted) return;
    final service = context.read<AutofillPresetService>();
    final received = <AutofillPreset>[];
    final thumbnails = <String, Uint8List>{};
    String? lastError;
    for (final picked in result.files) {
      try {
        final bytes = picked.bytes ?? await picked.xFile.readAsBytes();
        final (content, thumbnail) = picked.extension?.toLowerCase() == 'png'
            ? SharedAssetCardService.decodeSettingsCard(bytes, kind: 'autofill')
            : (utf8.decode(bytes), null);

        final json = jsonDecode(content) as Map<String, dynamic>;
        final preset = AutofillPreset.fromJson(json);
        received.add(preset);
        if (thumbnail != null) {
          thumbnails.putIfAbsent(preset.id, () => thumbnail);
        }
      } catch (e, stackTrace) {
        // The reason in the screen language; the exception goes to the
        // error log (masked).
        lastError = fileFailureReason(l10n, e, stackTrace);
      }
    }
    if (!mounted) return;
    var imported = 0;
    if (received.isNotEmpty) {
      final placement = await placeReceivedAutofillPresets(context, received);
      if (placement != null) {
        imported = received.length;
        for (final MapEntry(key: id, value: thumbnail) in thumbnails.entries) {
          final here = placement.presetIds[id];
          final preset = service.presets.where((p) => p.id == here).firstOrNull;
          if (preset == null || preset.thumbnailPath != null) continue;
          await service.setPresetThumbnailBytes(preset.id, thumbnail);
        }
      }
    }
    if (!mounted) return;
    // 読み込めた数と読み込めなかった理由は1つの知らせに書く（新しい知らせは
    // 出ている知らせとすぐ入れ替わるので、2つに分けると片方が見えない）。
    final lines = [
      if (imported > 0) l10n.autofillPresetImportSuccessSnackbar(imported),
      if (lastError != null) l10n.autofillPresetImportFailedSnackbar(lastError),
    ];
    if (lines.isEmpty) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(lines.join('\n'))));
  }

  void _showAddDialog() => _showPresetNameDialog();

  void _showEditDialog(AutofillPreset preset) =>
      _showPresetNameDialog(preset: preset);

  void _showPresetNameDialog({AutofillPreset? preset}) {
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<AutofillPresetService>();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => NameEntryDialog(
        title: preset == null
            ? l10n.autofillPresetNewDialogTitle
            : l10n.autofillPresetRenameDialogTitle,
        labelText: l10n.autofillPresetNameLabel,
        initialName: preset?.displayName(l10n) ?? '',
        cancelLabel: l10n.commonCancel,
        confirmLabel: preset == null ? l10n.commonCreate : l10n.commonChange,
        onSubmit: (name) {
          if (name == preset?.displayName(l10n)) return Future<void>.value();
          final uniqueName = uniqueNumberedName(name, [
            for (final p in service.presets)
              if (p.id != preset?.id) ...[p.name, p.displayName(l10n)],
          ]);
          if (preset != null) {
            final current = service.presets.firstWhere(
              (p) => p.id == preset.id,
            );
            return service.updatePreset(
              current.copyWith(name: uniqueName, nameCustomized: true),
            );
          }
          return service.addPreset(
            AutofillPreset(
              id: 'p_${DateTime.now().microsecondsSinceEpoch}',
              name: uniqueName,
            ),
          );
        },
      ),
    );
  }

  void _confirmDelete(AutofillPreset preset) {
    final l10n = AppLocalizations.of(context)!;
    // お気に入り登録中は削除できない。
    if (preset.isFavorite) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.commonFavoriteDeleteBlocked)));
      return;
    }
    final usage = _partUsageWarning(context, preset.parts);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          l10n.autofillPresetDeleteConfirmTitle(preset.displayName(l10n)),
        ),
        scrollable: true,
        content: usage == null ? null : messageText(usage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: warningFilledButtonStyle(ctx),
            onPressed: () {
              // 削除されるパーツを使用中の線画レイヤーへ更新マークを伝播（対応プリセット消失前に通知）
              final ps = context.read<ProjectService>();
              for (final part in preset.parts) {
                ps.markAutofillUpdateForPartId(part.id);
              }
              context.read<AutofillPresetService>().removePreset(preset.id);
              Navigator.pop(ctx);
            },
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
  }

  /// サムネイル画像設定ポップアップ（三点メニューの「名前変更」と「削除」
  /// の間に追加。「画像読み込み」でトリミングして設定、
  /// 「サムネイル画像削除」で確認の上、既定の色表示へ戻す）。
  void _showThumbnailDialog(AutofillPreset preset) {
    final l10n = AppLocalizations.of(context)!;
    final path = preset.thumbnailPath;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        // popup-standard-close: タイトル行の右端へ寄せた閉じるボタン。
        // AlertDialogの`icon:`スロットへ入れると、Flutterが
        // タイトルを強制的に中央寄せにするため（dialog.dartの
        // `textAlign: icon == null ? TextAlign.start : TextAlign.center`）、
        // 他のダイアログと不揃いになる。タイトル行へ直接置くこと。
        title: Row(
          children: [
            Expanded(child: Text(l10n.autofillThumbnailMenuItem)),
            IconButton(
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 現在設定されているサムネイルをそのまま表示し、変更・削除の判断を
            // つけやすくする（未設定の場合はパレットアイコンを表示）。
            Container(
              width: 88,
              height: 88,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: path != null
                  ? Image.file(
                      File(path),
                      fit: BoxFit.cover,
                      // サムネイルは512x512で保存されている。88px表示の
                      // ために原寸でデコードして画像キャッシュへ載せない。
                      cacheWidth: (88 * MediaQuery.devicePixelRatioOf(ctx))
                          .round(),
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.broken_image, size: 32),
                    )
                  : const Icon(Icons.palette, size: 32),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(l10n.autofillThumbnailLoadButton),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndCropThumbnail(preset);
              },
            ),
            if (path != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(l10n.autofillThumbnailDeleteButton),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmRemoveThumbnail(preset);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndCropThumbnail(AutofillPreset preset) async {
    final l10n = AppLocalizations.of(context)!;
    // withData: trueでバイト列も取得しておく。Web版はdart:ioのFileが
    // 使えずpathも常にnullになるため、その場合はバイト列を直接ダイアログへ渡す。
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    if (picked.path == null && picked.bytes == null) return;
    if (!mounted) return;
    // 画像選択後、1:1の正方形へトリミング（位置・大きさ・角度はユーザーが
    // ドラッグ・ピンチ・回転ジェスチャーで調整できる）。
    final cropped = await showDialog<Uint8List>(
      context: context,
      builder: (_) => picked.path != null
          ? SquareImageCropDialog(imagePath: picked.path!)
          : SquareImageCropDialog(imageBytes: picked.bytes!),
    );
    if (cropped == null || !mounted) return;
    final service = context.read<AutofillPresetService>();
    await service.setPresetThumbnailBytes(preset.id, cropped);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.autofillThumbnailSetSnackbar)));
  }

  void _confirmRemoveThumbnail(AutofillPreset preset) {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.autofillThumbnailDeleteConfirmTitle),
        content: messageText(l10n.autofillThumbnailDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: warningFilledButtonStyle(ctx),
            onPressed: () {
              context.read<AutofillPresetService>().clearPresetThumbnail(
                preset.id,
              );
              Navigator.pop(ctx);
            },
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
  }

  void _showPresetDetail(AutofillPreset preset) {
    final presetService = context.read<AutofillPresetService>();
    final projectService = context.read<ProjectService>();
    Navigator.push(
      context,
      adMockMaterialPageRoute(
        builder: (_) => _PresetDetailScreen(
          preset: preset,
          onUpdate: (updated, {String? changedPartId}) async {
            await presetService.updatePreset(updated);
            // パーツ色・名前の変更を、当該パーツIDを参照する全フレームの自動塗りレイヤーへ伝播
            if (changedPartId != null) {
              projectService.markAutofillUpdateForPartId(changedPartId);
            }
          },
        ),
      ),
    );
  }
}

/// .niafillの書き出しと共有を止め合う名前（`ExportShareService.runExclusive`
/// へ渡す。まとめての書き出しと、行のメニューの書き出しで共通）。
const _niafillExportKey = 'niafill';

/// 自動塗りの設定を載せる面（[GroupedSheet]と同じ：メニューの背景色・細い線・
/// 角16）。
BoxDecoration _presetSheetDecoration(BuildContext context) {
  final theme = Theme.of(context);
  return BoxDecoration(
    color: theme.cardTheme.color ?? theme.colorScheme.surface,
    borderRadius: BorderRadius.circular(GroupedSheet.radius),
    border: Border.all(
      color:
          theme.dividerTheme.color ??
          theme.colorScheme.outlineVariant.withValues(alpha: .6),
    ),
  );
}

class _PresetCard extends StatelessWidget {
  /// 面の最初・最後の行（押したときの色・選んだ色を面の角の中に限る）。
  final bool isFirst;
  final bool isLast;
  final AutofillPreset preset;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onToggleFavorite;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final VoidCallback onSetThumbnail;
  final VoidCallback onExport;
  final VoidCallback onExportCard;
  final VoidCallback onLongPress;
  final VoidCallback onTap;

  const _PresetCard({
    this.isFirst = false,
    this.isLast = false,
    required this.preset,
    required this.isSelectionMode,
    required this.isSelected,
    required this.onToggleFavorite,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
    required this.onSetThumbnail,
    required this.onExport,
    required this.onExportCard,
    required this.onLongPress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final thumbnail = Container(
      width: 48,
      height: 48,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      // サムネイル画像が設定されている場合はそれを優先表示し、未設定の
      // 場合のみパーツの色（最大4色）をグリッド表示する
      // （サムネイル画像削除時は既定の色表示へ戻る）。
      child: preset.thumbnailPath != null
          ? Image.file(
              File(preset.thumbnailPath!),
              fit: BoxFit.cover,
              // 保存は512x512、ここでの表示は48px。一覧に並ぶぶん
              // だけ効くので表示画素数へ落としてデコードする。
              cacheWidth: (48 * MediaQuery.devicePixelRatioOf(context)).round(),
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.broken_image, size: 24),
            )
          : preset.parts.isEmpty
          ? const Icon(Icons.palette, size: 24)
          : GridView.count(
              crossAxisCount: 2,
              padding: const EdgeInsets.all(4),
              mainAxisSpacing: 2,
              crossAxisSpacing: 2,
              children: preset.parts
                  .take(4)
                  .map(
                    (p) => Container(
                      decoration: BoxDecoration(
                        color: Color(p.color),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  )
                  .toList(),
            ),
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // お気に入りでない星は中立の色（差し色の空の星が全部の行に並んで
        // いた）。お気に入りの星だけ色を付ける。
        IconButton(
          icon: Icon(
            preset.isFavorite ? Icons.star : Icons.star_border,
            color: preset.isFavorite
                ? ThemeService.activeColorScheme.tertiary
                : menuSurfaceScheme(context).onSurfaceVariant,
          ),
          onPressed: onToggleFavorite,
          tooltip: preset.isFavorite
              ? l10n.colorPickerFavoriteRemove
              : l10n.colorPickerFavoriteAdd,
        ),
        PopupMenuButton<String>(
          // On the sheet (the menu background).
          iconColor: menuSurfaceScheme(context).onSurfaceVariant,
          onSelected: (v) {
            if (v == 'edit') onEdit();
            if (v == 'duplicate') onDuplicate();
            if (v == 'thumbnail') onSetThumbnail();
            if (v == 'export') onExport();
            if (v == 'exportCard') onExportCard();
            if (v == 'delete') onDelete();
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'edit', child: Text(l10n.commonRename)),
            PopupMenuItem(
              value: 'duplicate',
              child: Text(l10n.commonDuplicate),
            ),
            PopupMenuItem(
              value: 'thumbnail',
              child: Text(l10n.autofillThumbnailMenuItem),
            ),
            PopupMenuItem(
              value: 'export',
              // 前の書き出しと共有が終わるまでは選べない。
              enabled: !ExportShareService.isRunning(_niafillExportKey),
              child: Text(l10n.autofillPresetExportMenuItem),
            ),
            PopupMenuItem(
              value: 'exportCard',
              child: Text(l10n.shareCardExportMenu),
            ),
            PopupMenuItem(
              value: 'delete',
              child: MenuActionLabel(
                icon: Icons.delete_outline,
                label: l10n.commonDelete,
                destructive: true,
              ),
            ),
          ],
        ),
      ],
    );
    const corner = Radius.circular(GroupedSheet.radius);
    return SecondaryClickMenu(
      onNoMenu: onLongPress,
      child: MenuSurface(
        child: Material(
          color: isSelected
              ? Theme.of(
                  context,
                ).colorScheme.primaryContainer.withValues(alpha: 0.4)
              : Colors.transparent,
          borderRadius: BorderRadius.vertical(
            top: isFirst ? corner : Radius.zero,
            bottom: isLast ? corner : Radius.zero,
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stacked =
                  !isSelectionMode &&
                  constraints.maxWidth <
                      MediaQuery.textScalerOf(context).scale(16) * 14;
              final row = ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                onLongPress: onLongPress,
                leading: isSelectionMode
                    ? Icon(
                        isSelected ? Icons.check_circle : Icons.circle_outlined,
                        color: isSelected ? AccentTextTheme.of(context) : null,
                      )
                    : stacked
                    ? null
                    : thumbnail,
                // 名前の最後の語を1字だけ次の行へ落とさない（「下塗 / り」）。
                title: messageText(
                  preset.displayName(l10n),
                  keepLineStarts: true,
                  keepLastPhrase: true,
                ),
                subtitle: messageText(
                  l10n.autofillPresetPartsCount(preset.parts.length),
                  style: const TextStyle(fontSize: 13),
                ),
                trailing: isSelectionMode || stacked ? null : actions,
                onTap: onTap,
              );
              if (!stacked) return row;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  row,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 8, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [thumbnail, actions],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

typedef _PresetUpdateCallback =
    Future<void> Function(AutofillPreset updated, {String? changedPartId});

class _PresetDetailScreen extends StatefulWidget {
  final AutofillPreset preset;
  final _PresetUpdateCallback onUpdate;

  const _PresetDetailScreen({required this.preset, required this.onUpdate});

  @override
  State<_PresetDetailScreen> createState() => _PresetDetailScreenState();
}

class _PresetDetailScreenState extends State<_PresetDetailScreen> {
  late AutofillPreset _preset;

  /// Mirrors [_preset] for the near-full-screen colour-setting page,
  /// which sits on its own route and would not rebuild when this
  /// screen's state changes after a part is set there.
  late final ValueNotifier<AutofillPreset> _presetNotifier;
  String _partSearchQuery = '';
  bool _isSearchingParts = false;

  // パーツの色選択時に「画像からスポイト」で都度読み込んだ参考画像の
  // スクラッチコピー。この画面を離れる（＝プリセット編集を
  // 終える）タイミングでまとめて削除し容量を節約する。取得した色自体は
  // 各パーツのcolor/lineColorへ既に反映済みのため消えない。
  final Set<String> _scratchImagePaths = {};

  @override
  void initState() {
    super.initState();
    _preset = widget.preset;
    _presetNotifier = ValueNotifier<AutofillPreset>(_preset);
  }

  @override
  void dispose() {
    _presetNotifier.dispose();
    for (final path in _scratchImagePaths) {
      final file = File(path);
      if (file.existsSync()) {
        try {
          file.deleteSync();
        } catch (_) {}
      }
    }
    super.dispose();
  }

  Future<void> _save(AutofillPreset updated, {String? changedPartId}) {
    setState(() => _preset = updated);
    _presetNotifier.value = updated;
    return widget.onUpdate(updated, changedPartId: changedPartId);
  }

  /// 各パーツ設定の色選択時に画像を都度読み込んでスポイトする。読み込んだ画像はスクラッチ領域へ
  /// コピーし、この画面を離れる際に削除する。
  Future<void> _pickColorFromNewImage(ValueChanged<Color> onPicked) async {
    final l10n = AppLocalizations.of(context)!;
    // withData: trueでバイト列も取得しておく。Web版はdart:ioのFileが
    // 使えずpathも常にnullになるため、その場合はバイト列を直接ダイアログへ渡す。
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    if (picked.path == null && picked.bytes == null) {
      // ファイルは選ばれたのにpath・bytesとも取得できなかった異常系。
      // 無言で戻ると原因が分からないため、スナックバーで明示する。
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.autofillEyedropperImageLoadFailedSnackbar),
          ),
        );
      }
      return;
    }
    if (!mounted) return;

    Color? pickedColor;
    if (picked.path != null) {
      // デスクトップ/モバイル：画面を離れる際に削除するスクラッチ領域へ
      // コピーしてから開く。
      final base = await appDocumentsDirectory();
      final dir = Directory('${base.path}/niarim/autofill_scratch');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final sourcePath = picked.path!;
      final ext = sourcePath.contains('.') ? sourcePath.split('.').last : 'png';
      final scratchPath =
          '${dir.path}/scratch_${DateTime.now().microsecondsSinceEpoch}.$ext';
      await File(sourcePath).copy(scratchPath);
      _scratchImagePaths.add(scratchPath);
      if (!mounted) return;
      pickedColor = await showDialog<Color>(
        context: context,
        builder: (_) => ImageEyedropperDialog(imagePath: scratchPath),
      );
    } else {
      // Web版：バイト列を直接渡す（ローカルファイルシステムが存在しないため
      // コピー先を用意できない）。
      pickedColor = await showDialog<Color>(
        context: context,
        builder: (_) => ImageEyedropperDialog(imageBytes: picked.bytes!),
      );
    }
    if (pickedColor != null) onPicked(pickedColor);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final toneIds = {
      for (final tone in context.watch<ToneService>().tones) tone.id,
    };
    final unconfigured = _preset.parts
        .where((part) => part.useTone && !toneIds.contains(part.toneId))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: _isSearchingParts
            ? TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: l10n.autofillPartSearchHint,
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _partSearchQuery = v),
              )
            : Text(_preset.displayName(l10n)),
        actions: [
          // 編集中の設定そのものを共有カードで渡せる（一覧の行メニューと
          // 同じカード。特殊ファイルではなく画像1枚で受け渡しできる）。
          IconButton(
            icon: const Icon(Icons.ios_share),
            tooltip: l10n.shareCardExportMenu,
            onPressed: () => SharedAssetCardService.exportSettings(
              context,
              kind: 'autofill',
              name: _preset.displayName(l10n),
              settings: {
                ..._preset.toJson(),
                'thumbnailPath': _preset.thumbnailPath == null ? null : 'image',
              },
              sourceImagePath: _preset.thumbnailPath,
            ),
          ),
          // 検索・並び替え・お気に入り登録に対応
          IconButton(
            icon: Icon(_isSearchingParts ? Icons.close : Icons.search),
            tooltip: _isSearchingParts ? l10n.commonClose : l10n.commonSearch,
            onPressed: () => setState(() {
              _isSearchingParts = !_isSearchingParts;
              if (!_isSearchingParts) _partSearchQuery = '';
            }),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          // Stretch so the reference section stays left-aligned with
          // the part list on a wide monitor, where its panel is
          // capped instead of stretching across the window.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 未設定パーツがある場合の知らせ（不足しているパーツ名を、
            // 面の文字色と先頭の印で示す）
            if (unconfigured.isNotEmpty)
              Container(
                width: double.infinity,
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: IconNotice.caution(
                  l10n.autofillPartUnconfiguredBanner(
                    unconfigured.length,
                    unconfigured
                        .map((p) => p.displayName(l10n))
                        .join(l10n.commonNameListSeparator),
                  ),
                  icon: Icons.warning_amber_rounded,
                  fontSize: 11,
                ),
              ),
            _referenceSection(l10n),
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                child: _partListBody(),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.autofillPartAddDialogTitle,
        onPressed: _showAddPartDialog,
        child: const Icon(Icons.add),
      ),
    );
  }

  /// How tall the reference panel may be on this screen: its usual
  /// height on a portrait phone, less on a short landscape screen
  /// so the title, hint, buttons and part list still fit below the
  /// app bar without overflowing.
  double _referencePanelMaxHeight(BuildContext context) {
    final media = MediaQuery.of(context);
    final textScale = media.textScaler.scale(1);
    final minimum = textScale > 1.5 ? 120.0 : 160.0;
    return (media.size.height -
            media.padding.top -
            media.padding.bottom -
            56 -
            130 * textScale -
            48)
        .clamp(minimum, 420.0);
  }

  /// Reference line art setup: load a background-transparent drawing and
  /// tap where each part is. The tapped area paints in the part colour and
  /// a leader line runs to the part name beside the image. This is the
  /// only setup change; canvas-mode UI is untouched.
  Widget _referenceSection(AppLocalizations l10n) {
    final path = _preset.referenceImagePath;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.autofillReferenceImageTitle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.autofillReferenceImageHint,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          if (path != null && File(path).existsSync())
            ReferenceImagePanel(
              maxHeight: _referencePanelMaxHeight(context),
              imagePath: path,
              parts: _preset.parts,
              partName: (part) => part.displayName(l10n),
              // The settings list only previews the placed parts.
              // Setting colours by tapping, with the zoom/move
              // controls, happens on the near-full-screen page the
              // button below (or a tap here) opens.
              previewOnly: true,
              showViewControls: false,
              onTapImage: (_, _) => _openReferenceColorScreen(),
              onTapPart: (_) => _openReferenceColorScreen(),
              onAreaRatios: _onReferenceAreaRatios,
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (path != null && File(path).existsSync())
                FilledButton.icon(
                  key: const ValueKey('autofill-reference-open-color-screen'),
                  onPressed: _openReferenceColorScreen,
                  icon: const Icon(Icons.touch_app_outlined, size: 16),
                  label: Text(
                    l10n.autofillReferenceOpenColorScreen,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              OutlinedButton.icon(
                key: const ValueKey('autofill-reference-load'),
                onPressed: _pickReferenceImage,
                icon: const Icon(Icons.image_outlined, size: 16),
                label: Text(
                  path == null
                      ? l10n.autofillReferenceImageLoad
                      : l10n.autofillReferenceImageChange,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              if (path != null)
                TextButton(
                  key: const ValueKey('autofill-reference-remove'),
                  onPressed: () => _save(
                    _preset.copyWith(
                      referenceImagePath: null,
                      parts: [
                        for (final part in _preset.parts)
                          part.copyWith(
                            referenceX: null,
                            referenceY: null,
                            referenceAreaRatio: null,
                            referenceParentId: null,
                          ),
                      ],
                    ),
                  ),
                  child: Text(
                    l10n.autofillReferenceImageRemove,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Near-full-screen page for setting part colours by tapping the
  /// reference line art. The zoom/move controls (+ / − / hand, pinch,
  /// wheel, keyboard) live here instead of on the settings preview,
  /// so the image can be as large as the screen allows.
  void _openReferenceColorScreen() {
    final l10n = AppLocalizations.of(context)!;
    if (_preset.referenceImagePath == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (routeContext) => ValueListenableBuilder<AutofillPreset>(
          valueListenable: _presetNotifier,
          builder: (context, preset, _) {
            final path = preset.referenceImagePath;
            return Scaffold(
              appBar: AppBar(
                title: FitOrHideTitle(l10n.autofillReferenceOpenColorScreen),
              ),
              body: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: path == null
                      ? const SizedBox.shrink()
                      : ReferenceImagePanel(
                          key: const ValueKey(
                            'autofill-reference-color-screen-panel',
                          ),
                          expanded: true,
                          showViewControls: true,
                          imagePath: path,
                          parts: preset.parts,
                          partName: (part) => part.displayName(l10n),
                          onTapImage: _onTapReferenceImage,
                          onTapPart: (part) => _showReferencePartDialog(
                            part: part,
                            x: part.referenceX!,
                            y: part.referenceY!,
                          ),
                          onAreaRatios: _onReferenceAreaRatios,
                        ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Measured part shares and nesting from the reference preview,
  /// stored as the weak size-ratio clue and the enclosing-part clue.
  /// Saved only when something actually moved, so repainting the
  /// preview does not rewrite the preset each time.
  void _onReferenceAreaRatios(
    Map<String, double> ratios,
    Map<String, String?> parentIds,
  ) {
    var changed = false;
    final parts = [
      for (final part in _preset.parts)
        if (ratios.containsKey(part.id) &&
            (((part.referenceAreaRatio ?? -1) - ratios[part.id]!).abs() >
                    0.005 ||
                part.referenceParentId != parentIds[part.id]))
          () {
            changed = true;
            return part.copyWith(
              referenceAreaRatio: ratios[part.id],
              referenceParentId: parentIds[part.id],
            );
          }()
        else
          part,
    ];
    if (changed) _save(_preset.copyWith(parts: parts));
  }

  Future<void> _pickReferenceImage() async {
    final l10n = AppLocalizations.of(context)!;
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    final bytes =
        picked.bytes ??
        (picked.path == null ? null : await File(picked.path!).readAsBytes());
    if (bytes == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.autofillEyedropperImageLoadFailedSnackbar),
          ),
        );
      }
      return;
    }
    final base = await appDocumentsDirectory();
    final dir = Directory('${base.path}/niarim/autofill_reference');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final ext = (picked.extension ?? 'png').toLowerCase();
    final path =
        '${dir.path}/reference_${DateTime.now().microsecondsSinceEpoch}.$ext';
    await File(path).writeAsBytes(bytes);
    if (!mounted) return;
    await _save(_preset.copyWith(referenceImagePath: path));
  }

  void _onTapReferenceImage(double x, double y) {
    // Tapping near an already placed part edits that part; anywhere else
    // starts a new part there.
    for (final part in _preset.parts) {
      if (part.referenceX == null || part.referenceY == null) continue;
      final dx = part.referenceX! - x;
      final dy = part.referenceY! - y;
      if (dx * dx + dy * dy < 0.04 * 0.04) {
        _showReferencePartDialog(part: part, x: x, y: y);
        return;
      }
    }
    _showReferencePartDialog(x: x, y: y);
  }

  /// Name and colour for the part tapped on the reference image. Saving
  /// paints the enclosed area there in the chosen colour and puts the
  /// name beside the image on a leader line.
  void _showReferencePartDialog({
    AutofillPart? part,
    required double x,
    required double y,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final nameController = TextEditingController(
      text: part?.displayName(l10n) ?? '',
    );
    var color = Color(part?.color ?? 0xFFCCCCCC);
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          insetPadding: typingDialogInsetPadding(ctx),
          title: Text(
            part == null
                ? l10n.autofillPartAddDialogTitle
                : l10n.autofillPartDetailDialogTitle(part.displayName(l10n)),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const ValueKey('autofill-reference-part-name'),
                controller: nameController,
                autofocus: part == null,
                decoration: InputDecoration(
                  labelText: l10n.autofillPartNameLabel,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const ValueKey('autofill-reference-part-color'),
                onPressed: () => _showColorPickerFor(
                  ctx,
                  color,
                  (c) => setS(() => color = c),
                ),
                icon: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(ctx).colorScheme.outlineVariant,
                    ),
                  ),
                ),
                label: Text(
                  l10n.autofillPartSelectColorButton,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              key: const ValueKey('autofill-reference-part-save'),
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                final uniqueName = uniqueNumberedName(name, [
                  for (final p in _preset.parts)
                    if (p.id != part?.id) ...[p.name, p.displayName(l10n)],
                ]);
                final parts = [
                  for (final item in _preset.parts)
                    item.id == part?.id
                        ? item.copyWith(
                            name: uniqueName,
                            nameCustomized: true,
                            color: color.toARGB32(),
                            gradient: null,
                            referenceX: x,
                            referenceY: y,
                          )
                        : item,
                  if (part == null)
                    AutofillPart(
                      id: 'part_${DateTime.now().microsecondsSinceEpoch}',
                      name: uniqueName,
                      nameCustomized: true,
                      color: color.toARGB32(),
                      referenceX: x,
                      referenceY: y,
                    ),
                ];
                Navigator.pop(ctx);
                await _save(
                  _preset.copyWith(parts: parts),
                  changedPartId: part?.id,
                );
              },
              child: Text(
                part == null ? l10n.autofillPartAddButton : l10n.commonChange,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _partListBody() {
    final l10n = AppLocalizations.of(context)!;
    final query = _partSearchQuery.toLowerCase();
    final filteredParts = query.isEmpty
        ? _preset.parts
        : _preset.parts
              .where((p) => p.displayName(l10n).toLowerCase().contains(query))
              .toList();
    return _partListContent(l10n, filteredParts);
  }

  Widget _partListContent(
    AppLocalizations l10n,
    List<AutofillPart> filteredParts,
  ) {
    return _preset.parts.isEmpty
        ? Center(
            child: Text(
              l10n.autofillPartEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          )
        // 検索中は並び替え無効の通常リスト、非検索時のみドラッグ並び替え可能な
        // ReorderableListViewを使う（フィルタ中はインデックスが元リストとずれるため）
        : _partSearchQuery.isNotEmpty
        ? ListView.builder(
            padding: EdgeInsets.only(
              bottom: 80 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: filteredParts.length,
            itemBuilder: (context, index) => _partTile(filteredParts[index]),
          )
        : ReorderableListView.builder(
            padding: EdgeInsets.only(
              bottom: 80 + MediaQuery.paddingOf(context).bottom,
            ),
            // ドラッグハンドルを行末に明示アイコンとして置くため、
            // 既定のドラッグハンドル（行全体の長押しで開始・ハンドル
            // アイコンなし）は無効化する。他の並べ替え可能な一覧
            // （ブラシ・トーン・スタンプ・テーマ等）と操作方法を揃える。
            buildDefaultDragHandles: false,
            itemCount: _preset.parts.length,
            // onReorderItemはnewIndexを「削除後の位置」へ調整済みで渡すため、
            // 従来の `newIdx > oldIdx ? newIdx - 1 : newIdx` 補正は不要。
            onReorderItem: (oldIdx, newIdx) {
              final parts = List<AutofillPart>.from(_preset.parts);
              final item = parts.removeAt(oldIdx);
              parts.insert(newIdx, item);
              _save(_preset.copyWith(parts: parts));
            },
            itemBuilder: (context, index) =>
                _partTile(_preset.parts[index], dragIndex: index),
          );
  }

  /// パーツ一覧の1行（[サムネイル] パーツ名 [色チップ] 設定完了チェックアイコン）。
  /// トーンを使用しているパーツは、単色/グラデーションの丸ではなく指定色で
  /// 着色した実際のトーンパターンをサムネイルに表示する。
  Widget _partTile(AutofillPart part, {int? dragIndex}) {
    final l10n = AppLocalizations.of(context)!;
    final tone = part.useTone
        ? context
              .watch<ToneService>()
              .tones
              .where((t) => t.id == part.toneId)
              .firstOrNull
        : null;
    final isConfigured = !part.useTone || tone != null;
    Widget thumb;
    if (tone != null) {
      thumb = TonePreviewThumb(tone: tone, color: Color(part.color), size: 32);
    } else {
      thumb = Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: part.gradient == null ? Color(part.color) : null,
          gradient: part.gradient == null
              ? null
              : LinearGradient(
                  colors: part.gradient!.colors.map(Color.new).toList(),
                  stops: part.gradient!.stops,
                ),
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      );
    }
    final scaler = MediaQuery.textScalerOf(context);
    return ListTile(
      key: ValueKey(part.id),
      // 行のどこを押しても色・トーン・線画色の設定を開く（以前は左の小さな
      // 色の丸だけが押せた）。
      onTap: () => _showPartDetailDialog(part),
      leading: GestureDetector(
        onTap: () => _showPartDetailDialog(part),
        // 右下の小さな輪＝線画色プレビュー（塗り色だけでなく線画色も
        // プレビューする）。
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            thumb,
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: _lineColorFor(part),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.surface,
                    width: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      // 操作は名前の欄が8字分（文字の大きさ込み）より狭くなるときだけ名前の
      // 下へ回す（以前は180px固定で、360pxでは「髪」「肌」のような短い名前でも
      // 操作が下の行へ回り、行が2倍の高さになっていた）。
      title: ActionBesideOrBelow(
        minTextWidth: scaler.scale(16) * 8,
        text: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(part.displayName(l10n)),
            if (!isConfigured)
              Text(
                l10n.autofillPartToneUnselected,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontSize: 10),
              ),
          ],
        ),
        action: Wrap(
          spacing: 4,
          runSpacing: 4,
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // 設定が済んでいない（トーン未選択）行だけ印を出す（以前は済んだ
            // 行にも全部チェックを出していて、未設定の行が目立たなかった）。
            if (!isConfigured) const Icon(Icons.error_outline, size: 16),
            // パーツ単位のお気に入りは不要（プリセット一覧側の
            // お気に入り機能に一本化したため削除）。
            IconButton(
              icon: Icon(Icons.edit, size: 18),
              tooltip: l10n.commonEdit,
              onPressed: () => _showEditPartDialog(part),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18),
              tooltip: l10n.commonDelete,
              onPressed: () async {
                final usage = _partUsageWarning(context, [part]);
                final message = usage == null
                    ? null
                    : '${l10n.confirmDeleteNamedBody(part.displayName(l10n))}\n\n$usage';
                if (!await confirmDelete(
                      context,
                      itemName: part.displayName(l10n),
                      message: message,
                    ) ||
                    !mounted) {
                  return;
                }
                final parts = List<AutofillPart>.from(_preset.parts)
                  ..removeWhere((p) => p.id == part.id);
                _save(_preset.copyWith(parts: parts), changedPartId: part.id);
              },
            ),
            if (dragIndex != null)
              ReorderableDragStartListener(
                index: dragIndex,
                child: const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(Icons.drag_handle, size: 18),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showAddPartDialog() => _showPartNameDialog();

  void _showEditPartDialog(AutofillPart part) =>
      _showPartNameDialog(part: part);

  void _showPartNameDialog({AutofillPart? part}) {
    final l10n = AppLocalizations.of(context)!;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => NameEntryDialog(
        title: part == null
            ? l10n.autofillPartAddDialogTitle
            : l10n.autofillPartRenameDialogTitle,
        initialName: part?.displayName(l10n) ?? '',
        labelText: l10n.autofillPartNameLabel,
        cancelLabel: l10n.commonCancel,
        confirmLabel: part == null
            ? l10n.autofillPartAddButton
            : l10n.commonChange,
        onSubmit: (name) async {
          if (name == part?.displayName(l10n)) return;
          final uniqueName = uniqueNumberedName(name, [
            for (final p in _preset.parts)
              if (p.id != part?.id) ...[p.name, p.displayName(l10n)],
          ]);
          final parts = [
            for (final item in _preset.parts)
              item.id == part?.id
                  ? item.copyWith(name: uniqueName, nameCustomized: true)
                  : item,
            if (part == null)
              AutofillPart(
                id: 'part_${DateTime.now().microsecondsSinceEpoch}',
                name: uniqueName,
                color: 0xFFCCCCCC,
              ),
          ];
          await _save(_preset.copyWith(parts: parts), changedPartId: part?.id);
        },
      ),
    );
  }

  Map<AutofillLineColorMode, String> _lineColorModeLabels(
    AppLocalizations l10n,
  ) => {
    AutofillLineColorMode.specified: l10n.autofillLineColorModeSpecified,
    AutofillLineColorMode.sameAsFill: l10n.autofillLineColorModeSameAsFill,
    AutofillLineColorMode.traceAdjust: l10n.autofillLineColorModeTraceAdjust,
  };

  // ドロップダウンはLayerBlendMode.valuesを全部並べるので、全種類の名前を
  // 用意する（一部だけだと、無い種類の`[m]!`でダイアログが開かなくなる）。
  Map<LayerBlendMode, String> _blendModeLabels(AppLocalizations l10n) => {
    for (final mode in LayerBlendMode.values) mode: blendModeLabel(l10n, mode),
  };

  /// 詳細設定ポップアップ（色チップタップ時。塗り色・線画色・
  /// グラデーション・トーン・ブレンドモード・不透明度をすべてリアルタイム
  /// プレビュー付きで設定する）。
  void _showPartDetailDialog(AutofillPart part) {
    final l10n = AppLocalizations.of(context)!;
    var current = part;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final toneService = ctx.watch<ToneService>();
          final selectedTone = toneService.tones
              .where((tone) => tone.id == current.toneId)
              .firstOrNull;
          final lineColorModeLabels = _lineColorModeLabels(l10n);
          final blendModeLabels = _blendModeLabels(l10n);
          return AlertDialog(
            // The sliders span the screen like the app's other sliders.
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            title: Text(
              l10n.autofillPartDetailDialogTitle(part.displayName(l10n)),
            ),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 塗り色のリアルタイムプレビュー（不透明度を
                    // 変更した際にプレビューでも分かりやすく変化するよう、
                    // チェッカー柄の上に塗り色・グラデーションを不透明度を
                    // 反映して重ねる）。塗り色設定のすぐ上に置くことで、
                    // どちらの設定に対応するプレビューかが一目でわかる。
                    _fillPreview(current, height: 40),
                    const SizedBox(height: 12),
                    Text(
                      l10n.autofillPartFillColorLabel,
                      style: Theme.of(ctx).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    OutlinedButton.icon(
                      onPressed: () => _showColorPickerFor(
                        context,
                        Color(current.color),
                        (c) => setS(
                          () => current = current.copyWith(
                            color: c.toARGB32(),
                            gradient: null,
                          ),
                        ),
                      ),
                      icon: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: Color(current.color),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                      ),
                      label: Text(
                        l10n.autofillPartSelectColorButton,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // 画像を都度読み込んでスポイトで色を拾う（カラー
                    // ピッカーだけでなく、任意の画像から直接色を取得できる）。
                    OutlinedButton.icon(
                      onPressed: () => _pickColorFromNewImage(
                        (c) => setS(
                          () => current = current.copyWith(
                            color: c.toARGB32(),
                            gradient: null,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.colorize, size: 16),
                      label: Text(
                        l10n.autofillEyedropperFromThumbnailButton,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final updated = await _showGradientEditor(current);
                        if (updated != null) setS(() => current = updated);
                      },
                      icon: const Icon(Icons.gradient, size: 16),
                      label: Text(
                        current.gradient == null
                            ? l10n.autofillPartGradientSetButton
                            : l10n.autofillPartGradientEditButton,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    LabeledSlider(
                      label: l10n.autofillPartFillOpacityName,
                      valueText: '${current.opacity}%',
                      unit: '%',
                      divisions: 100,
                      value: current.opacity.toDouble(),
                      min: 0,
                      max: 100,
                      onChanged: (v) => setS(
                        () => current = current.copyWith(opacity: v.round()),
                      ),
                    ),
                    const Divider(),
                    // 指定色で縁取り：塗り範囲の一番外側（線画に接する部分）へ、
                    // 指定色・指定太さのラインを重ねる。チェックボックスと
                    // 設定項目の間にプレビューを挟み、どんな色・太さになるか
                    // その場で確認できるようにする。
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(l10n.autofillPartOutlineLabel),
                      value: current.outlineEnabled,
                      onChanged: (v) => setS(
                        () => current = current.copyWith(
                          outlineEnabled: v ?? false,
                        ),
                      ),
                    ),
                    if (current.outlineEnabled) ...[
                      const SizedBox(height: 4),
                      _outlinePreview(current),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _showColorPickerFor(
                          context,
                          Color(current.outlineColor),
                          (c) => setS(
                            () => current = current.copyWith(
                              outlineColor: c.toARGB32(),
                            ),
                          ),
                        ),
                        icon: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: Color(current.outlineColor),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant,
                            ),
                          ),
                        ),
                        label: Text(
                          l10n.autofillPartSelectColorButton,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 4),
                      LabeledSlider(
                        label: l10n.autofillPartOutlineWidthName,
                        valueText: '${current.outlineWidth.round()}px',
                        unit: 'px',
                        value: current.outlineWidth,
                        min: 1,
                        max: 100,
                        onChanged: (v) => setS(
                          () => current = current.copyWith(outlineWidth: v),
                        ),
                      ),
                    ],
                    const Divider(),
                    // 線画色のリアルタイムプレビュー。塗り色プレビューと同じく、
                    // 線画色設定のすぐ上に置く（色トレス・線画馴染ませ選択時は
                    // 塗り色からのオフセット適用後の色をプレビューする）。
                    Container(
                      height: 32,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CustomPaint(painter: const _CheckerboardPainter()),
                          Opacity(
                            opacity: current.lineOpacity / 100,
                            child: ColoredBox(color: _lineColorFor(current)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.autofillPartLineColorLabel,
                      style: Theme.of(ctx).textTheme.titleSmall,
                    ),
                    // 選択状態と変更通知はRadioGroupがまとめて持つ
                    // （groupValue/onChangedはFlutter 3.32で非推奨）。
                    RadioGroup<AutofillLineColorMode>(
                      groupValue: current.lineColorMode,
                      onChanged: (v) => setS(
                        () => current = current.copyWith(lineColorMode: v),
                      ),
                      child: Column(
                        children: AutofillLineColorMode.values
                            .map(
                              (m) => RadioListTile<AutofillLineColorMode>(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  lineColorModeLabels[m]!,
                                  style: const TextStyle(fontSize: 13),
                                ),
                                secondary:
                                    m == AutofillLineColorMode.traceAdjust
                                    ? InfoIconTooltip(
                                        message: l10n
                                            .autofillLineColorModeTraceAdjustInfo,
                                      )
                                    : null,
                                value: m,
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    if (current.lineColorMode ==
                        AutofillLineColorMode.specified) ...[
                      const SizedBox(height: 4),
                      OutlinedButton.icon(
                        onPressed: () => _showColorPickerFor(
                          context,
                          Color(current.lineColor),
                          (c) => setS(
                            () => current = current.copyWith(
                              lineColor: c.toARGB32(),
                            ),
                          ),
                        ),
                        icon: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: Color(current.lineColor),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(
                                context,
                              ).colorScheme.outlineVariant,
                            ),
                          ),
                        ),
                        label: Text(
                          l10n.autofillPartSelectColorButton,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // 指定色は「何が既定か」という基準が無く、ユーザーが自由に
                      // 選んだ色を黒へ戻すこと自体に意味がないため、デフォルトに
                      // 戻すボタンは置かない（色トレス・線画馴染ませのみ、既定の
                      // 補正値へ戻す意味のあるボタンとして下に用意している）。
                      OutlinedButton.icon(
                        onPressed: () => _pickColorFromNewImage(
                          (c) => setS(
                            () => current = current.copyWith(
                              lineColor: c.toARGB32(),
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.colorize, size: 16),
                        label: Text(
                          l10n.autofillEyedropperFromThumbnailButton,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                    if (current.lineColorMode ==
                        AutofillLineColorMode.traceAdjust) ...[
                      LabeledSlider(
                        label: l10n.autofillPartTraceHueName,
                        valueText: '${current.traceHue.round()}',
                        value: current.traceHue,
                        min: -180,
                        max: 180,
                        onChanged: (v) =>
                            setS(() => current = current.copyWith(traceHue: v)),
                      ),
                      LabeledSlider(
                        label: l10n.autofillPartTraceSaturationName,
                        valueText: '${current.traceSaturation.round()}',
                        value: current.traceSaturation,
                        min: -100,
                        max: 100,
                        onChanged: (v) => setS(
                          () => current = current.copyWith(traceSaturation: v),
                        ),
                      ),
                      LabeledSlider(
                        label: l10n.autofillPartTraceLightnessName,
                        valueText: '${current.traceLightness.round()}',
                        value: current.traceLightness,
                        min: -100,
                        max: 100,
                        onChanged: (v) => setS(
                          () => current = current.copyWith(traceLightness: v),
                        ),
                      ),
                      // 色トレス・線画馴染ませの3項目をまとめて既定値へ戻す。
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed:
                              (current.traceHue == -10 &&
                                  current.traceSaturation == 60 &&
                                  current.traceLightness == -50)
                              ? null
                              : () => setS(
                                  () => current = current.copyWith(
                                    traceHue: -10,
                                    traceSaturation: 60,
                                    traceLightness: -50,
                                  ),
                                ),
                          icon: const Icon(Icons.restart_alt, size: 16),
                          label: Text(
                            l10n.autofillPartResetTraceButton,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                    LabeledSlider(
                      label: l10n.autofillPartLineOpacityName,
                      valueText: '${current.lineOpacity}%',
                      unit: '%',
                      divisions: 100,
                      value: current.lineOpacity.toDouble(),
                      min: 0,
                      max: 100,
                      onChanged: (v) => setS(
                        () =>
                            current = current.copyWith(lineOpacity: v.round()),
                      ),
                    ),
                    // How far the fill reaches under the line's soft edge
                    // (the gap between line and fill).
                    LabeledSlider(
                      label: l10n.autofillPartLineGapName,
                      valueText: '${current.lineGapFill.round()}',
                      divisions: 100,
                      value: current.lineGapFill,
                      min: 0,
                      max: 100,
                      onChanged: (v) => setS(
                        () => current = current.copyWith(lineGapFill: v),
                      ),
                    ),
                    Text(
                      l10n.autofillPartLineGapHint,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    // Joins the lines left open before finding the areas.
                    SwitchListTile(
                      key: const ValueKey('autofill-join-open-strokes'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l10n.fillJoinOpenStrokesTitle,
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        l10n.fillJoinOpenStrokesHint,
                        style: const TextStyle(fontSize: 11),
                      ),
                      value: current.joinOpenStrokes,
                      onChanged: (v) => setS(
                        () => current = current.copyWith(joinOpenStrokes: v),
                      ),
                    ),
                    const Divider(),
                    Text(
                      l10n.autofillPartToneLabel,
                      style: Theme.of(ctx).textTheme.titleSmall,
                    ),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l10n.autofillPartUseToneCheckbox,
                        style: const TextStyle(fontSize: 13),
                      ),
                      value: current.useTone,
                      onChanged: (v) =>
                          setS(() => current = current.copyWith(useTone: v)),
                    ),
                    // トーンはブラシと同様にユーザーが自作・追加したり配布物を
                    // 読み込んだりできるため、種類が増えるとチップ一覧では
                    // 見づらくなる。チェックON時のみ現在指定中の
                    // トーン名を1行で表示し、タップで各トーンのプレビュー付き
                    // 一覧から選び直せるようにする。
                    if (current.useTone) ...[
                      const SizedBox(height: 4),
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: TonePreviewThumb(
                          tone: selectedTone,
                          color: Color(current.color),
                          size: 32,
                          shape: BoxShape.rectangle,
                        ),
                        title: Text(
                          selectedTone == null
                              ? l10n.autofillPartToneUnselected
                              : creativePresetLabel(
                                  l10n,
                                  selectedTone.name,
                                  builtIn: toneService.isBuiltIn(
                                    selectedTone.id,
                                  ),
                                ),
                          style: const TextStyle(fontSize: 13),
                        ),
                        trailing: const Icon(Icons.chevron_right, size: 18),
                        onTap: () async {
                          final selected = await _showTonePickerSheet(
                            current.toneId,
                            Color(current.color),
                          );
                          if (selected != null) {
                            setS(
                              () =>
                                  current = current.copyWith(toneId: selected),
                            );
                          }
                        },
                      ),
                    ],
                    const Divider(),
                    Text(
                      l10n.autofillPartBlendModeLabel,
                      style: Theme.of(ctx).textTheme.titleSmall,
                    ),
                    MenuSurface(
                      child: DropdownButtonFormField<LayerBlendMode>(
                        initialValue: current.blendMode,
                        isExpanded: true,
                        decoration: const InputDecoration(isDense: true),
                        items: LayerBlendMode.values
                            .map(
                              (m) => DropdownMenuItem(
                                value: m,
                                child: Text(
                                  blendModeLabels[m]!,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setS(
                          () => current = current.copyWith(blendMode: v),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                onPressed: current.useTone && selectedTone == null
                    ? null
                    : () {
                        final parts = _preset.parts
                            .map((p) => p.id == part.id ? current : p)
                            .toList();
                        _save(
                          _preset.copyWith(parts: parts),
                          changedPartId: part.id,
                        );
                        Navigator.pop(ctx);
                      },
                child: Text(l10n.autofillPartApplyButton),
              ),
            ],
          );
        },
      ),
    );
  }

  /// トーン選択シート。ブラシと同様にユーザーが自作・追加・
  /// 配布物のDLができるトーンは種類が増えやすいため、名前だけのチップ一覧
  /// ではなく各トーンの実際のパターンプレビュー（指定色で着色）付きの
  /// グリッドから選べるようにする。戻り値は選択されたトーンID（キャンセル時
  /// はnull）。
  Future<String?> _showTonePickerSheet(String? currentToneId, Color color) {
    final l10n = AppLocalizations.of(context)!;
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer<ToneService>(
        builder: (ctx, toneService, _) {
          final tones = toneService.tones;
          return SafeArea(
            child: SizedBox(
              height: 420,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      l10n.autofillPartToneLabel,
                      style: localizedHeadingStyle(
                        context,
                        const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: tones.isEmpty
                        ? Center(
                            child: Text(
                              l10n.toneEmpty,
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.all(8),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 4,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                  childAspectRatio: 0.8,
                                ),
                            itemCount: tones.length,
                            itemBuilder: (context, index) {
                              final tone = tones[index];
                              final isSelected = currentToneId == tone.id;
                              return GestureDetector(
                                onTap: () => Navigator.pop(ctx, tone.id),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: isSelected
                                              ? Theme.of(
                                                  context,
                                                ).colorScheme.primary
                                              : Colors.transparent,
                                          width: 2,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: TonePreviewThumb(
                                        tone: tone,
                                        color: color,
                                        size: 56,
                                        shape: BoxShape.rectangle,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      creativePresetLabel(
                                        l10n,
                                        tone.name,
                                        builtIn: toneService.isBuiltIn(tone.id),
                                      ),
                                      style: localizedHeadingStyle(
                                        context,
                                        const TextStyle(fontSize: 10),
                                      ),
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // グラデーション編集ダイアログのプレビュー円の直径。ダイアログの
  // content幅（320）に収まり、かつ左右のハンドルがはみ出さない余白を
  // 残せる大きさにしている。
  static const double _gradientPreviewDiameter = 180;

  /// グラデーション編集ダイアログ（塗り色設定・グラデーション）。
  /// 自由な色比率編集の代わりに均等配置とし、種類・角度（直線時）・
  /// 中心位置（放射時、既定は中央）・色（2〜5色）を編集する簡略実装。
  Future<AutofillPart?> _showGradientEditor(AutofillPart part) {
    final l10n = AppLocalizations.of(context)!;
    var gradient =
        part.gradient ??
        AutofillGradient.defaultTwoColor(part.color, 0xFFFFFFFF);
    // 放射グラデーションで中心（t=0）から始まるドラッグは、重なって表示
    // されている左右2つの分身ハンドルのどちらをつまんだか区別できない
    // （常に見た目上の一番上＝右分身側だけがジェスチャーを受け取る）。
    // そのままだと「つまんだ側の想定方向」にしか反応せず、逆方向へ
    // ドラッグすると反応しないように見えるため、ドラッグ開始時に中心
    // ぴったりだった場合は、実際に動かした最初の方向をそのジェスチャー
    // 中ずっと「外側へ広がる方向」として固定し、左右どちらへ引っ張っても
    // 素直に分割できるようにする（indexごとに保持、setSでは再生成
    // されないようこのメソッドのスコープに置く）。
    final Map<int, int> centerDragSign = {};
    return showDialog<AutofillPart>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          void setColorAt(int i, int argb) {
            final colors = List<int>.from(gradient.colors);
            colors[i] = argb;
            setS(() => gradient = gradient.copyWith(colors: colors));
          }

          void setStopAt(int i, double stop) {
            final stops = List<double>.from(gradient.stops);
            final lo = i == 0 ? 0.0 : stops[i - 1] + 0.01;
            final hi = i == stops.length - 1 ? 1.0 : stops[i + 1] - 0.01;
            stops[i] = stop.clamp(lo, hi > lo ? hi : lo);
            setS(() => gradient = gradient.copyWith(stops: stops));
          }

          // 放射グラデーションでは、stops[i]は「中心からの見た目の距離」と
          // 必ずしも一致しない（放射：外側→中央は色順・位置が反転して
          // 描画されるため。_previewGradient/エンジン側のt=1-t反転と対応）。
          // ハンドルは実際に見えている位置（中心からの距離）で操作できるよう、
          // 見た目の距離⇔stopsの相互変換を行う。
          bool isRadial = gradient.type != AutofillGradientType.linear;
          bool isOutCenter =
              gradient.type == AutofillGradientType.radialOutCenter;
          double geomT(int i) =>
              isOutCenter ? 1 - gradient.stops[i] : gradient.stops[i];
          void setGeomT(int i, double t) =>
              setStopAt(i, isOutCenter ? 1 - t : t);

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            title: Text(
              l10n.autofillPartGradientDialogTitle(part.displayName(l10n)),
            ),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 実際の種類・角度・放射方向・ぼかしを反映した正確なプレビュー。
                    // 他の画面のグラデーションプレビュー（長方形）と違い、自動塗りの
                    // 塗り範囲は正方形とは限らない任意の形のため、角度の傾きを
                    // 直感的に確認できるよう真円で表示する。色の切り替え位置を
                    // 示す三角形ハンドルも円の外周へ直接重ねて表示し、直線
                    // グラデーションの角度を変えるとハンドルの並ぶ直径の向きも
                    // 連動して円の周りを回転する。
                    Center(
                      child: SizedBox(
                        width: _gradientPreviewDiameter,
                        height: _gradientPreviewDiameter,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.outlineVariant,
                                ),
                              ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  CustomPaint(
                                    painter: const _CheckerboardPainter(),
                                  ),
                                  DecoratedBox(
                                    key: const ValueKey(
                                      'autofillGradientPreview',
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: _previewGradient(
                                        gradient,
                                        _gradientPreviewDiameter,
                                        _gradientPreviewDiameter,
                                        circular: true,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Builder(
                              builder: (context) {
                                final diameter = _gradientPreviewDiameter;
                                final radius = diameter / 2;
                                final center = Offset(radius, radius);
                                // 直線グラデーションはgradient.angleの向きに、
                                // 放射グラデーションは角度の概念がないため
                                // 水平（右）を基準の向きとして固定する。
                                final rad = isRadial
                                    ? 0.0
                                    : gradient.angle * math.pi / 180;
                                final dir = Offset(
                                  math.cos(rad),
                                  math.sin(rad),
                                );

                                Widget handle(
                                  int i,
                                  Offset pos, {
                                  required bool mirrorDrag,
                                }) {
                                  return Positioned(
                                    left: pos.dx - 7,
                                    top: pos.dy - 6,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onPanStart: (_) {
                                        // 中心ぴったりから始まる場合だけ「未確定」の
                                        // 印として0を入れる（それ以外の通常ドラッグは
                                        // 記録を残さず、常にmirrorDragの向きで動く）。
                                        if (isRadial && geomT(i) <= 0.001) {
                                          centerDragSign[i] = 0;
                                        } else {
                                          centerDragSign.remove(i);
                                        }
                                      },
                                      onPanUpdate: (d) {
                                        // ドラッグ量（画面上のdx・dy）を、ハンドルが
                                        // 実際に動く方向（directionForHandles）へ
                                        // 射影し、その方向にどれだけ動かしたかを
                                        // 求める（円周上のどこにハンドルがあっても、
                                        // 直径の向きに沿ってドラッグした分だけ
                                        // 動くようにするため）。
                                        final proj =
                                            d.delta.dx * dir.dx +
                                            d.delta.dy * dir.dy;
                                        if (isRadial) {
                                          final halfWidth = radius;
                                          final locked = centerDragSign[i];
                                          if (locked == 0 && proj != 0) {
                                            centerDragSign[i] = proj > 0
                                                ? 1
                                                : -1;
                                          }
                                          final sign = centerDragSign[i];
                                          final dt = (sign != null && sign != 0)
                                              ? proj / halfWidth * sign
                                              : proj /
                                                    halfWidth *
                                                    (mirrorDrag ? -1 : 1);
                                          setGeomT(i, geomT(i) + dt);
                                        } else {
                                          setStopAt(
                                            i,
                                            gradient.stops[i] + proj / diameter,
                                          );
                                        }
                                      },
                                      onPanEnd: (_) => centerDragSign.remove(i),
                                      child: CustomPaint(
                                        size: const Size(14, 12),
                                        painter: _StopHandlePainter(
                                          color: Color(gradient.colors[i]),
                                        ),
                                      ),
                                    ),
                                  );
                                }

                                if (!isRadial) {
                                  return Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      for (
                                        int i = 0;
                                        i < gradient.stops.length;
                                        i++
                                      )
                                        handle(
                                          i,
                                          center +
                                              dir *
                                                  ((gradient.stops[i] - 0.5) *
                                                      diameter),
                                          mirrorDrag: false,
                                        ),
                                    ],
                                  );
                                }
                                // 放射グラデーション：中心を軸に左右対称のハンドルを
                                // 2つずつ配置し、片方を動かすと反対側も連動する。
                                // t=0（中心そのもの）でも常に2つ重ねて表示する
                                // ことで、どちらの方向へドラッグしても意図通り
                                // 分割できるようにする。
                                return Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    for (
                                      int i = 0;
                                      i < gradient.stops.length;
                                      i++
                                    ) ...[
                                      handle(
                                        i,
                                        center + dir * (geomT(i) * radius),
                                        mirrorDrag: false,
                                      ),
                                      handle(
                                        i,
                                        center - dir * (geomT(i) * radius),
                                        mirrorDrag: true,
                                      ),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.autofillPartGradientStopDragHint,
                      style: TextStyle(
                        fontSize: 10,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          l10n.autofillPartGradientTypeLabel,
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(width: 4),
                        InfoIconTooltip(
                          message: l10n.autofillPartGradientTypeInfo,
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: AutofillGradientType.values
                          .map(
                            (t) => ChoiceChip(
                              label: Text(
                                _gradientTypeLabel(l10n, t),
                                style: const TextStyle(fontSize: 11),
                              ),
                              selected: gradient.type == t,
                              onSelected: (selected) {
                                if (selected) {
                                  setS(
                                    () => gradient = gradient.copyWith(type: t),
                                  );
                                }
                              },
                            ),
                          )
                          .toList(),
                    ),
                    if (gradient.type == AutofillGradientType.linear) ...[
                      const SizedBox(height: 8),
                      LabeledSlider(
                        label: l10n.autofillPartGradientAngleName,
                        valueText: '${gradient.angle.round()}°',
                        unit: '°',
                        wrap: true,
                        value: gradient.angle,
                        min: 0,
                        max: 359,
                        onChanged: (v) =>
                            setS(() => gradient = gradient.copyWith(angle: v)),
                      ),
                    ],
                    const SizedBox(height: 8),
                    // ぼかしの強さ：0%＝境界がはっきりした帯状、
                    // 100%＝滑らかなブレンド。
                    LabeledSlider(
                      label: l10n.autofillPartGradientFeatherName,
                      labelTrailing: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 4),
                        child: InfoIconTooltip(
                          message: l10n.autofillPartGradientFeatherInfo,
                        ),
                      ),
                      valueText: '${(gradient.feather * 100).round()}%',
                      unit: '%',
                      value: gradient.feather * 100,
                      min: 0,
                      max: 100,
                      onChanged: (v) => setS(
                        () => gradient = gradient.copyWith(feather: v / 100),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          l10n.autofillPartGradientColorLabel,
                          style: const TextStyle(fontSize: 12),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: gradient.colors.length >= 10
                              ? null
                              : () {
                                  final colors = [
                                    ...gradient.colors,
                                    0xFFFFFFFF,
                                  ];
                                  setS(
                                    () => gradient = gradient.copyWith(
                                      colors: colors,
                                      stops: _evenStops(colors.length),
                                    ),
                                  );
                                },
                          icon: const Icon(Icons.add, size: 16),
                          label: Text(
                            l10n.autofillPartGradientAddColorButton,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      l10n.autofillPartGradientDragHint,
                      style: TextStyle(
                        fontSize: 10,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // 色一覧：ドラッグで順番入れ替え、各色ごとにタップで色（不透明度
                    // 含む）変更・画像からスポイト・切り替え位置の調整・削除ができる。
                    ReorderableListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      // 手動のドラッグハンドルアイコンを行末に置いているため、
                      // 既定のドラッグハンドルは無効化する（有効のままだと
                      // 二重に表示されるバグがあった）。
                      buildDefaultDragHandles: false,
                      itemCount: gradient.colors.length,
                      // onReorderItemはnewIndexを「削除後の位置」へ調整済みで
                      // 渡すため、従来の `newIndex -= 1` 補正は不要。
                      onReorderItem: (oldIndex, newIndex) {
                        final colors = List<int>.from(gradient.colors);
                        final item = colors.removeAt(oldIndex);
                        colors.insert(newIndex, item);
                        // 位置（stops）は見た目の並び基準を保つため、色の並び替えに
                        // 合わせて均等配置へ振り直す。
                        setS(
                          () => gradient = gradient.copyWith(
                            colors: colors,
                            stops: _evenStops(colors.length),
                          ),
                        );
                      },
                      itemBuilder: (context, i) {
                        final color = Color(gradient.colors[i]);
                        return Padding(
                          key: ValueKey('grad_color_$i-${gradient.colors[i]}'),
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () => _showGradientColorPicker(
                                  context,
                                  color,
                                  (c) => setColorAt(i, c.toARGB32()),
                                ),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.outlineVariant,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              // 画像から色をスポイト（グラデーション設定内
                              // でもカラーピッカーだけでなく画像からスポイトできる）。
                              IconButton(
                                icon: const Icon(Icons.colorize, size: 16),
                                tooltip:
                                    l10n.autofillEyedropperFromThumbnailButton,
                                onPressed: () => _pickColorFromNewImage(
                                  (c) => setColorAt(i, c.toARGB32()),
                                ),
                              ),
                              // 切り替え位置はプレビュー直下の三角形ハンドルを直接
                              // ドラッグして調整する方が直感的なため、ここでは現在値の
                              // 参考表示のみ行う。
                              Expanded(
                                child: Text(
                                  l10n.autofillPartGradientStopLabel(
                                    (gradient.stops[i] * 100).round(),
                                  ),
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                ),
                                tooltip: l10n.commonDelete,
                                onPressed: gradient.colors.length <= 2
                                    ? null
                                    : () {
                                        final colors = List<int>.from(
                                          gradient.colors,
                                        )..removeAt(i);
                                        setS(
                                          () => gradient = gradient.copyWith(
                                            colors: colors,
                                            stops: _evenStops(colors.length),
                                          ),
                                        );
                                      },
                              ),
                              ReorderableDragStartListener(
                                index: i,
                                child: const Padding(
                                  padding: EdgeInsets.only(left: 4),
                                  child: Icon(Icons.drag_handle, size: 18),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(ctx, part.copyWith(gradient: null)),
                child: Text(l10n.autofillPartGradientRemoveButton),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(ctx, part.copyWith(gradient: gradient)),
                child: Text(l10n.autofillPartApplyButton),
              ),
            ],
          );
        },
      ),
    );
  }

  List<double> _evenStops(int count) {
    if (count <= 1) return const [0.0];
    return List.generate(count, (i) => i / (count - 1));
  }

  /// 塗り色（単色・グラデーションいずれも）のリアルタイムプレビュー。
  /// チェッカー柄の背景に、不透明度を反映した状態で重ねて表示することで、
  /// 不透明度スライダーを動かした時にプレビューでも分かるようにする。
  /// 線画色プレビュー用に、線画の実際の色（塗り色プレビューだけでなく
  /// 線画色も）を計算する。
  /// autofill_engine.dartのrecolorLineart/_traceAdjustColorと同じロジック
  /// （色トレス・線画馴染ませの基準は塗り色）をHSLColorで再現している。
  /// グラデーション塗りの場合、線画色プレビューは代表色として先頭の色を
  /// 使う（実際の塗りは位置によって連続的に変化するが、小さなスウォッチ
  /// では代表色1色で十分なため）。
  Color _lineColorFor(AutofillPart p) {
    switch (p.lineColorMode) {
      case AutofillLineColorMode.specified:
        return Color(p.lineColor);
      case AutofillLineColorMode.sameAsFill:
        return p.gradient != null
            ? Color(p.gradient!.colors.first)
            : Color(p.color);
      case AutofillLineColorMode.traceAdjust:
        final base = p.gradient != null
            ? Color(p.gradient!.colors.first)
            : Color(p.color);
        final hsl = HSLColor.fromColor(base);
        var newHue = (hsl.hue + p.traceHue) % 360;
        if (newHue < 0) newHue += 360;
        final newSat = (hsl.saturation + p.traceSaturation / 100).clamp(
          0.0,
          1.0,
        );
        final newLight = (hsl.lightness + p.traceLightness / 100).clamp(
          0.0,
          1.0,
        );
        return HSLColor.fromAHSL(1.0, newHue, newSat, newLight).toColor();
    }
  }

  Widget _fillPreview(AutofillPart p, {double height = 40}) {
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: const _CheckerboardPainter()),
          Opacity(
            opacity: p.opacity / 100,
            child: p.gradient == null
                ? ColoredBox(color: Color(p.color))
                // プレビュー枠の実際の縦横比（LayoutBuilderで取得）を
                // _previewGradient()へ渡し、角度の見た目を実際の塗り結果と
                // 一致させる（枠の縦横比を考慮しないと、正方形でない枠では
                // 角度が実際より歪んで見えてしまうため）。
                : LayoutBuilder(
                    builder: (context, constraints) => DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: _previewGradient(
                          p.gradient!,
                          constraints.maxWidth,
                          height,
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// 縁取り設定のプレビュー：塗り色の丸みを帯びた見本図形へ、現在の
  /// 縁取り色・太さを縁として重ねて表示する（自動塗りエンジン本体の
  /// 計算とは独立した簡易表示）。極端に太い値を指定してもプレビュー枠に
  /// 収まるよう、表示上の太さのみ上限を設けている（実際の縁取り太さは
  /// 上限なくそのまま反映される）。
  Widget _outlinePreview(AutofillPart p) {
    final displayWidth = p.outlineWidth.clamp(1, 16).toDouble();
    return Container(
      height: 48,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: const _CheckerboardPainter()),
          Center(
            child: Container(
              width: 72,
              height: 28,
              decoration: BoxDecoration(
                color: Color(p.color),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Color(p.outlineColor),
                  width: displayWidth,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The editor's circular sample spans the marked diameter. The rectangular
  /// swatch uses the projection of its bounds, like the filled artwork.
  Gradient _previewGradient(
    AutofillGradient g,
    double w,
    double h, {
    bool circular = false,
  }) {
    switch (g.type) {
      case AutofillGradientType.linear:
        final expanded = _expandForFeather(g.colors, g.stops, g.feather);
        final rad = g.angle * math.pi / 180;
        final dx = math.cos(rad);
        final dy = math.sin(rad);
        final extent = circular ? w : w * dx.abs() + h * dy.abs();
        final ax = extent * dx / w;
        final ay = extent * dy / h;
        return LinearGradient(
          begin: Alignment(-ax, -ay),
          end: Alignment(ax, ay),
          colors: expanded.colors,
          stops: expanded.stops,
        );
      case AutofillGradientType.radialCenterOut:
      case AutofillGradientType.radialOutCenter:
        final reversed = g.type == AutofillGradientType.radialOutCenter;
        final colors = reversed ? g.colors.reversed.toList() : g.colors;
        final stops = reversed
            ? g.stops.reversed.map((stop) => 1 - stop).toList()
            : g.stops;
        final expanded = _expandForFeather(colors, stops, g.feather);
        final cx = circular ? 0.5 : g.centerX;
        final cy = circular ? 0.5 : g.centerY;
        final dx = w * math.max(cx.abs(), (1 - cx).abs());
        final dy = h * math.max(cy.abs(), (1 - cy).abs());
        final radius = circular
            ? 0.5
            : math.sqrt(dx * dx + dy * dy) / math.min(w, h);
        return RadialGradient(
          center: Alignment(cx * 2 - 1, cy * 2 - 1),
          radius: radius,
          stops: expanded.stops,
          colors: expanded.colors,
        );
    }
  }

  /// ぼかしの強さ（0.0〜1.0）を反映した表示用の色・stops列を生成する
  /// （autofill_engine.dartの_sampleGradientと同じアルゴリズムを、
  /// Flutter Gradientが扱える離散stops列へ展開したもの）。
  ({List<Color> colors, List<double> stops}) _expandForFeather(
    List<int> colorsInt,
    List<double> stopsIn,
    double feather,
  ) {
    if (colorsInt.length < 2) {
      return (colors: colorsInt.map(Color.new).toList(), stops: stopsIn);
    }
    // 100%（最大）は隣の色の端まで完全に混ざり切る、元のstopsそのままの
    // 単純な線形補間にする。帯計算を経由しないため誤差なく確実に端まで
    // 混ざる。
    if (feather.clamp(0.0, 1.0) >= 0.999) {
      return (colors: colorsInt.map(Color.new).toList(), stops: stopsIn);
    }
    final outColors = <Color>[];
    final outStops = <double>[];
    void addPoint(double stop, Color color) {
      if (outStops.isNotEmpty && stop <= outStops.last) {
        stop = outStops.last + 0.0001;
      }
      outStops.add(stop.clamp(0.0, 1.0));
      outColors.add(color);
    }

    addPoint(stopsIn.first, Color(colorsInt.first));
    for (int i = 0; i < colorsInt.length - 1; i++) {
      final s0 = stopsIn[i], s1 = stopsIn[i + 1];
      final mid = (s0 + s1) / 2;
      final halfBand = (s1 - s0) / 2 * feather.clamp(0.0, 1.0);
      addPoint(mid - halfBand, Color(colorsInt[i]));
      addPoint(mid + halfBand, Color(colorsInt[i + 1]));
    }
    addPoint(stopsIn.last, Color(colorsInt.last));
    return (colors: outColors, stops: outStops);
  }

  /// パーツの塗り色・線画色・グラデーション色の選択に共通利用するカラー
  /// ピッカー。アプリ全体と同じHSVホイール／RGB／HEX／最近使った色／
  /// ユーザーパレットを備えたColorPickerPanelを使う。
  void _showColorPickerFor(
    BuildContext context,
    Color initial,
    ValueChanged<Color> onChanged,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: typingDialogInsetPadding(
          ctx,
          usual: const EdgeInsets.all(16),
        ),
        child: ColorPickerPanel(
          currentColor: initial,
          onColorChanged: onChanged,
          onClose: () => Navigator.pop(ctx),
        ),
      ),
    );
  }

  /// グラデーション設定内の色スウォッチ専用のカラーピッカー。変更が
  /// 保持されるか破棄されるか明確になるよう、通常のColorPickerPanel
  /// （[_showColorPickerFor]）とは異なり上部の閉じるボタンは表示せず、
  /// グラデーション設定本体と同じ「キャンセル・適用」ボタンを下部に
  /// 常設する。調整中はプレビューだけ更新し、キャンセルなら破棄・
  /// 適用を押して初めて[onApply]（グラデーションの当該色）へ反映する。
  void _showGradientColorPicker(
    BuildContext context,
    Color initial,
    ValueChanged<Color> onApply,
  ) {
    final l10n = AppLocalizations.of(context)!;
    var working = initial;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: typingDialogInsetPadding(
          ctx,
          usual: const EdgeInsets.all(16),
        ),
        // ColorPickerPanel自体は最大680px・内部スクロール済みだが、下に
        // 「キャンセル・適用」ボタンのCardを追加した分だけ通常のカラー
        // ピッカーより全体が縦に長くなり、画面の低い端末（横画面や
        // 小型端末）では画面外へはみ出してボトムオーバーフローになって
        // いた。全体をSingleChildScrollViewで包み、画面に収まらない
        // 場合は縦スクロールできるようにして防ぐ。
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ColorPickerPanel(
                currentColor: initial,
                showCloseBar: false,
                onColorChanged: (c) => working = c,
                onClose: () {},
              ),
              const SizedBox(height: 8),
              MenuCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(l10n.commonCancel),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          onApply(working);
                          Navigator.pop(ctx);
                        },
                        child: Text(l10n.autofillPartApplyButton),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _gradientTypeLabel(AppLocalizations l10n, AutofillGradientType t) =>
      switch (t) {
        AutofillGradientType.linear => l10n.autofillGradientTypeLinear,
        AutofillGradientType.radialCenterOut =>
          l10n.autofillGradientTypeRadialCenterOut,
        AutofillGradientType.radialOutCenter =>
          l10n.autofillGradientTypeRadialOutCenter,
      };
}

/// 不透明度プレビュー用のチェッカー柄背景（不透明度を変更した際
/// にプレビューでも分かりやすく変化するようにする）。
class _CheckerboardPainter extends CustomPainter {
  const _CheckerboardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 6.0;
    final light = Paint()..color = const Color(0xFFCCCCCC);
    final dark = Paint()..color = const Color(0xFF999999);
    canvas.drawRect(Offset.zero & size, light);
    for (double y = 0; y < size.height; y += cell) {
      for (double x = 0; x < size.width; x += cell) {
        final isDark = ((x / cell).floor() + (y / cell).floor()) % 2 == 0;
        if (isDark) {
          canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), dark);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CheckerboardPainter oldDelegate) => false;
}

/// グラデーションの切り替え位置（stops）を表す三角形ハンドル（
/// プレビュー直下でドラッグして直接位置調整できるようにする）。
class _StopHandlePainter extends CustomPainter {
  final Color color;
  const _StopHandlePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = ThemeService.activeColorScheme.onSurface.withValues(
          alpha: 0.54,
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _StopHandlePainter oldDelegate) =>
      oldDelegate.color != color;
}
