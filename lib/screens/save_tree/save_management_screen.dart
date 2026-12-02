import 'package:niarim/services/theme_service.dart';

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/signal_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/project.dart';
import '../../models/save_node.dart';
import '../../services/project_service.dart';
import '../../services/save_tree_service.dart';
import '../../widgets/confirm_delete.dart';
import '../../utils/app_error_reporter.dart';
import '../../widgets/dispose_on_unmount.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/help_button.dart';
import '../../widgets/menu_surface.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/projects_load_failure_notice.dart';
import '../../widgets/responsive.dart';
import '../../widgets/typing_dialog_inset.dart';
import 'save_tree_screen.dart';
import 'widgets/save_then_return.dart';
import 'widgets/autosave_list.dart';
import 'widgets/save_restore_dialog.dart';
import 'widgets/save_thumbnail_capture.dart';
import 'widgets/save_delete_feedback.dart';
import 'widgets/save_display_name.dart';
import 'widgets/save_list_feedback.dart';
import 'widgets/save_rename_button.dart';
import 'widgets/save_screen_app_bar.dart';
import 'widgets/save_slot_title.dart';
import '../../config/font_fallback.dart';
import '../../utils/file_failure_reason.dart';
import '../../widgets/icon_notice.dart';

export 'save_tree_screen.dart' show SaveTreeEntryMode, parseSaveTreeEntryMode;

class SaveManagementScreen extends StatelessWidget {
  final String projectId;
  final SaveTreeEntryMode entryMode;

  /// Opens on the automatic saves (from the dialog of a work restored from
  /// one) instead of the manual saves.
  final bool startWithAutosaves;

  /// キャンバス・タイムラインの「保存して戻る」から開いた（保存のダイアログに
  /// 「保存して戻る」も出し、保存したらこの画面を閉じる）。
  final bool returnAfterSave;

  const SaveManagementScreen({
    super.key,
    required this.projectId,
    this.entryMode = SaveTreeEntryMode.quickSave,
    this.startWithAutosaves = false,
    this.returnAfterSave = false,
  });

  @override
  Widget build(BuildContext context) {
    final saveService = context.watch<SaveTreeService>();
    final Widget screen = saveService.isTreeMode
        ? SaveTreeScreen(
            projectId: projectId,
            entryMode: entryMode,
            startWithAutosaves: startWithAutosaves,
          )
        : _GameStyleSlotScreen(
            projectId: projectId,
            startWithAutosaves: startWithAutosaves,
          );
    return returnAfterSave ? SaveThenReturnScope(child: screen) : screen;
  }
}

class _GameStyleSlotScreen extends StatefulWidget {
  final String projectId;
  final bool startWithAutosaves;

  const _GameStyleSlotScreen({
    required this.projectId,
    this.startWithAutosaves = false,
  });

  @override
  State<_GameStyleSlotScreen> createState() => _GameStyleSlotScreenState();
}

class _GameStyleSlotScreenState extends State<_GameStyleSlotScreen> {
  String get projectId => widget.projectId;
  late bool _showAutosaves = widget.startWithAutosaves;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final saveService = context.watch<SaveTreeService>();
    // スロット番号→ノードの対応表を1回だけ作る（行ごとの線形探索を避ける）。
    final bySlot = <int, SaveNode>{
      for (final n in saveService.getNodes(projectId))
        if (n.slotIndex >= 0) n.slotIndex: n,
    };

    return Scaffold(
      appBar: AppBar(
        title: SaveScreenTitle(
          _showAutosaves
              ? l10n.helpAutoSaveTitle
              : l10n.saveTreeScreenTitleSlot,
        ),
        actions: [
          HelpButton(topic: _showAutosaves ? '自動保存' : 'セーブスロット'),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          SaveSourcePicker(
            showAutosaves: _showAutosaves,
            onChanged: (show) => setState(() => _showAutosaves = show),
            trailing: _showAutosaves
                ? null
                : const SaveModeMenu(isTreeMode: false),
          ),
          // 保存の一覧を読めなかった：空に見えるスロットにも保存があるかも
          // しれない（「保存データなし」とは言わない）。
          if (!_showAutosaves && saveService.saveListUnreadable(projectId))
            ProjectsLoadFailureNotice(
              key: const Key('saveListLoadFailed'),
              message: l10n.saveTreeLoadFailedSnackbar,
              onRetry: () => saveService.retryReadList(projectId),
            ),
          Expanded(
            child: _showAutosaves
                ? AutosaveList(projectId: projectId)
                : desktopCentered(
                    context,
                    // スロットは1枚の面（メニューの背景色・細い線・角16、
                    // 影なし）に並べ、行の間は細い線で分ける（以前はスロット
                    // ごとに影と枠の付いたカードを隙間を空けて積み、保存の
                    // あるスロットだけ影が付いていた）。行は今までどおり
                    // 見える分だけ作る。
                    CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          sliver: DecoratedSliver(
                            decoration: _slotSheetDecoration(context),
                            sliver: SliverList.separated(
                              itemCount: saveService.slotMax,
                              separatorBuilder: (context, _) => const Divider(
                                height: 1,
                                thickness: 1,
                                indent: GroupedSheet.rowInset,
                                endIndent: GroupedSheet.rowInset,
                              ),
                              itemBuilder: (context, slotIndex) {
                                final node = bySlot[slotIndex];
                                return _GameSaveSlotTile(
                                  key: ValueKey('manual-save-slot-$slotIndex'),
                                  isFirst: slotIndex == 0,
                                  isLast: slotIndex == saveService.slotMax - 1,
                                  projectId: projectId,
                                  slotIndex: slotIndex,
                                  memo: saveService.slotDisplayMemoOf(
                                    projectId,
                                    slotIndex,
                                  ),
                                  node: node,
                                  listUnread: saveService.saveListUnreadable(
                                    projectId,
                                  ),
                                  // メモ＋ペン＝書き込み、ノート＝読み込み、ゴミ箱＝削除。
                                  // 3つを全スロットへ常に出し、使えない操作は無効化して
                                  // 見せる（空スロットは読み込み・削除ができない、
                                  // 読み込みは確認してから行う）。
                                  onWrite: () => _writeToSlot(
                                    context,
                                    saveService,
                                    slotIndex,
                                    node,
                                  ),
                                  onLoad: node == null
                                      ? null
                                      : () => _confirmAndRestore(
                                          context,
                                          saveService,
                                          node,
                                        ),
                                  onDelete: node == null
                                      ? null
                                      : () => _deleteSlot(
                                          context,
                                          saveService,
                                          node,
                                        ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// メモ＋ペン（書き込み）。空スロットはそのまま保存ダイアログ、既存データが
  /// あるスロットはサムネイルと保存日時を見せた上書き確認を挟む。
  Future<void> _writeToSlot(
    BuildContext context,
    SaveTreeService saveService,
    int slotIndex,
    SaveNode? node,
  ) async {
    if (node == null) {
      _showSaveDialog(context, saveService, slotIndex, null);
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        // 狭い画面では左右の空きを縮め、スロットの題の語を途中で折らない。
        // サムネイルを題の上に置くと高くなるので、入らなければスクロールする。
        insetPadding: dialogInsetPadding(ctx),
        scrollable: true,
        title: Text(l10n.saveTreeOverwriteAction),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 韓国語の語は、1行に入れば途中で折らない。
            messageText(l10n.saveTreeOverwriteConfirmBody),
            const SizedBox(height: 14),
            _SlotConfirmationSummary(slotIndex: slotIndex, node: node),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          // 上書きすると前の保存は戻せないので、取り消せない操作の塗り（警告色）。
          FilledButton(
            style: warningFilledButtonStyle(ctx),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonOk),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      _showSaveDialog(context, saveService, slotIndex, node);
    }
  }

  /// ゴミ箱（削除）。
  Future<void> _deleteSlot(
    BuildContext context,
    SaveTreeService saveService,
    SaveNode node,
  ) async {
    if (!await confirmDelete(
      context,
      itemName: slotSaveName(
        AppLocalizations.of(context)!,
        saveService.slotDisplayMemoOf(projectId, node.slotIndex),
        node.slotIndex,
      ),
    )) {
      return;
    }
    if (!context.mounted) return;
    await deleteSaveWithFeedback(context, saveService, projectId, node.id);
  }

  void _showSaveDialog(
    BuildContext context,
    SaveTreeService saveService,
    int slotIndex,
    SaveNode? existing,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final commentController = TextEditingController(
      text:
          givenSaveName(saveService.slotDisplayMemoOf(projectId, slotIndex)) ??
          '',
    );
    var saving = false;
    String? failure;
    // 「保存して戻る」から開いた画面では、保存した後にこの画面を閉じる。
    final offerReturn = SaveThenReturnScope.of(context);
    var andReturn = false;
    // メモの欄のEnterで押す「保存」ボタン（保存中は押せないので何もしない）。
    final saveButton = GlobalKey();
    showDialog<void>(
      context: context,
      // 保存中はボタンをスピナー表示にするため、ダイアログ内で状態を持つ。
      barrierDismissible: false,
      builder: (ctx) => DisposeOnUnmount(
        controller: commentController,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            // 小さい画面・大きな文字では、開いてすぐ出るキーボードの上に、
            // 打っている欄が見えるようにスクロールする。
            scrollable: true,
            // キーボードが開いている間は、ダイアログの上下に余白を取らない。
            // 狭い画面では左右の空きを縮め、題・ボタンの語を途中で折らない。
            insetPadding: typingDialogInsetPadding(ctx),
            title: Text(l10n.saveTreeSlotSaveDialogTitle(slotIndex + 1)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (existing != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    // 韓国語の語は、1行に入れば途中で折らない。
                    child: messageText(
                      l10n.saveTreeSlotOverwriteWarning(
                        formatSaveTime(
                          existing.savedAt,
                          AppLocalizations.of(context)!.localeName,
                        ),
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: ThemeService.activeColorScheme.tertiary,
                      ),
                    ),
                  ),
                TextField(
                  controller: commentController,
                  // 開いたらすぐ打てるように（クリックする前に打った字が
                  // どこにも入らなかった）。Enterで保存する。
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  // 保存を始めた後のEnter（次の画面を描く前の2回目も）は何もしない。
                  onSubmitted: (_) {
                    if (saving) return;
                    // 主の操作（「保存して戻る」を出すときはそれ）を押す。
                    if (offerReturn) andReturn = true;
                    (saveButton.currentWidget as FilledButton?)?.onPressed
                        ?.call();
                  },
                  // Enterで欄からフォーカスを外さない（保存できなかったとき、
                  // 続けて打った字がどこにも入らない）。
                  onEditingComplete: () {},
                  decoration: InputDecoration(
                    labelText: l10n.saveTreeCommentLabel,
                    hintText: l10n.saveTreeCommentHint,
                    // 入らないヒントは行を増やして全部出す（1行の欄のままだと、
                    // 仏語・文字2倍で「ex. : Arrière-plan…」と切れた）。
                    hintMaxLines: 4,
                  ),
                ),
                if (failure != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: IconNotice.warning(
                      failure!,
                      key: const Key('saveSlotDialogFailure'),
                      fontSize: 12,
                      liveRegion: true,
                    ),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                key: saveButton,
                style: offerReturn ? quietSaveButtonStyle(ctx) : null,
                // 保存はキャンバス全体の合成＋PNG化＋アーカイブ書き込みを伴い、
                // 大きなキャンバスでは数秒かかる。その間ボタンを押せたままに
                // すると同じスロットへの保存が二重に走り、同じファイルを
                // 同時に書き換えてしまうため、実行中は無効化する。
                onPressed: saving
                    ? null
                    : () async {
                        final ps = context.read<ProjectService>();
                        Project? project;
                        for (final candidate in ps.projects) {
                          if (candidate.id == projectId) {
                            project = candidate;
                            break;
                          }
                        }
                        if (project == null) {
                          if (ctx.mounted) Navigator.pop(ctx);
                          return;
                        }
                        setDialogState(() => saving = true);
                        // 保存中に端末の「戻る」でダイアログを閉じても失敗を
                        // 知らせられるように、画面の知らせの出し先を先に取る。
                        final messenger = ScaffoldMessenger.of(context);
                        // 押したときに見せていたスロットの中身で保存する
                        // （保存している間に一覧を読めても、確かめていない
                        // 保存は消さない）。
                        final slotSave = saveService.beginSlotSave(
                          projectId,
                          slotIndex,
                          replacing: existing?.id,
                        );
                        // 保存はディスク書き込み・画像合成を伴うため失敗し得る
                        // （空き容量不足・ファイル書き込み失敗など）。以前は
                        // try/catchが無く、失敗すると例外が非同期の外へ抜けて
                        // ダイアログが閉じないまま何の表示も出ず、ユーザーには
                        // 「押しても何も起きない／画面がおかしくなる」と
                        // しか見えなかった。失敗を必ず画面へ出す。
                        try {
                          final thumbnail = await _generateThumbnail(
                            ps,
                            projectId,
                          );
                          await saveService.saveToSlot(
                            projectId: projectId,
                            slotIndex: slotIndex,
                            project: project,
                            scenes: ps.scenesOf(projectId),
                            tileManager: ps.tileManagerOf(projectId),
                            comment: givenSaveName(commentController.text),
                            thumbnailPngBytes: thumbnail,
                            intent: slotSave,
                          );
                          final kept = await saveService.setSlotMemo(
                            projectId,
                            slotIndex,
                            commentController.text,
                          );
                          // 閉じるのは自分のダイアログが一番上のときだけ（保存中に
                          // 戻るで閉じていたら、下の画面を閉じない）。
                          if (ctx.mounted &&
                              (ModalRoute.of(ctx)?.isCurrent ?? false)) {
                            Navigator.pop(ctx);
                            // 「保存して戻る」：保存の画面も閉じる（開いた
                            // キャンバス・タイムラインが一覧へ戻る）。
                            if (andReturn && context.mounted) {
                              Navigator.of(context).maybePop();
                            }
                          }
                          // 保存の一覧を読めていないので、メモ（打った
                          // コメント）は次の起動に残らないかもしれない
                          // （メモの欄と同じく知らせる）。
                          if (!kept && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  saveListProblemText(
                                    l10n,
                                    saveService,
                                    projectId,
                                  ),
                                ),
                              ),
                            );
                          }
                        } catch (e, st) {
                          AppErrorReporter.record(e, st);
                          andReturn = false;
                          // 開いたまま失敗を出す（閉じると打ったコメントが
                          // 消え、もう一度試すには打ち直すしかなかった）。
                          if (ctx.mounted &&
                              (ModalRoute.of(ctx)?.isCurrent ?? false)) {
                            setDialogState(() {
                              saving = false;
                              failure = l10n.saveTreeSaveFailedSnackbar(
                                fileFailureReason(l10n, e),
                              );
                            });
                          } else {
                            // 保存中に戻るでダイアログを閉じていた：画面に出す
                            // （以前は記録にだけ残り、誰にも知らされなかった）。
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  l10n.saveTreeSaveFailedSnackbar(
                                    fileFailureReason(l10n, e),
                                  ),
                                ),
                              ),
                            );
                          }
                        } finally {
                          slotSave.end();
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.commonSave),
              ),
              if (offerReturn)
                saveAndReturnButton(
                  ctx,
                  onPressed: saving
                      ? null
                      : () {
                          andReturn = true;
                          (saveButton.currentWidget as FilledButton?)?.onPressed
                              ?.call();
                        },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmAndRestore(
    BuildContext context,
    SaveTreeService saveService,
    SaveNode node,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final name = slotSaveName(
      l10n,
      saveService.slotDisplayMemoOf(projectId, node.slotIndex),
      node.slotIndex,
    );
    final data = await confirmSavedVersion(
      context,
      projectId: projectId,
      name: name,
      time: formatSaveTime(node.savedAt, l10n.localeName),
      slotLabel: l10n.saveTreeSlotLabel(node.slotIndex + 1),
      read: () => saveService.loadNode(projectId, node.id),
    );
    if (!context.mounted || data == null) return;

    context.read<ProjectService>().useSavedVersion(projectId, data);
    // 今の作品はこの保存から続く（ツリー方式へ替えたとき、次の保存はこの
    // 保存の続きになる。以前は最後に保存したスロットのままで、読み込んだ
    // 保存とは別の保存の下に付いた）。
    saveService.markCurrentNode(projectId, node.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.saveTreeRestoredSnackbar(name)),
        // Shared SnackBarThemeData already removes the thick shadow.
        // Keep this intentionally smaller corner radius.
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

/// 書き込み／読み込み確認ダイアログで対象セーブを取り違えないための要約。
/// サムネイル、スロット名、コメント、保存日時を同時に見せる。
class _SlotConfirmationSummary extends StatelessWidget {
  final int slotIndex;
  final SaveNode node;

  const _SlotConfirmationSummary({required this.slotIndex, required this.node});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      // スロットの題は語と番号を1つのかたまりにし、題・メモの語がサムネイルの
      // 横に入らない幅では、サムネイルを上に置いて題・メモ・日時を要約の幅
      // いっぱいで出す（横のままだと、仏語・320px・文字2倍で「Emplacemen /
      // t 1」と折れた）。1つの保存の要約なので、出す文の語で決める。
      child: ActionBesideOrBelow(
        actionFirst: true,
        gap: 12,
        spacing: 10,
        action: _SlotThumbnail(node: node, size: 68),
        text: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KeepTogetherText(
              l10n.saveTreeSlotLabel(slotIndex + 1),
              keep: [l10n.saveTreeSlotLabel(slotIndex + 1)],
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 3),
            Text(
              slotSaveName(
                l10n,
                context.watch<SaveTreeService>().slotDisplayMemoOf(
                  node.projectId,
                  slotIndex,
                ),
                slotIndex,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            // スロットの行の日時と同じく、韓国語の語（「오전」）を途中で
            // 折らない（320px・文字2倍で「오 / 전」と折れた）。
            messageText(
              formatSaveTime(
                node.savedAt,
                AppLocalizations.of(context)!.localeName,
              ),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// セーブスロット1件ぶんの行。
///
/// 以前は行をタップするとボトムシートが開き、その中の
/// Three explicit actions are available for every slot. A phone-sized row
/// moves the controls beneath the preview, preserving readable names while
/// providing separated, at least 56dp-wide touch targets.
/// スロットを載せる面（[GroupedSheet]と同じ：メニューの背景色・細い線・角16）。
BoxDecoration _slotSheetDecoration(BuildContext context) {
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

class _GameSaveSlotTile extends StatelessWidget {
  final String projectId;
  final int slotIndex;
  final String? memo;
  final SaveNode? node;
  final VoidCallback onWrite;
  final VoidCallback? onLoad;
  final VoidCallback? onDelete;

  /// 保存の一覧を読めなかった（空に見えても保存があるかもしれないので、
  /// 「保存データなし」と言わない）。
  final bool listUnread;

  /// 面の最初・最後の行（押したときの色を面の角の丸みの中に限る）。
  final bool isFirst;
  final bool isLast;

  const _GameSaveSlotTile({
    super.key,
    this.isFirst = false,
    this.isLast = false,
    required this.projectId,
    required this.slotIndex,
    required this.memo,
    required this.node,
    this.listUnread = false,
    required this.onWrite,
    required this.onLoad,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // The row is on the sheet: the colours are the menu surface's (this
    // context is outside the MenuSurface below).
    final scheme = menuSurfaceScheme(context);
    final hasData = node != null;

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SlotActionButton(
          icon: Icons.edit_note,
          tooltip: l10n.saveTreeSlotWriteTooltip,
          color: scheme.onSurfaceVariant,
          onPressed: onWrite,
        ),
        const SizedBox(width: 8),
        _SlotActionButton(
          icon: Icons.menu_book_outlined,
          tooltip: l10n.saveTreeSlotLoadTooltip,
          color: scheme.onSurfaceVariant,
          onPressed: onLoad,
        ),
        const SizedBox(width: 8),
        // 削除の印にも差し色を付けない（確かめのダイアログで止める）。
        _SlotActionButton(
          icon: Icons.delete_outline,
          tooltip: l10n.saveTreeSlotDeleteTooltip,
          color: scheme.onSurfaceVariant,
          onPressed: onDelete,
        ),
      ],
    );

    const corner = Radius.circular(GroupedSheet.radius);
    return MenuSurface(
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.vertical(
          top: isFirst ? corner : Radius.zero,
          bottom: isLast ? corner : Radius.zero,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          // The full row still opens the overwrite confirmation.
          onTap: onWrite,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 530;
              final details = Row(
                children: [
                  // スロットの題（語と番号を1つのかたまりにした「Emplacement
                  // 1」）がサムネイルの横に入らない幅では、サムネイルを上に
                  // 置き、題・メモ・日時を行の幅いっぱいで出す（横のままだと、
                  // 仏語・320px・文字2倍で「Emplacemen / t 1」と折れた）。
                  // どのスロットも同じ並べ方になるよう、いちばん大きい番号の
                  // 題の幅で決める。
                  Expanded(
                    child: ActionBesideOrBelow(
                      actionFirst: true,
                      gap: 12,
                      spacing: 9,
                      minTextWidth: widestSlotTitleWidth(
                        context,
                        localizedHeadingStyle(context, _slotTitleStyle),
                      ),
                      action: _SlotThumbnail(
                        node: node,
                        size: 60,
                        listUnread: listUnread,
                      ),
                      text: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          KeepTogetherText(
                            l10n.saveTreeSlotLabel(slotIndex + 1),
                            keep: [l10n.saveTreeSlotLabel(slotIndex + 1)],
                            style: localizedHeadingStyle(
                              context,
                              _slotTitleStyle,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                fit: FlexFit.loose,
                                // 空白だけのメモ（前の版で付けたもの）は
                                // メモが無いのと同じに出す。
                                child: givenSaveName(memo) != null
                                    // 利用者のメモは1行で省略する。
                                    ? Text(
                                        givenSaveName(memo)!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: hasData
                                              ? scheme.onSurface
                                              : scheme.onSurfaceVariant,
                                        ),
                                      )
                                    // アプリの文（「保存データなし」等）は切らずに
                                    // 折り返す（中国語の字の広い書体・大きな文字で
                                    // 「…」と切れた）。韓国語の語は、1行に入れば
                                    // 途中で折らない（「저장 데이터 없 / 음」と
                                    // 折れた）。
                                    : messageText(
                                        hasData
                                            ? l10n.saveTreeSlotLabel(
                                                slotIndex + 1,
                                              )
                                            : listUnread
                                            ? ''
                                            : l10n.saveTreeNoDataLabel,
                                        style: TextStyle(
                                          color: hasData
                                              ? scheme.onSurface
                                              : scheme.onSurfaceVariant,
                                        ),
                                      ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(left: 2),
                                child: SaveSlotMemoButton(
                                  projectId: projectId,
                                  slotIndex: slotIndex,
                                  initialMemo: givenSaveName(memo) ?? '',
                                ),
                              ),
                            ],
                          ),
                          if (hasData) ...[
                            const SizedBox(height: 3),
                            messageText(
                              formatSaveTime(
                                node!.savedAt,
                                AppLocalizations.of(context)!.localeName,
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ] else if (memo?.isNotEmpty == true &&
                              !listUnread) ...[
                            const SizedBox(height: 3),
                            messageText(
                              l10n.saveTreeNoDataLabel,
                              style: TextStyle(
                                fontSize: 13,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (!stacked) ...[const SizedBox(width: 16), actions],
                ],
              );
              return Container(
                constraints: const BoxConstraints(minHeight: 82),
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: stacked
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          details,
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerRight,
                            child: actions,
                          ),
                        ],
                      )
                    : details,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SlotActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onPressed;

  const _SlotActionButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    // 面の中の操作は下地も枠も付けない（以前は56pxの灰色の塗り＋枠で、
    // 押せる書き込みだけ塗りがあり、押せない読み込み・削除は塗りが無く
    // 選んでいるように見えた）。押せないときは印を無効の色にする。
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      iconSize: 24,
      icon: Icon(
        icon,
        color: enabled ? color : Theme.of(context).disabledColor,
      ),
    );
  }
}

class _SlotThumbnail extends StatelessWidget {
  final SaveNode? node;
  final double size;

  /// 保存の一覧を読めなかった：空に見えても保存があるかもしれないので、
  /// 「＋」（ここへ保存）ではなく、読めなかった印を出す。
  final bool listUnread;

  const _SlotThumbnail({
    required this.node,
    required this.size,
    this.listUnread = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final path = node?.thumbnailPath;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: path == null
          ? Icon(
              node == null
                  ? (listUnread ? Icons.folder_off_outlined : Icons.add)
                  : Icons.image_outlined,
              color: scheme.onSurfaceVariant,
            )
          : Image.file(
              File(path),
              fit: BoxFit.contain,
              // 保存済みサムネイルは長辺200px。ここでの表示は58pxなので、
              // 表示画素数に合わせてデコードして画像キャッシュを節約する。
              cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                  .round(),
              errorBuilder: (_, _, _) =>
                  Icon(Icons.image_outlined, color: scheme.onSurfaceVariant),
            ),
    );
  }
}

Future<Uint8List?> _generateThumbnail(ProjectService ps, String projectId) =>
    captureSaveThumbnail(ps, projectId);

/// スロットの題の書式（見出しの書体）。
const _slotTitleStyle = TextStyle(fontWeight: FontWeight.w700);
