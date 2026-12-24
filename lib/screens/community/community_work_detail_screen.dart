import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'community_screen.dart' show openCommunityTagSearch;

import 'package:url_launcher/url_launcher.dart';

import '../../config/signal_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/community_work.dart';
import '../../services/community_local_video_store.dart';
import '../../services/community_preview_service.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/api/community_api.dart';
import '../../services/api/niarim_api_exception.dart';
import 'widgets/community_local_video_player.dart';
import 'widgets/community_playback_status_view.dart';
import 'widgets/community_video_play_facade.dart';
import 'widgets/community_youtube_player.dart';
import 'widgets/community_work_description.dart';
import 'widgets/community_youtube_comments_section.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/action_beside_or_below.dart';
import '../../widgets/icon_notice.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/dispose_on_unmount.dart';
import '../../widgets/ad_banner_mock_widget.dart';
import '../../widgets/responsive.dart';
import 'community_author_works_screen.dart';
import 'community_error_text.dart';
import 'community_moderation.dart';
import 'community_edit_feedback.dart';
import '../../config/font_fallback.dart';
import '../../config/accent_text_theme.dart';

import 'package:intl/intl.dart';

import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/first_that_fits.dart';
import '../../widgets/typing_dialog_inset.dart';
import 'widgets/community_toggle_colors.dart';
import 'widgets/community_work_counts.dart';
import '../../widgets/drag_handle_bar.dart';
import '../../widgets/fallback_back_button.dart';

/// 作品詳細画面（別ルート、`/community/work/:id`）。
/// 横画面フローティングプレビューの「詳細へ」と縦画面の詳細情報アイコンは
/// どちらもこの同一画面へ遷移する。YouTube統計に加えて、投稿元NIARIM
/// プロジェクトのFPS・フレーム数・制作時間・制作日時・キャンバスサイズも
/// 同じ画面で確認できる。
enum _TagAction { search, edit, delete, toggleLock }

class CommunityWorkDetailScreen extends StatefulWidget {
  final String workId;

  /// The details without their own player, app bar and screen, scrolled by
  /// [scrollController]: the portrait mode's "work description" sheet, so
  /// portrait mode offers every piece of information and every action this
  /// screen does (the video already plays above the sheet).
  final bool embedded;
  final ScrollController? scrollController;

  const CommunityWorkDetailScreen({super.key, required this.workId})
    : embedded = false,
      scrollController = null;

  const CommunityWorkDetailScreen.embedded({
    super.key,
    required this.workId,
    required this.scrollController,
  }) : embedded = true;

  @override
  State<CommunityWorkDetailScreen> createState() =>
      _CommunityWorkDetailScreenState();
}

class _CommunityWorkDetailScreenState extends State<CommunityWorkDetailScreen> {
  static const double _minPreviewHeight = 200;
  static const double _defaultPreviewHeight = 220;

  /// つまみで変えた再生欄の高さ。nullの間は画面と作品に合わせた
  /// 初期値（[_defaultPreviewHeightFor]）を使う。
  double? _previewHeight;

  /// The grip drag: the height it started from and how far the finger has
  /// moved since, so the grip stays under the finger past a limit and back.
  double _previewDragFrom = 0;
  double _previewDragBy = 0;
  bool _aiDisclosureBusy = false;
  CommunityPlaybackStatus _playbackStatus = CommunityPlaybackStatus.checking;

  /// 投稿時に端末内に残した控えの動画。本人の作品で YouTube で再生
  /// できないときだけ再生する（予約投稿・非公開・削除済み）。
  File? _localVideoFile;
  bool _localVideoChecked = false;
  bool _localVideoFailed = false;
  CommunityWork? _ownerOnlyWork;
  String? _ownerOnlyAccountId;

  /// 再生ボタンを押してプレーヤーを出した作品。開いた時点ではサムネイルと
  /// 大きな再生ボタンだけを出し、YouTubeのプレーヤー（WindowsはWebView2）
  /// は読み込まない（2026-12-25）。押すと初めてプレーヤーを出して再生する。
  /// 別の作品へ移る・再生できなくなると初期表示へ戻す。
  String? _playerStartedWorkId;

  bool get _playerStarted => _playerStartedWorkId == widget.workId;
  final _playerHandle = CommunityPlayerHandle();

  /// 下へ送り始めた所（画面の座標と時刻）。離したときにミニへ送るか決める。
  Offset? _swipeDownFrom;
  DateTime? _swipeDownAt;
  bool _minimizing = false;

  /// 横画面の作品の再生欄を上から下へ送ると、浮かぶプレビュー（作品の一覧で
  /// 作品を1回押すと開く小さなウィンドウ）へ小さくして、詳細の画面を閉じる
  /// （所有者の指定、2026-12-01）。同じ再生位置から続け、止めていたなら
  /// 止めたまま。プレーヤーの上には何も重ねない（YouTubeの決まり）。
  /// 縦のドラッグ認識ではページのスクロールと競合して動画からスクロール
  /// できなくなるので、認識には参加せず指の動きだけを見る：上へ送れば
  /// ページがスクロールし、下へ十分送って離したときだけミニへ送る。
  /// キッズ向けの作品はミニプレイヤーへ送らない（YouTubeのミニプレイヤー
  /// 制限の趣旨に合わせる）。詳細画面のまま再生させる。
  /// 見る人がブロックした作者の作品を見るだけで開いているときも送らない
  /// （ミニプレイヤーは作品広場を出ても残り、一時的な表示より長く続く）。
  Widget _swipeDownToMiniPlayer(
    CommunityWork work,
    Widget player, {
    required bool readOnly,
  }) {
    if (readOnly || work.isShort || work.youtubeMadeForKids) return player;
    return Listener(
      key: const Key('communityDetailSwipeToMini'),
      onPointerDown: (event) {
        _swipeDownFrom = event.position;
        _swipeDownAt = DateTime.now();
      },
      onPointerUp: (event) {
        final from = _swipeDownFrom;
        final at = _swipeDownAt;
        _swipeDownFrom = null;
        _swipeDownAt = null;
        if (from == null || at == null) return;
        final dy = event.position.dy - from.dy;
        final seconds = DateTime.now().difference(at).inMilliseconds / 1000.0;
        final velocity = seconds > 0 ? dy / seconds : 0.0;
        if (dy > 72 || (dy > 0 && velocity > 700)) {
          _minimizeToMiniPlayer(work);
        }
      },
      onPointerCancel: (_) {
        _swipeDownFrom = null;
        _swipeDownAt = null;
      },
      child: player,
    );
  }

  Future<void> _minimizeToMiniPlayer(CommunityWork work) async {
    if (_minimizing) return;
    _minimizing = true;
    final at = await _playerHandle.position();
    if (!mounted) return;
    context.read<CommunityPreviewService>().show(
      work,
      startSeconds: at?.seconds,
      // まだ再生ボタンを押していない作品を下へ送ったときは、止めたまま
      // ミニへ送る（押していないのに再生を始めない）。
      playing: at?.playing ?? _playerStarted,
    );
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      GoRouter.maybeOf(context)?.go('/community');
    }
  }

  @override
  void didUpdateWidget(covariant CommunityWorkDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workId != widget.workId) {
      _playerStartedWorkId = null;
      _playbackStatus = CommunityPlaybackStatus.checking;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkPlaybackStatus();
        _loadOwnerOnlyWorkIfNeeded();
        _loadLocalVideo();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPlaybackStatus();
      _loadOwnerOnlyWorkIfNeeded();
      _loadLocalVideo();
    });
  }

  /// Hidden works cannot be returned from the public feed. Fetch the exact
  /// owner-owned item for a notification deep link without leaking private
  /// video metadata to other users.
  Future<void> _loadOwnerOnlyWorkIfNeeded() async {
    if (!mounted) return;
    final community = context.read<CommunityService>();
    final auth = context.read<GoogleAuthService?>();
    final accountId = auth?.account?.id;
    // A public-feed placeholder is not proof that the owner's private work
    // details are available. Only a real cached work can skip owner lookup.
    final cached = community.byId(widget.workId);
    if ((cached != null && !cached.isUnavailable) ||
        accountId == null ||
        community.api == null) {
      return;
    }
    try {
      final response = await community.api!.myWork(widget.workId);
      if (!mounted ||
          context.read<GoogleAuthService?>()?.account?.id != accountId) {
        return;
      }
      setState(() {
        _ownerOnlyAccountId = accountId;
        _ownerOnlyWork = response.toCommunityWork();
      });
    } on Object catch (error) {
      debugPrint('Owner detail fetch unavailable: $error');
    }
  }

  Future<void> _loadLocalVideo() async {
    final file = await CommunityLocalVideoStore().fileFor(widget.workId);
    if (mounted) {
      setState(() {
        _localVideoFile = file;
        _localVideoChecked = true;
      });
    }
  }

  Future<CommunityPlaybackStatus> _checkPlaybackStatus() async {
    if (!mounted) return CommunityPlaybackStatus.unknown;
    setState(() => _playbackStatus = CommunityPlaybackStatus.checking);
    final result = await context.read<CommunityService>().playbackStatus(
      widget.workId,
    );
    if (mounted) {
      setState(() {
        _playbackStatus = result.status;
        if (result.status != CommunityPlaybackStatus.available) {
          _playerStartedWorkId = null;
        }
        // Owner-only details are not in the service cache, so refresh
        // their counts here. Cached works are updated by the service.
        // The previous counts stay until a fresh observation arrives.
        _ownerOnlyWork = _applyFreshPlayback(_ownerOnlyWork, result);
      });
    }
    return result.status;
  }

  /// Returns [work] with freshly observed counts and the made-for-kids /
  /// age-restriction flags applied, or [work] unchanged when the check
  /// returned none of them.
  CommunityWork? _applyFreshPlayback(
    CommunityWork? work,
    PlaybackStatusResult result,
  ) {
    if (work == null) return null;
    if (result.viewCount == null &&
        result.likeCount == null &&
        result.commentCount == null &&
        result.youtubeMadeForKids == null &&
        result.youtubeAgeRestricted == null) {
      return work;
    }
    return work.copyWith(
      viewCount: result.viewCount ?? work.viewCount,
      likeCount: result.likeCount ?? work.likeCount,
      commentCount: result.commentCount ?? work.commentCount,
      youtubeMadeForKids: result.youtubeMadeForKids ?? work.youtubeMadeForKids,
      youtubeAgeRestricted:
          result.youtubeAgeRestricted ?? work.youtubeAgeRestricted,
    );
  }

  /// An age-restricted video stays in the plaza, but the embedded player
  /// refuses it. Show a "Watch on YouTube" button in the player area
  /// instead, opening the video externally (the viewer watches it there
  /// with their own signed-in 18+ YouTube account).
  Widget _ageRestrictedWatchButton(CommunityWork work, double height) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Center(
        child: FilledButton.icon(
          key: const Key('communityDetailWatchOnYoutube'),
          onPressed: () => _openYoutubeIfAvailable(work.id),
          icon: const Icon(Icons.smart_display_outlined),
          label: Text(
            AppLocalizations.of(context)!.communityWorkDetailViewOnYoutube,
          ),
        ),
      ),
    );
  }

  /// The external YouTube button is also an action boundary: never open a
  /// cached work without checking NIARIM and YouTube visibility again.
  Future<void> _openYoutubeIfAvailable(String workId) async {
    // 開けないときも黙らずに知らせる（以前は動画が見られない状態だと、
    // 押しても何も起きなかった）。
    void openFailed() {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.communityWorkDetailYoutubeOpenFailed,
          ),
        ),
      );
    }

    if (!CommunityYoutubePlayer.isValidVideoId(workId)) {
      openFailed();
      return;
    }
    final status = await _checkPlaybackStatus();
    if (!mounted || widget.workId != workId) return;
    if (status != CommunityPlaybackStatus.available) {
      openFailed();
      return;
    }
    final url = Uri.https('www.youtube.com', '/watch', {'v': workId});
    try {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        openFailed();
      }
    } catch (_) {
      openFailed();
    }
  }

  /// With a backend an edit can be refused or lost; it is undone, and the
  /// viewer is told.
  Future<void> _reportFailedEdit(
    CommunityService service,
    Future<bool?> edit,
  ) => reportFailedCommunityEdit(context, service, edit);

  Future<void> _applyTagAction(
    CommunityService service,
    String workId,
    CommunityTagAction action,
    String tag, {
    String? replacement,
  }) async {
    final cached = service.byId(workId);
    final accountId = context.read<GoogleAuthService?>()?.account?.id;
    final privateWork = _ownerOnlyWork;
    final client = service.api;
    if ((cached == null || cached.isUnavailable) &&
        privateWork?.id == workId &&
        accountId != null &&
        accountId == _ownerOnlyAccountId &&
        client != null) {
      final revision = service.accountRevision;
      try {
        final work = await client.updateTag(
          workId,
          action: action,
          tag: tag,
          newTag: replacement,
        );
        if (!mounted ||
            revision != service.accountRevision ||
            context.read<GoogleAuthService?>()?.account?.id != accountId) {
          return;
        }
        setState(() {
          _ownerOnlyWork = _ownerOnlyWork?.copyWith(
            tags: work.tags,
            lockedTags: work.lockedTags.toSet(),
            tagNgWords: work.tagNgWords ?? _ownerOnlyWork!.tagNgWords,
            tagNgWordsKnown:
                work.tagNgWords != null || _ownerOnlyWork!.tagNgWordsKnown,
          );
        });
      } on NiarimApiException catch (error) {
        if (!mounted ||
            revision != service.accountRevision ||
            context.read<GoogleAuthService?>()?.account?.id != accountId) {
          return;
        }
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.isUnauthorized
                  ? l10n.communityEditSignInRequired
                  : communityApiErrorCodeText(l10n, error.code) ??
                        l10n.communityEditFailed,
            ),
          ),
        );
      }
      return;
    }

    if (cached == null || cached.isUnavailable) return;
    final edit = switch (action) {
      CommunityTagAction.add => service.addTag(workId, tag),
      CommunityTagAction.remove => service.removeTag(workId, tag),
      CommunityTagAction.rename => service.renameTag(workId, tag, replacement!),
      CommunityTagAction.lock || CommunityTagAction.unlock =>
        cached.tags.contains(tag) &&
                service.isOwnWork(cached) &&
                cached.lockedTags.contains(tag) ==
                    (action == CommunityTagAction.unlock)
            ? service.toggleTagLock(workId, tag)
            : Future<bool?>.value(),
    };
    await _reportFailedEdit(service, edit);
  }

  Future<void> _setAiImageVideoDisclosure(
    CommunityService service,
    String workId,
    bool value,
  ) async {
    if (_aiDisclosureBusy) return;
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(
      context,
    )!.communityAiImageVideoUpdateFailed;
    setState(() => _aiDisclosureBusy = true);
    try {
      await service.setAiImageVideoDisclosure(workId, value);
    } on CommunityAccountChangedException {
      return;
    } catch (error) {
      debugPrint('AI image/video disclosure update failed: $error');
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _aiDisclosureBusy = false);
    }
  }

  void _openAuthorWorks(CommunityWork work) {
    Navigator.of(context).push(
      adMockMaterialPageRoute(
        builder: (_) => CommunityAuthorWorksScreen(
          authorId: work.authorId,
          authorName: work.authorName,
        ),
      ),
    );
  }

  void _showAddTagDialog(CommunityService communityService, String workId) {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    // What the work already carries (the owner's private copy included):
    // an empty or duplicate tag used to close the dialog and silently do
    // nothing, so OK stays disabled until the tag can actually be added.
    final existingTags = <String>{
      ...?communityService.byId(workId)?.tags,
      if (_ownerOnlyWork?.id == workId) ..._ownerOnlyWork!.tags,
    };
    bool canAdd() {
      final tag = controller.text.trim();
      return tag.isNotEmpty && !existingTags.contains(tag);
    }

    void submit(BuildContext ctx) {
      if (!canAdd()) return;
      Navigator.pop(ctx);
      _applyTagAction(
        communityService,
        workId,
        CommunityTagAction.add,
        controller.text,
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => DisposeOnUnmount(
        controller: controller,
        builder: (ctx) => AlertDialog(
          insetPadding: typingDialogInsetPadding(ctx),
          title: Text(l10n.communityAddTagDialogTitle),
          content: TextField(
            key: const Key('communityAddTagInput'),
            controller: controller,
            autofocus: true,
            autofillHints: const <String>[],
            maxLength: 30,
            decoration: InputDecoration(
              hintText: l10n.communityAddTagDialogHint,
              counterText: '',
            ),
            onSubmitted: (_) => submit(ctx),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.commonCancel),
            ),
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) => FilledButton(
                key: const Key('communityAddTagOk'),
                onPressed: canAdd() ? () => submit(ctx) : null,
                child: Text(l10n.commonOk),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showTagActions(
    CommunityService service,
    CommunityWork work,
    String tag,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final locked = work.lockedTags.contains(tag);
    final ownerAccount = context.read<GoogleAuthService?>()?.account?.id;
    final owner =
        service.isOwnWork(work) ||
        (identical(work, _ownerOnlyWork) &&
            ownerAccount != null &&
            ownerAccount == _ownerOnlyAccountId);
    final accountRevision = service.accountRevision;
    final action = await showDialog<_TagAction>(
      context: context,
      builder: (ctx) {
        final actions = [
          (
            value: null,
            label: locked && !owner ? l10n.commonOk : l10n.commonCancel,
            icon: locked && !owner ? Icons.check : Icons.close,
          ),
          if (owner || !locked)
            (
              value: _TagAction.edit,
              label: l10n.commonEdit,
              icon: Icons.edit_outlined,
            ),
          if (!locked)
            (
              value: _TagAction.delete,
              label: l10n.commonDelete,
              icon: Icons.delete_outline,
            ),
          if (owner)
            (
              value: _TagAction.toggleLock,
              label: locked
                  ? l10n.communityTagUnlockAction
                  : l10n.communityTagLockAction,
              icon: locked ? Icons.lock_open_outlined : Icons.lock_outline,
            ),
        ];
        final largeText = MediaQuery.textScalerOf(ctx).scale(14) >= 21;
        return AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          titlePadding: EdgeInsets.fromLTRB(24, largeText ? 32 : 24, 24, 0),
          contentPadding: EdgeInsets.fromLTRB(
            24,
            largeText ? 24 : 16,
            24,
            largeText ? 28 : 20,
          ),
          actionsPadding: EdgeInsets.fromLTRB(12, 0, 12, largeText ? 22 : 12),
          title: Text(tag),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                locked
                    ? l10n.communityTagLockedMessage
                    : l10n.communityTagEditPrompt,
              ),
              if (locked) ...[
                SizedBox(height: largeText ? 16 : 10),
                Text(l10n.communityTagUnlockBeforeDelete),
              ],
              // ヘルプ・縦画面の視聴と同じく、タグからそのタグの作品を探せる
              // （以前はこの画面だけ、編集・削除しか選べなかった）。下の操作の
              // 並びとは分けて置く（並びに入れると狭い画面で文字が入らない）。
              SizedBox(height: largeText ? 16 : 12),
              OutlinedButton.icon(
                key: const Key('communityTagSearch'),
                onPressed: () => Navigator.pop(ctx, _TagAction.search),
                icon: const Icon(Icons.search),
                label: Text(l10n.communityTagSearchAction),
              ),
            ],
          ),
          actions: [
            FirstThatFits(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final action in actions)
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, action.value),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: Text(action.label),
                      ),
                  ],
                ),
                Wrap(
                  spacing: largeText ? 6 : 0,
                  runSpacing: largeText ? 8 : 0,
                  children: [
                    for (final action in actions)
                      IconButton(
                        tooltip: action.label,
                        onPressed: () => Navigator.pop(ctx, action.value),
                        icon: Icon(action.icon),
                      ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
    if (!mounted ||
        action == null ||
        accountRevision != service.accountRevision) {
      return;
    }
    switch (action) {
      case _TagAction.search:
        openCommunityTagSearch(tag);
      case _TagAction.toggleLock:
        await _applyTagAction(
          service,
          work.id,
          locked ? CommunityTagAction.unlock : CommunityTagAction.lock,
          tag,
        );
      case _TagAction.delete:
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l10n.communityTagDeleteConfirm),
            content: Text(tag),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                style: warningFilledButtonStyle(ctx),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l10n.commonDelete),
              ),
            ],
          ),
        );
        if (mounted &&
            confirmed == true &&
            accountRevision == service.accountRevision) {
          await _applyTagAction(
            service,
            work.id,
            CommunityTagAction.remove,
            tag,
          );
        }
      case _TagAction.edit:
        final controller = TextEditingController(text: tag);
        final replacement = await showDialog<String>(
          context: context,
          builder: (ctx) => DisposeOnUnmount(
            controller: controller,
            builder: (ctx) => AlertDialog(
              insetPadding: typingDialogInsetPadding(ctx),
              title: Text(l10n.commonEdit),
              content: TextField(
                key: const Key('communityDetailTagEditor'),
                controller: controller,
                autofocus: true,
                autofillHints: const <String>[],
                maxLength: 30,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.communityAddTagDialogHint,
                ),
                onSubmitted: (value) => Navigator.pop(ctx, value.trim()),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l10n.commonCancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, controller.text.trim()),
                  child: Text(l10n.commonApply),
                ),
              ],
            ),
          ),
        );
        if (mounted &&
            replacement != null &&
            replacement.isNotEmpty &&
            replacement != tag &&
            accountRevision == service.accountRevision) {
          await _applyTagAction(
            service,
            work.id,
            CommunityTagAction.rename,
            tag,
            replacement: replacement,
          );
        }
    }
  }

  /// 詳細画面の本文の最大幅。動画の再生画面では余計な余白を少なく
  /// して動画を大きく見たいので、この画面だけ広く使う（設定系など
  /// 他の画面のdesktopCenteredは変えない）。1024px以上は3カラム
  /// （左に作者・ボタン類・設定・通報等、中央にタイトル・動画・
  /// タグ・概要欄、右に広めのコメント）になり、本文は1400px、
  /// 1440px以上では1760pxまで広げる。動画再生窓をYouTubeや
  /// ニコニコ並みに大きくするため、左右カラムは少し細く取る
  /// （2026-12-09）。左右の余白を空間として
  /// 使い切り、動画の下の情報まで見通せるようにする（2026-12-09）。
  /// 配置は動画配信サービスの良いところ取りで、タイトル・投稿日時を
  /// プレーヤーの上に、タグ・概要欄を動画の下に置き、右カラムは
  /// コメントにする。
  double _detailMaxWidth(double screenWidth) =>
      screenWidth >= 1440 ? 1760.0 : (screenWidth >= 1024 ? 1400.0 : 720.0);

  /// 3カラムにするかどうか（埋め込み表示は単一カラムのまま）。
  bool get _threeColumn =>
      !widget.embedded && MediaQuery.sizeOf(context).width >= 1024;

  /// 左カラム（作者・ボタン類・設定・通報等）の幅。フラグ系の
  /// アイコンとトグルを同じ行に寄せてタイトル・説明文を全幅にした
  /// 分、細くして中央の動画へ回す（2026-12-09）。
  double get _leftColumnWidth =>
      MediaQuery.sizeOf(context).width >= 1440 ? 170 : 160;

  /// 右カラム（コメント）の幅。コメント欄は細くせず、動画再生窓は
  /// 本文最大幅の拡大と左カラムを細くすることで大きくする
  /// （2026-12-09）。
  double get _rightColumnWidth =>
      MediaQuery.sizeOf(context).width >= 1440 ? 360 : 300;

  /// 再生欄の幅。3カラムでは中央カラムの幅（左右16pxの余白、左右
  /// カラムとカラム間16px×2を除く。1280px幅で動画668pxに固定され
  /// 左右が空いたため詰めた）、単一カラムでは本文幅（左右
  /// 16pxの余白を除く）。
  double _contentWidth() {
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final bodyWidth =
        math.min(
          screen.width - padding.horizontal,
          _detailMaxWidth(screen.width),
        ) -
        (_threeColumn ? 32 : 32);
    return _threeColumn
        ? bodyWidth - 32 - _leftColumnWidth - _rightColumnWidth
        : bodyWidth;
  }

  /// 再生欄の初期の高さ。狭い画面では今までどおり220px。大きな画面
  /// （1024px以上・3カラム）では、縦長作品でも表示範囲を16:9にし、
  /// 中央カラム幅×9/16を基本にする（画面の高さの65%まで）。タグを
  /// 動画の下へ移して空いた分をこの高さに使う。埋め込み表示は
  /// 従来どおり動画が欄の幅いっぱいに収まる高さ（画面高55%まで）。
  double _defaultPreviewHeightFor(CommunityWork work) {
    final screen = MediaQuery.sizeOf(context);
    if (screen.width < 1024) {
      // 横向き・タブレットでは220px固定だと動画が小さく、左右に大きな
      // 空きが残った。欄の幅いっぱいになる高さを基本にし、横向きでは
      // 上部バーの下ほぼいっぱいまで、タブレット縦では画面高の55%まで。
      if (screen.width > screen.height) {
        final fillsWidth =
            _contentWidth() / CommunityPreviewService.aspectOf(work);
        // 見本の注記とつまみが画面に残る分を引く。
        final room =
            screen.height -
            MediaQuery.paddingOf(context).vertical -
            kToolbarHeight -
            80;
        return math.max(_defaultPreviewHeight, math.min(fillsWidth, room));
      }
      if (screen.width >= 600) {
        final fillsWidth =
            _contentWidth() / CommunityPreviewService.aspectOf(work);
        return math.max(
          _defaultPreviewHeight,
          math.min(fillsWidth, screen.height * 0.55),
        );
      }
      // 縦長の作品は、幅600px未満のスマホでも幅いっぱい・画面高55%上限で
      // 初期表示する（220px固定では124×220pxにしかならなかった）。
      if (CommunityPreviewService.aspectOf(work) < 1) {
        final fillsWidth =
            _contentWidth() / CommunityPreviewService.aspectOf(work);
        return math.max(
          _defaultPreviewHeight,
          math.min(fillsWidth, screen.height * 0.55),
        );
      }
      return _defaultPreviewHeight;
    }
    if (_threeColumn) {
      return math.min(_contentWidth() * 9 / 16, screen.height * 0.65);
    }
    final fillsWidth = _contentWidth() / CommunityPreviewService.aspectOf(work);
    return math.min(fillsWidth, screen.height * 0.55);
  }

  /// 再生欄を伸ばせる高さ：画面の高さの55%（狭い画面は500pxまで、
  /// 大きな画面は上限を緩める）か、動画が欄の幅いっぱいになる高さ
  /// （縦長の作品・横向きの画面）の大きい方。動画が欄の幅いっぱいに
  /// なる高さは、つまみが画面に残る高さまでにする。以前は55%だけで、
  /// 横向きのスマホ（高さ390px）では200〜214pxの14pxしか動かず、指が
  /// つまみをつかむまでの18pxに収まって、まったく動かなかった。
  double _maxPreviewHeight(CommunityWork work) {
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final fillsWidth = _contentWidth() / CommunityPreviewService.aspectOf(work);
    // The room under the app bar, less the grip and its title row, so the
    // grip stays on the screen at the largest height.
    final shown = screen.height - padding.vertical - kToolbarHeight - 32 - 48;
    final heightCap = screen.width >= 1024 ? 1200.0 : 500.0;
    final base = math.max(
      (screen.height * 0.55).clamp(_minPreviewHeight, heightCap),
      math.min(fillsWidth, shown),
    );
    // 3カラムでは初期の16:9の高さまで必ず伸ばせるようにする。
    if (!_threeColumn) {
      // 横向き・タブレットの初期高さ（幅いっぱい）まで必ず伸ばせる。
      return math.max(base, _defaultPreviewHeightFor(work));
    }
    return math.max(
      base,
      math.min(_contentWidth() * 9 / 16, screen.height * 0.65),
    );
  }

  /// 再生欄の下のつまみ（再生欄の高さを変える）とタイトル。つまみの見た目の
  /// 空きは上下8px（アプリ共通の[DragHandleBar]）にし、つかめる所は下の
  /// タイトルの上へ広げて48px取る（タイトルは押しても何も起きない。上の
  /// YouTubeのプレーヤーには広げない）。3カラムでは下が作者カードやタグで、
  /// 判定領域を被せるとタップを奪うため、[handleGap]を広げて48pxの判定
  /// 領域そのものをレイアウト内に確保する（つまみの棒の見た目は同じ）。
  /// 概要欄として埋め込んだときはつまみを出さない。
  Widget _withResizeHandle({
    required AppLocalizations l10n,
    required double previewHeight,
    required double maxPreviewHeight,
    required Widget title,
    double handleGap = DragHandleBar.resizeGap,
  }) {
    if (widget.embedded) return title;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: DragHandleBar(gap: handleGap),
            ),
            title,
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 48,
          child: Semantics(
            label: l10n.communityFloatingPreviewResizeTooltip,
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeUpDown,
              child: Tooltip(
                message: l10n.communityFloatingPreviewResizeTooltip,
                child: GestureDetector(
                  key: const Key('communityWorkDetailPreviewResizeHandle'),
                  behavior: HitTestBehavior.opaque,
                  // From where the finger went down: the drag no longer loses
                  // the first touch slop (18px), which was most of the 20px
                  // the default height can shrink to YouTube's 200px.
                  dragStartBehavior: DragStartBehavior.down,
                  onVerticalDragStart: (_) {
                    _previewDragFrom = previewHeight;
                    _previewDragBy = 0;
                  },
                  onVerticalDragUpdate: (d) {
                    _previewDragBy += d.delta.dy;
                    setState(() {
                      _previewHeight = (_previewDragFrom + _previewDragBy)
                          .clamp(_minPreviewHeight, maxPreviewHeight);
                    });
                  },
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    AppBar detailAppBar() => AppBar(
      // 履歴が無いときは作品広場へ戻れるようにする。
      leading: const FallbackBackButton(fallbackPath: '/community'),
      title: FitOrHideTitle(l10n.communityWorkDetailTitle),
    );

    final communityService = context.watch<CommunityService>();
    final currentAccount = context.watch<GoogleAuthService?>()?.account?.id;
    final ownerFallback =
        currentAccount != null && currentAccount == _ownerOnlyAccountId
        ? _ownerOnlyWork
        : null;
    final cachedWork = communityService.byId(widget.workId);
    // Owner-authorized details take precedence over a public unavailable
    // placeholder (e.g. a previously saved private work).
    final work = cachedWork == null || cachedWork.isUnavailable
        ? (ownerFallback ?? cachedWork)
        : cachedWork;
    final isOwner =
        work != null &&
        (ownerFallback != null || communityService.isOwnWork(work));
    // ブロックした作者の作品を「一時的に表示する」で出したものは、見るだけで
    // 開く（所有者の判断、2026-12-04「見るだけ開ける」）：動画・説明・
    // コメントは読め、ブロックで止まる操作（ブックマーク・リポスト・
    // フォロー・タグ・作者のページ）は出さない。
    final readOnlyBlocked =
        work != null &&
        !isOwner &&
        communityService.opensBlockedAuthorWorkReadOnly(work.id);
    if (work == null ||
        (!isOwner &&
            !readOnlyBlocked &&
            !communityService.isDiscoverableForViewer(work))) {
      final hiddenByViewer =
          work != null && work.isNiarimPublished && !work.isUnavailable;
      if (widget.embedded) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: CommunityPlaybackStatusView(
            status: _playbackStatus,
            onRetry: _checkPlaybackStatus,
          ),
        );
      }
      return Scaffold(
        appBar: detailAppBar(),
        body: hiddenByViewer
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child:
                      communityService.isAuthorMuted(work.authorId) &&
                          !communityService.isAuthorBlocked(work.authorId)
                      // 作者をミュートしたので隠れたときは、そう書いてその場で
                      // 解除できる（以前は「表示フィルター」と書かれ、その
                      // 画面にミュートは無かった）。
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            messageText(
                              l10n.communityWorkHiddenByMuteMessage,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              key: const Key('communityWorkHiddenUnmute'),
                              onPressed: () => confirmCommunityAuthorMute(
                                context,
                                communityService,
                                work.authorId,
                                mute: false,
                              ),
                              child: Text(l10n.communityUnmuteAuthor),
                            ),
                          ],
                        )
                      : Text(
                          l10n.communityWorkHiddenByFilterMessage,
                          textAlign: TextAlign.center,
                        ),
                ),
              )
            : CommunityPlaybackStatusView(
                status: _playbackStatus,
                onRetry: _checkPlaybackStatus,
              ),
      );
    }
    // The cached public work may have been privatized or deleted after it
    // entered a feed/ranking. Non-owners must never see its title, author,
    // description or thumbnail until a fresh server + YouTube check succeeds.
    // Owners can still manage their own private uploads.
    if (!isOwner && _playbackStatus != CommunityPlaybackStatus.available) {
      if (widget.embedded) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: CommunityPlaybackStatusView(
            status: _playbackStatus,
            onRetry: _checkPlaybackStatus,
          ),
        );
      }
      return Scaffold(
        appBar: detailAppBar(),
        body: Center(
          child: CommunityPlaybackStatusView(
            status: _playbackStatus,
            onRetry: _checkPlaybackStatus,
          ),
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final isBookmarked = communityService.isBookmarked(work.id);
    final bookmarkIcon = isBookmarked ? Icons.bookmark : Icons.bookmark_border;
    final bookmarkLabel = isBookmarked
        ? l10n.communityWorkDetailBookmarkRemove
        : l10n.communityWorkDetailBookmarkAdd;
    void toggleBookmark() =>
        reportCommunityBookmarkToggle(context, communityService, work.id);
    final isAuthorSelf = isOwner;
    final isReposted = communityService.isRepostedBySelf(work.id);
    final canAddTag = work.tags.length < CommunityService.maxTagsPerWork;
    final maxPreviewHeight = _maxPreviewHeight(work);
    final previewHeight = (_previewHeight ?? _defaultPreviewHeightFor(work))
        .clamp(_minPreviewHeight, maxPreviewHeight);

    // 部品を先に作り、単一カラム（スマホ・埋め込み）と3カラム
    // （大きな画面）で並べ替える。3カラムでは中央にタイトル・
    // 投稿日時と統計・プレーヤー・見本データ表示・タグ・概要欄、
    // 左に作者カード・ボタン類・設定・通報等、右にコメントを置く。
    // 右カラムはコメント（ニコニコ・Twitch式）で、右カラムを
    // おすすめ欄にするYouTube式にはしない。
    final titleText = Text(
      work.title,
      style: localizedUserNameStyle(
        context,
        work.title,
        localizedHeadingStyle(
          context,
          TextStyle(
            fontSize: _threeColumn ? 22 : 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
    final sampleBadge = <Widget>[
      if (!widget.embedded && !communityService.isBackendConnected)
        Padding(
          padding: EdgeInsets.only(bottom: _threeColumn ? 4 : 8),
          child: Text(
            l10n.communitySampleBadge,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
    ];
    final playerSection = <Widget>[
      if (!widget.embedded) ...[
        if (_playbackStatus == CommunityPlaybackStatus.available)
          work.youtubeAgeRestricted
              ? _ageRestrictedWatchButton(work, previewHeight)
              : _swipeDownToMiniPlayer(
                  work,
                  readOnly: readOnlyBlocked,
                  // 初期表示はサムネイル＋大きな再生ボタンだけ。押した
                  // ときに初めてプレーヤーを出して再生する。再生できるか
                  // の確認は開いたときと、再生が始まったとき
                  // （validatePlayback）の両方で今までどおり行う。
                  !_playerStarted
                      ? CommunityVideoPlayFacade(
                          key: const Key('communityDetailPlayer'),
                          thumbnailUrl: work.thumbnailUrl,
                          height: previewHeight,
                          onPlay: () =>
                              setState(() => _playerStartedWorkId = work.id),
                        )
                      : CommunityYoutubePlayer(
                          key: ValueKey('communityDetailYoutube-${work.id}'),
                          videoId: work.id,
                          playing: true,
                          detailPreviewHeight: previewHeight,
                          handle: _playerHandle,
                          validatePlayback: () async {
                            final result = await context
                                .read<CommunityService>()
                                .playbackStatus(work.id);
                            final status = result.status;
                            if (mounted && widget.workId == work.id) {
                              setState(() {
                                if (status !=
                                    CommunityPlaybackStatus.available) {
                                  _playbackStatus = status;
                                  _playerStartedWorkId = null;
                                }
                                _ownerOnlyWork = _applyFreshPlayback(
                                  _ownerOnlyWork,
                                  result,
                                );
                              });
                            }
                            return mounted &&
                                widget.workId == work.id &&
                                status == CommunityPlaybackStatus.available;
                          },
                        ),
                )
        else if (isOwner &&
            _playbackStatus != CommunityPlaybackStatus.checking &&
            _localVideoFile != null &&
            !_localVideoFailed)
          // 本人の非公開・予約投稿・削除済み作品は、投稿時に残した
          // 端末内の控えを再生する。控えが無い古い投稿は今まで通り
          // 状態の表示になる。
          // 端末内の控えも同じ初期表示（サムネイル＋再生ボタン）に
          // そろえ、押すまで動画を読み込まない。
          !_playerStarted
              ? CommunityVideoPlayFacade(
                  key: const Key('communityDetailLocalPlayer'),
                  thumbnailUrl: work.thumbnailUrl,
                  height: previewHeight,
                  onPlay: () => setState(() => _playerStartedWorkId = work.id),
                )
              : SizedBox(
                  key: const Key('communityDetailLocalPlayer'),
                  height: previewHeight,
                  width: double.infinity,
                  child: CommunityLocalVideoPlayer(
                    key: ValueKey('communityDetailLocal-${work.id}'),
                    file: _localVideoFile!,
                    playing: true,
                    handle: _playerHandle,
                    onFailed: () {
                      if (mounted) setState(() => _localVideoFailed = true);
                    },
                  ),
                )
        else
          SizedBox(
            height: previewHeight,
            width: double.infinity,
            child: CommunityPlaybackStatusView(
              status: _playbackStatus,
              onRetry: _checkPlaybackStatus,
              // 本人の作品で控えが無いときは、端末内の元の動画が
              // 無いことが理由だと分かる文言にする。
              localVideoMissing:
                  isOwner &&
                  _localVideoChecked &&
                  _localVideoFile == null &&
                  (_playbackStatus == CommunityPlaybackStatus.private ||
                      _playbackStatus == CommunityPlaybackStatus.deleted ||
                      _playbackStatus == CommunityPlaybackStatus.unavailable),
            ),
          ),
      ],
    ];
    final authorRow = Row(
      children: [
        Expanded(
          child: InkWell(
            // 見るだけの作品では作者のページを開かない（サーバーが
            // ブロックした作者のページを断る）。名前もリンクの色にしない。
            onTap: readOnlyBlocked ? null : () => _openAuthorWorks(work),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 14,
                  // 作者の頭文字の丸は中立の面の色（差し色の淡い
                  // 丸は飾りで、名前のリンクの差し色と重なった）。
                  backgroundColor: scheme.surfaceContainerHighest,
                  child: Text(
                    work.authorName.substring(0, 1),
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    work.authorName,
                    overflow: TextOverflow.ellipsis,
                    style: localizedHeadingStyle(
                      context,
                      TextStyle(
                        fontSize: 14,
                        color: readOnlyBlocked
                            ? scheme.onSurface
                            : AccentTextTheme.of(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!isAuthorSelf && !readOnlyBlocked)
          IconButton(
            onPressed: () => _reportFailedEdit(
              communityService,
              communityService.toggleFavoriteAuthor(work.authorId),
            ),
            icon: Icon(
              communityService.isFavoriteAuthor(work.authorId)
                  ? Icons.person_remove_alt_1
                  : Icons.person_add_alt_1,
              color: communityService.isFavoriteAuthor(work.authorId)
                  ? scheme.onSurfaceVariant
                  : AccentTextTheme.of(context),
            ),
            tooltip: communityService.isFavoriteAuthor(work.authorId)
                ? l10n.communityFavoriteAuthorFollowing
                : l10n.communityFavoriteAuthorFollow,
          ),
      ],
    );
    final counts = CommunityWorkCounts(
      work: work,
      fontSize: 14,
      postedLabel: l10n.communityWorkDetailPostedLabel(
        DateFormat.yMd(
          l10n.localeName,
        ).add_Hm().format(work.postedAt.toLocal()),
      ),
    );
    // 制作情報（コマ数・fps・大きさ・制作時間）。どの画面でもタグの上に
    // 独立した行として置く（概要欄が空・読み込み中・失敗時も表示される）。
    // 概要欄は作者名・投稿情報・制作情報・タグより下に置く
    // （2026-12-11、スマホの縦画面でも大きな画面と同じ並びにする）。
    final hasProjectMetadata =
        _hasProjectMetadata(work) || work.containsGenerativeAiImageOrVideo;
    final ownerSettings = <Widget>[
      // 自分の作品の2つの設定は、別々の色の箱にせず1枚の面に並べる。
      if (isAuthorSelf) ...[
        const SizedBox(height: 16),
        GroupedSheet(
          children: [
            _NiarimVisibilitySwitch(
              stacked: _threeColumn,
              isPublished: work.isNiarimPublished,
              onChanged: () => _reportFailedEdit(
                communityService,
                communityService.toggleNiarimVisibility(work.id),
              ),
            ),
            _AiImageVideoSwitch(
              stacked: _threeColumn,
              value: work.containsGenerativeAiImageOrVideo,
              onChanged: _aiDisclosureBusy
                  ? null
                  : (value) => _setAiImageVideoDisclosure(
                      communityService,
                      work.id,
                      value,
                    ),
            ),
          ],
        ),
      ],
    ];
    final tagsWrap = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final tag in work.tags)
          _TagChip(
            label: tag,
            isLocked: work.lockedTags.contains(tag),
            onTap: readOnlyBlocked
                ? null
                : () => _showTagActions(communityService, work, tag),
          ),
        if (!readOnlyBlocked)
          ActionChip(
            avatar: const Icon(Icons.add, size: 16),
            label: Text(l10n.communityAddTagButton),
            onPressed: canAddTag
                ? () => _showAddTagDialog(communityService, work.id)
                : null,
          ),
      ],
    );
    final commentsSection = CommunityYoutubeCommentsSection(
      key: ValueKey('communityYoutubeComments-${work.id}'),
      workId: work.id,
      // 3カラムではコメント欄が常時見えるので、最初から開いて読み込む。
      initiallyExpanded: _threeColumn,
      isMadeForKids: work.youtubeMadeForKids,
      onOpenYouTube: () => _openYoutubeIfAvailable(work.id),
    );
    // ブックマーク・リポスト・「YouTubeでみる」の3ボタン。大きな画面
    // （3カラム）の左カラムは細いので、横並びだと文字が切れる。
    // 左カラム幅いっぱいの全幅で縦に積む。スマホと埋め込み表示は
    // ブックマーク・リポストを同じサイズで横並びにし、「YouTubeで
    // みる」はその下に置く従来の並びのまま。
    // 文字の段階は3ボタンで揃える。フル名が全て1行に入る幅ではフル名、
    // 入らなければ短縮名（ブクマ／リポスト／YouTube）が全て入るか見て、
    // それも入らない幅（狭い画面・大きな文字・長い言語）では3つとも
    // アイコンの形にする。ボタンごとに切り替えると段階が混ざって
    // 統一感が無くなる。吹き出しはどの段階でもフル名で分かるようにする。
    final repostLabel = isReposted
        ? l10n.communityRepostedButton
        : l10n.communityRepostButton;
    final youtubeLabel = l10n.communityWorkDetailViewOnYoutube;
    final bookmarkShortLabel = isBookmarked
        ? l10n.communityWorkDetailBookmarkRemoveShort
        : l10n.communityWorkDetailBookmarkAddShort;
    final repostShortLabel = isReposted
        ? l10n.communityRepostedButtonShort
        : l10n.communityRepostButtonShort;
    final youtubeShortLabel = l10n.communityWorkDetailViewOnYoutubeShort;
    // アイコン付きボタンの名前が1行に収まるのに要る幅。ボタンの文字の
    // 書体・大きさ、アイコン（18px）と名前の間（8px）、左右の余白
    // （文字が大きいほど余白は縮むMaterialの決まり）で測る。
    double labelledButtonWidth(String label, {required bool filled}) {
      final theme = Theme.of(context);
      final buttonStyle = filled
          ? FilledButtonTheme.of(context).style
          : OutlinedButtonTheme.of(context).style;
      final textStyle =
          buttonStyle?.textStyle?.resolve(const <WidgetState>{}) ??
          theme.textTheme.labelLarge ??
          const TextStyle();
      final painter = TextPainter(
        text: TextSpan(text: label, style: textStyle),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.localeOf(context),
        maxLines: 1,
      )..layout();
      final textWidth = painter.width;
      painter.dispose();
      final fontSize = textStyle.fontSize ?? 14;
      final padding =
          buttonStyle?.padding?.resolve(const <WidgetState>{}) ??
          ButtonStyleButton.scaledPadding(
            const EdgeInsetsDirectional.fromSTEB(16, 0, 24, 0),
            const EdgeInsetsDirectional.fromSTEB(8, 0, 12, 0),
            const EdgeInsetsDirectional.fromSTEB(4, 0, 6, 0),
            MediaQuery.textScalerOf(context).scale(fontSize) / 14,
          );
      final iconSize =
          buttonStyle?.iconSize?.resolve(const <WidgetState>{}) ?? 18;
      final minimumWidth =
          buttonStyle?.minimumSize?.resolve(const <WidgetState>{})?.width ?? 64;
      final needed = padding.horizontal + iconSize + 8 + textWidth;
      return needed < minimumWidth ? minimumWidth : needed;
    }

    Widget outlinedActionButton({
      required IconData icon,
      required String label,
      required String? displayLabel,
      required VoidCallback onPressed,
      ButtonStyle? style,
    }) => Tooltip(
      message: label,
      child: displayLabel != null
          ? OutlinedButton.icon(
              style: style,
              onPressed: onPressed,
              icon: Icon(icon),
              label: Text(displayLabel, maxLines: 1, softWrap: false),
            )
          : OutlinedButton(
              style: style,
              onPressed: onPressed,
              child: Icon(icon),
            ),
    );
    final actionButtons = <Widget>[
      LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          // スマホではブックマークとリポストは半分の幅、大きな画面では
          // 3つとも左カラムの全幅が使える幅になる。
          final pairWidth = _threeColumn ? width : (width - 8) / 2;
          bool allFit(String bookmark, String repost, String youtube) =>
              labelledButtonWidth(youtube, filled: true) <= width + 0.01 &&
              (readOnlyBlocked ||
                  (labelledButtonWidth(bookmark, filled: false) <=
                          pairWidth + 0.01 &&
                      labelledButtonWidth(repost, filled: false) <=
                          pairWidth + 0.01));
          // 0: フル名、1: 短縮名、2: アイコン表示。
          final stage = allFit(bookmarkLabel, repostLabel, youtubeLabel)
              ? 0
              : allFit(bookmarkShortLabel, repostShortLabel, youtubeShortLabel)
              ? 1
              : 2;
          String? displayLabel(String full, String short) => switch (stage) {
            0 => full,
            1 => short,
            _ => null,
          };
          // ブックマーク・おすすめは済・未で色を反転する（未＝テーマ背景色＋
          // アクセントの文字・アイコン・枠、済＝アクセント背景＋ボタンの
          // 文字色。community_toggle_colors.dart）。段階・並びによらない。
          final bookmarkButton = outlinedActionButton(
            style: communityToggleButtonStyle(context, done: isBookmarked),
            icon: bookmarkIcon,
            label: bookmarkLabel,
            displayLabel: displayLabel(bookmarkLabel, bookmarkShortLabel),
            onPressed: toggleBookmark,
          );
          final repostButton = outlinedActionButton(
            style: communityToggleButtonStyle(context, done: isReposted),
            onPressed: () => reportCommunityRecommendToggle(
              context,
              communityService,
              work.id,
            ),
            icon: Icons.repeat,
            label: repostLabel,
            displayLabel: displayLabel(repostLabel, repostShortLabel),
          );
          final youtubeDisplayLabel = displayLabel(
            youtubeLabel,
            youtubeShortLabel,
          );
          final youtubeButton = Tooltip(
            message: youtubeLabel,
            child: youtubeDisplayLabel != null
                ? FilledButton.icon(
                    onPressed: () => _openYoutubeIfAvailable(work.id),
                    icon: const Icon(Icons.smart_display_outlined),
                    label: Text(
                      youtubeDisplayLabel,
                      maxLines: 1,
                      softWrap: false,
                    ),
                  )
                : FilledButton(
                    onPressed: () => _openYoutubeIfAvailable(work.id),
                    child: const Icon(Icons.smart_display_outlined),
                  ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!readOnlyBlocked) ...[
                if (_threeColumn) ...[
                  bookmarkButton,
                  const SizedBox(height: 8),
                  repostButton,
                ] else
                  Row(
                    children: [
                      Expanded(child: bookmarkButton),
                      const SizedBox(width: 8),
                      Expanded(child: repostButton),
                    ],
                  ),
                const SizedBox(height: 8),
              ],
              youtubeButton,
            ],
          );
        },
      ),
    ];
    final reportRow = <Widget>[
      if (!isOwner) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            TextButton.icon(
              onPressed: () => reportCommunityContent(context, workId: work.id),
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: Text(l10n.communityWorkDetailReportButton),
            ),
            // 見るだけの作品では作者をミュート・ブロックする操作も出さない
            // （もうブロックしている。解除は上の知らせから）。
            if (!readOnlyBlocked)
              TextButton.icon(
                onPressed: () => confirmCommunityAuthorMute(
                  context,
                  communityService,
                  work.authorId,
                  mute: true,
                ),
                icon: const Icon(Icons.visibility_off_outlined, size: 18),
                label: Text(l10n.communityMuteConfirmAction),
              ),
            if (communityService.isBackendConnected && !readOnlyBlocked)
              TextButton.icon(
                onPressed: () => confirmCommunityBlock(
                  context,
                  work.authorId,
                  blocked: true,
                ),
                icon: const Icon(Icons.block, size: 18),
                label: Text(l10n.communityBlockAuthor),
              ),
          ],
        ),
      ],
    ];
    final authorCard = Container(
      padding: _threeColumn
          ? const EdgeInsets.fromLTRB(12, 8, 4, 8)
          : const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: authorRow,
    );
    final primaryChildren = <Widget>[
      if (readOnlyBlocked)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ActionBesideOrBelow(
            key: const Key('communityDetailBlockedReadOnlyNote'),
            text: IconNotice(
              l10n.communityWorkDetailBlockedReadOnlyNote,
              icon: Icons.block,
            ),
            action: OutlinedButton(
              key: const Key('communityDetailBlockedReadOnlyUnblock'),
              onPressed: () =>
                  confirmCommunityBlock(context, work.authorId, blocked: false),
              child: Text(l10n.communityUnblockAuthor),
            ),
          ),
        ),
      if (_threeColumn) ...[
        titleText,
        const SizedBox(height: 6),
        counts,
        const SizedBox(height: 10),
        ...playerSection,
        // つまみはプレーヤーの下。タイトルは上にあるので、下は余白だけに
        // する。判定領域48pxは上下の空きを広げてレイアウト内に確保し、
        // 下のタグ・概要欄のタップにも、上のプレーヤーにも被せない。
        _withResizeHandle(
          l10n: l10n,
          previewHeight: previewHeight,
          maxPreviewHeight: maxPreviewHeight,
          title: const SizedBox.shrink(),
          // 棒4px＋上下22px＝48px。
          handleGap: 22,
        ),
        ...sampleBadge,
        if (hasProjectMetadata) ...[
          _ProjectMetadataCard(work: work),
          const SizedBox(height: 8),
        ],
        tagsWrap,
        const SizedBox(height: 12),
        CommunityWorkDescription(
          key: ValueKey('communityWorkDescription-${work.id}'),
          workId: work.id,
          // 3カラムでは概要欄も最初から全表示する。
          initiallyExpanded: true,
        ),
      ] else ...[
        ...sampleBadge,
        ...playerSection,
        _withResizeHandle(
          l10n: l10n,
          previewHeight: previewHeight,
          maxPreviewHeight: maxPreviewHeight,
          title: titleText,
        ),
        // 概要欄はここには置かず、作者名・投稿情報・制作情報・タグの
        // 下（secondaryChildren側）に置く。大きな画面の並びとそろえる。
        const SizedBox(height: 8),
        authorRow,
        const SizedBox(height: 14),
        counts,
      ],
    ];
    // 左カラムに作者・ボタン類・投稿者設定・通報等を詰め、右カラムは
    // コメント専用にして広く取る。単一カラムでは従来の並びのまま。
    final leftChildren = <Widget>[
      authorCard,
      const SizedBox(height: 14),
      ...actionButtons,
      ...ownerSettings,
      ...reportRow,
    ];
    // 単一カラム（スマホ・埋め込み）の並びは、制作情報・タグ・概要欄の
    // 下にブックマーク／おすすめ／「YouTubeでみる」の3ボタン、その下に
    // コメント、フラグ系2項目（自分の作品の公開状態・AI画像・AI動画
    // 使用の設定。他人の作品では通報・ミュート・ブロック）はコメント
    // よりさらに下の一番下に置く（2026-12-11）。
    final secondaryChildren = _threeColumn
        ? <Widget>[commentsSection]
        : <Widget>[
            const SizedBox(height: 16),
            if (hasProjectMetadata) ...[
              _ProjectMetadataCard(work: work),
              const SizedBox(height: 8),
            ],
            tagsWrap,
            const SizedBox(height: 4),
            CommunityWorkDescription(
              key: ValueKey('communityWorkDescription-${work.id}'),
              workId: work.id,
            ),
            const SizedBox(height: 20),
            ...actionButtons,
            const SizedBox(height: 20),
            commentsSection,
            ...ownerSettings,
            ...reportRow,
          ];
    final leftColumn = Column(
      key: const Key('communityWorkDetailLeftColumn'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: leftChildren,
    );
    final primaryColumn = Column(
      key: const Key('communityWorkDetailPrimaryColumn'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: primaryChildren,
    );
    final secondaryColumn = Column(
      key: const Key('communityWorkDetailSecondaryColumn'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: secondaryChildren,
    );
    // 大きな画面では3カラム（左に作者・操作、中央に動画、右に
    // コメント）。右はコメントの「人とのつながり」の場所にし、
    // おすすめ欄にはしない。スマホと埋め込み表示は単一カラム。
    final content = _threeColumn
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: _leftColumnWidth, child: leftColumn),
              const SizedBox(width: 16),
              Expanded(child: primaryColumn),
              const SizedBox(width: 16),
              SizedBox(width: _rightColumnWidth, child: secondaryColumn),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [primaryColumn, secondaryColumn],
          );
    if (widget.embedded) {
      return SingleChildScrollView(
        controller: widget.scrollController,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: content,
      );
    }
    return Scaffold(
      appBar: detailAppBar(),
      body: desktopCentered(
        context,
        SingleChildScrollView(
          padding: _threeColumn
              ? const EdgeInsets.fromLTRB(16, 16, 16, 24)
              : const EdgeInsets.all(16),
          child: content,
        ),
        maxWidth: _detailMaxWidth(MediaQuery.sizeOf(context).width),
      ),
    );
  }
}

bool _hasProjectMetadata(CommunityWork work) =>
    work.projectFps > 0 ||
    work.projectFrameCount > 0 ||
    work.projectWorkSeconds > 0 ||
    (work.projectCanvasWidth > 0 && work.projectCanvasHeight > 0);

class _ProjectMetadataCard extends StatelessWidget {
  final CommunityWork work;

  const _ProjectMetadataCard({required this.work});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final workTime = formatProjectWorkTime(l10n, work.projectWorkSeconds);
    // 作品の情報（コマ数・fps・大きさ・制作時間）は用紙の上に並べる（淡い色の
    // 箱に入れると、下の設定の面とも違う3つ目の面になっていた）。
    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            if (work.projectFrameCount > 0)
              _ProjectMetaItem(
                icon: Icons.movie_outlined,
                text: '${work.projectFrameCount}f',
              ),
            if (work.projectFps > 0)
              _ProjectMetaItem(
                icon: Icons.speed_rounded,
                text: l10n.pcStatusFps(work.projectFps),
              ),
            if (work.projectCanvasWidth > 0 && work.projectCanvasHeight > 0)
              _ProjectMetaItem(
                icon: Icons.aspect_ratio_rounded,
                text: '${work.projectCanvasWidth}×${work.projectCanvasHeight}',
              ),
            if (workTime.isNotEmpty || work.containsGenerativeAiImageOrVideo)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (workTime.isNotEmpty)
                    Flexible(
                      child: _ProjectMetaItem(
                        icon: Icons.timer_outlined,
                        text: workTime,
                      ),
                    ),
                  if (workTime.isNotEmpty &&
                      work.containsGenerativeAiImageOrVideo)
                    const SizedBox(width: 14),
                  if (work.containsGenerativeAiImageOrVideo)
                    Flexible(
                      child: _ProjectMetaItem(
                        key: const ValueKey('communityDetailAiImageVideoLabel'),
                        icon: Icons.smart_toy_outlined,
                        text: l10n.communityContainsGenerativeAiImageVideo,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ProjectMetaItem extends StatelessWidget {
  final IconData icon;
  final String text;

  const _ProjectMetaItem({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(text, style: TextStyle(fontSize: 12, color: color)),
        ),
      ],
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;
  final bool isLocked;

  /// Null for a work that is only viewed (a blocked author's work shown for
  /// now): the tag is then a plain label, not a disabled button.
  final VoidCallback? onTap;

  const _TagChip({
    required this.label,
    required this.isLocked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final key = ValueKey('communityDetailTag-$label');
    Widget mark(IconData icon) =>
        Icon(icon, size: 15, color: scheme.onSurfaceVariant);
    // 先頭はハッシュタグの文字ではなくタグの印にする。ロック中は
    // 南京錠も並べ、印の大きさ・線の雰囲気をそろえる
    // （所有者の指定、2026-12-09）。
    final chipLabel = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark(Icons.sell_outlined),
        if (isLocked) ...[const SizedBox(width: 4), mark(Icons.lock_outline)],
        const SizedBox(width: 4),
        Flexible(child: Text(label)),
      ],
    );
    final onTap = this.onTap;
    return Semantics(
      label: isLocked ? l10n.communityTagLockedMessage : null,
      child: onTap == null
          ? Chip(key: key, label: chipLabel)
          : ActionChip(key: key, label: chipLabel, onPressed: onTap),
    );
  }
}

class _NiarimVisibilitySwitch extends StatelessWidget {
  final bool isPublished;
  final VoidCallback onChanged;

  /// 大きな画面の左カラム（細い）では、アイコンをトグルの行へ寄せ、
  /// タイトルと説明文を全幅にする。スマホ・埋め込みは従来の横並び。
  final bool stacked;

  const _NiarimVisibilitySwitch({
    required this.isPublished,
    required this.onChanged,
    this.stacked = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final icon = Icon(
      isPublished ? Icons.public : Icons.lock_outline,
      color: isPublished
          ? AccentTextTheme.of(context)
          : scheme.onSurfaceVariant,
    );
    final title = Text(
      l10n.communityVisibilityCardTitle,
      style: localizedHeadingStyle(
        context,
        const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      ),
    );
    final description = Text(
      isPublished
          ? l10n.communityVisibilityPublishedDesc
          : l10n.communityVisibilityHiddenDesc,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: scheme.onSurfaceVariant,
        height: 1.4,
      ),
    );
    final toggle = Switch(value: isPublished, onChanged: (_) => onChanged());
    return InkWell(
      onTap: onChanged,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // アイコンはトグルの行へ寄せ、タイトルと説明文は
                  // カラムの全幅を使う（2026-12-09）。
                  title,
                  const SizedBox(height: 4),
                  description,
                  const SizedBox(height: 4),
                  Row(children: [icon, const Spacer(), toggle]),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  icon,
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [title, const SizedBox(height: 2), description],
                    ),
                  ),
                  const SizedBox(width: 8),
                  toggle,
                ],
              ),
      ),
    );
  }
}

/// The poster's 「AI画像・AI動画使用」 declaration, changeable after posting.
class _AiImageVideoSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// 大きな画面の左カラム（細い）では、アイコンをトグルの行へ寄せ、
  /// タイトルと説明文を全幅にする。スマホ・埋め込みは従来の横並び。
  final bool stacked;

  const _AiImageVideoSwitch({
    required this.value,
    required this.onChanged,
    this.stacked = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final icon = Icon(
      Icons.smart_toy_outlined,
      color: value ? AccentTextTheme.of(context) : scheme.onSurfaceVariant,
    );
    final title = Text(
      l10n.communityContainsGenerativeAiImageVideo,
      style: localizedHeadingStyle(
        context,
        const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      ),
    );
    final description = Text(
      l10n.communityContainsGenerativeAiImageVideoHelp,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: scheme.onSurfaceVariant,
        height: 1.4,
      ),
    );
    final toggle = Switch(
      key: const ValueKey('communityDetailAiImageVideoSwitch'),
      value: value,
      onChanged: onChanged,
    );
    return InkWell(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // アイコンはトグルの行へ寄せ、タイトルと説明文は
                  // カラムの全幅を使う（2026-12-09）。
                  title,
                  const SizedBox(height: 4),
                  description,
                  const SizedBox(height: 4),
                  Row(children: [icon, const Spacer(), toggle]),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  icon,
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [title, const SizedBox(height: 2), description],
                    ),
                  ),
                  const SizedBox(width: 8),
                  toggle,
                ],
              ),
      ),
    );
  }
}
