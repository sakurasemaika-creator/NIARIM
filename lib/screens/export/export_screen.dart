import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../widgets/bottom_action_bar.dart';
import '../../widgets/menu_surface.dart';
import '../../widgets/premium_lock_widget.dart';
import '../../engine/export_audio.dart';
import '../../engine/export_engine.dart';
import '../../l10n/app_localizations.dart';
import '../../models/project.dart';
import '../../models/scene.dart';
import '../../services/material_service.dart';
import '../../services/work_folder_service.dart';
import '../../services/premium_service.dart';
import '../../services/project_service.dart';
import '../../services/settings_service.dart';
import '../../services/review_prompt_service.dart';
import 'widgets/export_complete_dialog.dart';
import '../../widgets/labeled_slider.dart';
import '../../widgets/progress_dialog.dart';
import '../../widgets/responsive.dart';
import '../../widgets/pc_density.dart';
import '../../widgets/help_button.dart';
import '../../widgets/fallback_back_button.dart';
import '../../config/accent_text_theme.dart';
import '../../config/font_fallback.dart';
import '../home/widgets/exported_work_thumbnail_dialog.dart';
import 'widgets/export_preset_selector.dart';
import '../../models/export_preset.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/grouped_sheet.dart';
import '../../utils/clock_duration_label.dart';
import '../../utils/file_failure_reason.dart';
import '../../widgets/icon_notice.dart';
import '../../utils/scene_label.dart';
import '../../utils/file_size_label.dart';
import '../../widgets/ad_banner_mock_widget.dart' show adMockMaterialPageRoute;
import '../community/community_post_screen.dart';
import '../../widgets/keep_together_text.dart';
export '../../models/export_preset.dart';

class ExportScreen extends StatefulWidget {
  final String projectId;

  /// 作品広場の投稿の画面から開いた書き出し（所有者の指摘、2026-12-04：
  /// 投稿する動画を作品一覧から選べず、プロジェクトしか無い人は投稿の仕方が
  /// 分からなかった）。YouTubeに上げられないGIFは出さず、書き出し終えたら
  /// 「この動画で投稿する」で書き出したファイルの場所を返して閉じる。
  final bool forPost;

  const ExportScreen({
    super.key,
    required this.projectId,
    this.forPost = false,
    this.reviewPromptService,
  });

  /// テスト用の差し替え。省略時は [ReviewPromptService.instance]。
  final ReviewPromptService? reviewPromptService;

  @override
  State<ExportScreen> createState() => _ExportScreenState();

  @visibleForTesting
  static ({int width, int height}) debugSizeAt(
    Project project,
    double share, {
    bool evenSides = false,
  }) => _ExportScreenState._sizeAt(project, share, evenSides: evenSides);
}

class _ExportScreenState extends State<ExportScreen> {
  ExportFormat _format = ExportFormat.mp4;
  ExportPreset _preset = ExportPreset.standard;
  bool _isExporting = false;
  bool _startingExport = false;
  double _progress = 0;
  String? _error;
  final _errorKey = GlobalKey();
  final _settingsKey = GlobalKey();
  DialogRoute<void>? _progressRoute;
  VoidCallback? _refreshProgressDialog;
  // 誤タップ対応のキャンセルボタン。フレーム生成中のみ
  // 実際に中断できる（最終エンコード処理自体は安全に中断する手段がない
  // ため、その段階でのキャンセルは処理完了後に出力ファイルを破棄する形で
  // 反映される）。
  ExportCancelToken? _cancelToken;

  /// 書き出しの段階（コマ→音声→最終生成）。最終工程は進捗が99%で
  /// 止まって見えるので、段階の文で進んでいることを示す。
  ExportStage _stage = ExportStage.frames;
  // 「カスタム」選択時のみ編集可能なFPS（「カスタム」タップで
  // アコーディオン展開して詳細設定を表示する）
  int _customFps = 30;

  // What to export, how large and how clean (the owner's choice,
  // 2026-11-27): one scene and a span of its frames (null: every scene),
  // the size as a share of the work's, and the encoder's quality.
  String? _rangeSceneId;
  RangeValues? _frameSpan;
  double _sizeShare = 1;
  ExportQuality _quality = ExportQuality.standard;
  static const List<double> _sizeShares = [1, 2 / 3, 1 / 2];
  bool _exportingSequence = false;

  /// The work's export size times [share]. With [evenSides] (MP4, whose
  /// hardware encoder needs even sides) each side is rounded to an even
  /// number of pixels, at 100% too: an odd-sized canvas used to go to
  /// the encoder as-is and could fail there. The other formats keep an
  /// odd size exactly (WebM and AVI encode it, a GIF and PNGs have no
  /// such need), so only the MP4 size is rounded, and the size shown
  /// follows the chosen format.
  static ({int width, int height}) _sizeAt(
    Project project,
    double share, {
    bool evenSides = false,
  }) {
    int side(int full) {
      final scaled = full * share;
      return evenSides
          ? math.max(2, (scaled / 2).round() * 2)
          : math.max(1, scaled.round());
    }

    return (
      width: side(project.exportWidth),
      height: side(project.exportHeight),
    );
  }

  bool get _evenSides => _format == ExportFormat.mp4;

  /// The chosen scene and frames, or null for the whole work. A scene that
  /// no longer exists falls back to the whole work.
  ExportWindow? _windowFor(List<Scene> scenes) {
    final scene = scenes.where((s) => s.id == _rangeSceneId).firstOrNull;
    if (scene == null || scene.frames.isEmpty) return null;
    final last = scene.frames.length - 1;
    final span = _frameSpan;
    final start = (span?.start.round() ?? 0).clamp(0, last);
    final end = (span?.end.round() ?? last).clamp(start, last);
    return ExportWindow(sceneId: scene.id, start: start, end: end);
  }

  /// 書き出しの設定（形式・プリセット・FPS）を変える。前の書き出しの失敗の
  /// 文は、その設定での失敗なので消す（残すと、変えた設定でも失敗するように
  /// 読めた）。
  void _changeSettings(VoidCallback change) => setState(() {
    change();
    _error = null;
  });
  static const int _minCustomFps = 12;
  static const int _maxCustomFps = 60;

  int get _fps => switch (_preset) {
    ExportPreset.standard => 30,
    ExportPreset.highQuality => 60,
    ExportPreset.custom => _customFps,
  };

  @override
  void initState() {
    super.initState();
    // 最後に選んだ形式で始める（以前は開くたびにMP4へ戻った）。
    _format =
        ExportFormat.values.asNameMap()[context
            .read<SettingsService?>()
            ?.exportFormat] ??
        ExportFormat.mp4;
    if (widget.forPost && _format == ExportFormat.gif) {
      _format = ExportFormat.mp4;
    }
    // プリセット・カスタムFPS・大きさ・画質も最後に選んだもので始める。
    final settings = context.read<SettingsService?>();
    _preset =
        ExportPreset.values.asNameMap()[settings?.exportPreset] ??
        ExportPreset.standard;
    final customFps = settings?.exportCustomFps;
    if (customFps != null) {
      _customFps = customFps.clamp(_minCustomFps, _maxCustomFps);
    }
    final sizeShare = settings?.exportSizeShare;
    if (sizeShare != null) {
      // 選べる割合のうち一番近いもの（保存の丸めで少しずれる）。
      _sizeShare = _sizeShares.reduce(
        (a, b) => (a - sizeShare).abs() <= (b - sizeShare).abs() ? a : b,
      );
    }
    _quality =
        ExportQuality.values.asNameMap()[settings?.exportQuality] ??
        ExportQuality.standard;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<PremiumService>().refreshBenefits());
    });
  }

  /// NIARIMの公式の印を付けるか（MP4・WebM・AVIは最後のエンドマーク、GIFは
  /// 隅のロゴ）。
  bool _officialMarkDue(
    PremiumService premium,
    bool? projectHidden,
    bool defaultHidden,
  ) => premium.shouldAppendOfficialEndCard(
    projectHidden: projectHidden,
    defaultHidden: defaultHidden,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final premium = context.watch<PremiumService>();
    // 書き出すコマが無ければ開始できない（画面側で止める。以前は開始して
    // から失敗した）。
    final scenes = context.watch<ProjectService>().scenesOf(widget.projectId);
    final hasFrames =
        ExportTiming(
          sourceFps: 1,
          outputFps: 1,
          window: _windowFor(scenes),
        ).framesIn(scenes) >
        0;
    return Scaffold(
      appBar: AppBar(
        // 履歴が無いとき（直接開いたとき）はホームへ戻れるようにする。
        leading: const FallbackBackButton(fallbackPath: '/home'),
        titleSpacing: desktopCenteredTitleSpacing(
          context,
          maxWidth: MediaQuery.sizeOf(context).width >= 1024 ? 1040 : null,
        ),
        title: FitOrHideTitle(l10n.exportScreenTitle),
        actions: const [HelpButton(topic: '動画書き出し（MP4）')],
      ),
      body: _buildSettings(l10n, premium),
      bottomNavigationBar: BottomActionBar(
        // 本文と同じ幅に揃える（幅900px以上は1040px）。
        maxWidth: MediaQuery.sizeOf(context).width >= 1024 ? 1040 : null,
        // 下端の余白は24px（以前は8pxで、1280×1000では「書き出し開始」
        // ボタンが画面の下端に接して見えた）。
        bottomPadding: 24,
        child: Builder(
          builder: (context) {
            // 本文が1040pxに広がる幅（1024px以上）では全幅の帯にせず、
            // 右寄せの通常ボタンにする（高さはPC密度の40px）。
            final wide = MediaQuery.sizeOf(context).width >= 1024;
            final button = FilledButton.icon(
              onPressed:
                  _isExporting ||
                      _startingExport ||
                      premium.isCheckingBenefits ||
                      !hasFrames
                  ? null
                  : _startExport,
              icon: const Icon(Icons.file_download),
              label: Text(
                premium.benefitsVerificationUnavailable
                    ? l10n.exportCurrentConditions
                    : l10n.exportStartButton,
                textAlign: TextAlign.center,
              ),
              style: FilledButton.styleFrom(
                minimumSize: Size.fromHeight(
                  isPcDensityContext(context) ? 40 : 48,
                ),
              ),
            );
            return wide
                ? Align(
                    alignment: AlignmentDirectional.centerEnd,
                    heightFactor: 1,
                    child: SizedBox(width: 320, child: button),
                  )
                : button;
          },
        ),
      ),
    );
  }

  Widget _buildSettings(AppLocalizations l10n, PremiumService premium) {
    final projects = context.watch<ProjectService>();
    final settings = context.watch<SettingsService?>();
    final project = projects.projects
        .where((p) => p.id == widget.projectId)
        .firstOrNull;
    final scenes = projects.scenesOf(widget.projectId);
    final sourceFps = project?.fps ?? _fps;
    final window = _windowFor(scenes);
    final needsLongExport =
        ExportTiming(
              sourceFps: sourceFps,
              outputFps: sourceFps,
              window: window,
            ).framesIn(scenes) >
            90 * sourceFps &&
        !premium.isFeatureAvailable(PremiumFeature.unlimitedDuration);
    final timing = ExportTiming(
      sourceFps: sourceFps,
      outputFps: _fps,
      maxSeconds: needsLongExport ? 90 : null,
      window: window,
    );
    // 四捨五入した秒（切り捨てると0.5秒の書き出しが「00:00」と出た）。
    // 1コマでもあれば1秒以上にする。
    final outputFrames = timing.outputFrames(scenes);
    final wholeSeconds = outputFrames <= 0
        ? 0
        : math.max(1, (outputFrames / _fps).round());
    final duration = clockDurationLabel(
      MaterialLocalizations.of(context),
      wholeSeconds,
    );
    // GIFの容量の推定（大きいときは書き出す前に警告する）。
    final gifEstimate = project == null || _format != ExportFormat.gif
        ? 0
        : estimatedGifBytes(
            width: _sizeAt(project, _sizeShare).width,
            height: _sizeAt(project, _sizeShare).height,
            frames: outputFrames,
          );
    final officialMark = _officialMarkDue(
      premium,
      project?.hideEndCard,
      settings?.endCardDefaultHiddenForPremium ?? true,
    );
    final verificationUnavailable = premium.benefitsVerificationUnavailable;
    final locale = Localizations.localeOf(context);
    final colors = Theme.of(context).colorScheme;
    // Rows on a sheet (the menu background) take the sheet's text colours.
    final sheetColors = menuSurfaceScheme(context);
    final formats = [
      (ExportFormat.mp4, l10n.exportFormatMp4, l10n.exportFormatMp4Subtitle),
      if (!widget.forPost)
        (ExportFormat.gif, l10n.exportFormatGif, l10n.exportFormatGifSubtitle),
      (
        ExportFormat.webm,
        l10n.helpTransparentWebmTitle,
        l10n.exportFormatWebmSubtitle,
      ),
      (ExportFormat.avi, l10n.exportFormatAvi, l10n.exportFormatAviSubtitle),
    ];
    // 見出しは中身（選ぶもの）より控えめな小さい見出しにし、下の面の文字の
    // 始まりにそろえる（以前は15pxの太字で、選ぶものより目立っていた）。
    // 位置と書式は下の面（GroupedSheet）のまとまりの名前と同じ。
    Widget sectionLabel(String text) => Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: GroupedSheet.rowInset,
          bottom: 8,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            color: colors.onSurfaceVariant,
            fontFamily: headingFontFamilyFor(locale),
            fontFamilyFallback: headingFontFallbackFor(locale),
          ),
        ),
      ),
    );
    final presetSection = <Widget>[
      KeyedSubtree(
        key: _settingsKey,
        child: sectionLabel(l10n.exportPresetSection),
      ),
      ExportPresetSelector(
        value: _preset,
        onChanged: _isExporting
            ? null
            : (value) {
                _changeSettings(() => _preset = value);
                unawaited(
                  context.read<SettingsService?>()?.setExportPreset(value.name),
                );
              },
      ),
      // 「カスタム」選択時のみ詳細設定を展開表示する（初心者はプリセットを
      // 選ぶだけで書き出しが完了する。詳細設定は「カスタム」タップ時のみ表示）。
      // OSの「動きを減らす」設定では展開のアニメーションを出さない。
      AnimatedSize(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        child: _preset != ExportPreset.custom
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(top: 16),
                child: GroupedSheet(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.exportAdvancedSettings,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              fontFamily: headingFontFamilyFor(locale),
                              fontFamilyFallback: headingFontFallbackFor(
                                locale,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          LabeledSlider(
                            label: l10n.exportFpsLabel,
                            value: _customFps.toDouble(),
                            min: _minCustomFps.toDouble(),
                            max: _maxCustomFps.toDouble(),
                            divisions: _maxCustomFps - _minCustomFps,
                            sliderLabel: '$_customFps',
                            valueText: '$_customFps',
                            onChanged: _isExporting
                                ? null
                                : (v) => _changeSettings(
                                    () => _customFps = v.round(),
                                  ),
                            onChangeEnd: (v) => unawaited(
                              context
                                  .read<SettingsService?>()
                                  ?.setExportCustomFps(v.round()),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    ];
    // 形式は1枚の面に並べ、行の間は細い線で分ける（以前は1つずつ枠の付いた
    // カードを7pxずつ空けて積み、選んだ形式は灰色の塗り＋差し色の枠で、
    // 画面の主役の「書き出し開始」と同じ強さで目立っていた）。選んだ形式は
    // 丸の印と、題の差し色で示す。
    final accentText = AccentTextTheme.of(context);
    final formatSection = <Widget>[
      RadioGroup<ExportFormat>(
        groupValue: _format,
        onChanged: (v) {
          // The rows are disabled while exporting; this guards any
          // other route (keyboard, switch access) to the same change.
          if (_isExporting || v == null) return;
          _changeSettings(() => _format = v);
          unawaited(context.read<SettingsService?>()?.setExportFormat(v.name));
        },
        child: GroupedSheet(
          title: l10n.exportFormatSection,
          // 投稿の画面から開いたときは、GIFを出さない理由と、書き出した動画を
          // そのまま投稿に使えることを書く。
          footer: widget.forPost ? l10n.exportForPostNote : null,
          // 線は形式の名前の書き始めから（行の余白8px＋丸い印の40px＋間16px）。
          dividerIndent: 64,
          children: [
            for (final (format, title, description) in formats)
              RadioListTile<ExportFormat>(
                // PCでは題13px・説明11px＋上下余白で、説明の下端が次行の
                // 題に重なって見えない高さを確保する。
                dense: isPcDensityContext(context),
                visualDensity: isPcDensityContext(context)
                    ? const VisualDensity(vertical: 1)
                    : null,
                enabled: !_isExporting,
                value: format,
                selected: _format == format,
                // 選んだ行も面の色のまま（塗りで選んだと示さない）。
                selectedTileColor: Colors.transparent,
                contentPadding: EdgeInsetsDirectional.only(
                  start: 8,
                  end: 16,
                  top: isPcDensityContext(context) ? 5 : 0,
                  bottom: isPcDensityContext(context) ? 5 : 0,
                ),
                title: Text(
                  title,
                  style: TextStyle(
                    fontSize: isPcDensityContext(context) ? 13 : 15,
                    height: kHeadingLineHeight,
                    color: _format == format
                        ? accentText
                        : sheetColors.onSurface,
                    fontFamily: headingFontFamilyFor(locale),
                    fontFamilyFallback: headingFontFallbackFor(locale),
                  ),
                ),
                subtitle: wordsText(
                  context,
                  description,
                  style: TextStyle(
                    fontSize: isPcDensityContext(context) ? 11 : 13,
                    height: isPcDensityContext(context) ? 1.35 : 1.45,
                    color: sheetColors.onSurfaceVariant,
                    fontFamily: bodyFontFamilyFor(locale),
                    fontFamilyFallback: bodyFontFallbackFor(locale),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
    final rangeScene = scenes.where((s) => s.id == _rangeSceneId).firstOrNull;
    Widget chips<T>(
      List<(T, String, Key)> options,
      T value,
      void Function(T) on,
    ) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (option, label, key) in options)
          ChoiceChip(
            key: key,
            label: Text(label),
            labelPadding: isPcDensityContext(context)
                ? const EdgeInsets.symmetric(horizontal: 2)
                : null,
            padding: isPcDensityContext(context)
                ? const EdgeInsets.symmetric(horizontal: 6, vertical: 3)
                : null,
            selected: value == option,
            onSelected: _isExporting
                ? null
                : (_) => _changeSettings(() => on(option)),
          ),
      ],
    );
    final rangeSection = <Widget>[
      GroupedSheet(
        title: l10n.exportRangeSection,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                chips<String?>(
                  [
                    (
                      null,
                      l10n.exportRangeAllScenes,
                      const ValueKey('exportRangeAll'),
                    ),
                    for (final scene in scenes)
                      (
                        scene.id,
                        sceneLabel(l10n, scene),
                        ValueKey('exportRangeScene-${scene.id}'),
                      ),
                  ],
                  _rangeSceneId,
                  (id) {
                    _rangeSceneId = id;
                    _frameSpan = null;
                  },
                ),
                if (rangeScene != null && rangeScene.frames.length > 1) ...[
                  const SizedBox(height: 8),
                  // アプリのほかのスライダーと同じ形（1行目に名前と範囲、2行目に
                  // 帯、3行目に開始・終了の［－］値［＋］〔値を押すと打てる〕）。
                  LabeledRangeSlider(
                    sliderKey: const ValueKey('exportRangeFrames'),
                    valueKey: const ValueKey('exportRangeFramesText'),
                    label: l10n.timelineStackScopeRange,
                    valueText: l10n.layerPanelRangeFrameSpan(
                      (window?.start ?? 0) + 1,
                      (window?.end ?? 0) + 1,
                    ),
                    startLabel: l10n.layerPanelRangeStartFrameLabel,
                    endLabel: l10n.layerPanelRangeEndFrameLabel,
                    orderError: l10n.layerPanelRangeOrderError,
                    shownOffset: 1,
                    sideText: (v) => 'F${v.round() + 1}',
                    min: 0,
                    max: (rangeScene.frames.length - 1).toDouble(),
                    divisions: rangeScene.frames.length - 1,
                    values: RangeValues(
                      (window?.start ?? 0).toDouble(),
                      (window?.end ?? rangeScene.frames.length - 1).toDouble(),
                    ),
                    labels: RangeLabels(
                      'F${(window?.start ?? 0) + 1}',
                      'F${(window?.end ?? 0) + 1}',
                    ),
                    onChanged: _isExporting
                        ? null
                        : (v) => _changeSettings(() => _frameSpan = v),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ];
    final sizeSection = <Widget>[
      GroupedSheet(
        title: l10n.exportSizeQualitySection,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (project != null)
                  chips<double>(
                    [
                      for (final share in _sizeShares)
                        (
                          share,
                          '${_sizeAt(project, share, evenSides: _evenSides).width} × ${_sizeAt(project, share, evenSides: _evenSides).height}',
                          ValueKey('exportSize-${share.toStringAsFixed(2)}'),
                        ),
                    ],
                    _sizeShare,
                    (share) {
                      _sizeShare = share;
                      unawaited(
                        context.read<SettingsService?>()?.setExportSizeShare(
                          share,
                        ),
                      );
                    },
                  ),
                // A GIF has no quality setting (its colours are its own).
                if (_format != ExportFormat.gif) ...[
                  const SizedBox(height: 12),
                  chips<ExportQuality>(
                    [
                      (
                        ExportQuality.small,
                        l10n.exportQualitySmall,
                        const ValueKey('exportQuality-small'),
                      ),
                      (
                        ExportQuality.standard,
                        l10n.exportPresetStandard,
                        const ValueKey('exportQuality-standard'),
                      ),
                      (
                        ExportQuality.high,
                        l10n.exportQualityHigh,
                        const ValueKey('exportQuality-high'),
                      ),
                    ],
                    _quality,
                    (quality) {
                      _quality = quality;
                      unawaited(
                        context.read<SettingsService?>()?.setExportQuality(
                          quality.name,
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      // Still pictures cannot be posted: not offered from the post screen.
      if (!widget.forPost) ...[
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const ValueKey('exportFrameSequence'),
            onPressed:
                _isExporting ||
                    _startingExport ||
                    project == null ||
                    outputFrames <= 0
                ? null
                : () => _exportFrameSequence(project),
            icon: const Icon(Icons.photo_library_outlined),
            label: wordsText(context, l10n.exportSequenceButton),
          ),
        ),
      ],
    ];
    final outputDetails = <Widget>[
      DefaultTextStyle.merge(
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: colors.onSurfaceVariant,
          height: 1.45,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 3,
          children: [
            if (project != null)
              Text(
                '${_sizeAt(project, _sizeShare, evenSides: _evenSides).width} × ${_sizeAt(project, _sizeShare, evenSides: _evenSides).height} px · ${l10n.pcStatusFps(_fps)}',
                style: TextStyle(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                  fontFamily: headingFontFamilyFor(locale),
                  fontFamilyFallback: headingFontFallbackFor(locale),
                ),
              ),
            wordsText(
              context,
              !officialMark
                  ? l10n.exportOutputWithoutEndCard(duration)
                  : _format == ExportFormat.gif
                  ? l10n.exportOutputWithCornerLogo(duration)
                  : l10n.exportOutputWithEndCard(duration),
              key: const ValueKey('exportOutputSummary'),
            ),
            wordsText(context, l10n.exportKeepsPlaybackTime),
            // 作品が見つからないときも開始ボタンは無効になる（コマが無い
            // 扱い）。理由は「コマがありません」ではなく、見つからない
            // ことを出す（以前は開始を押したときのポップアップでしか
            // 分からず、無効化でその経路に届かなくなっていた）。
            if (project == null)
              IconNotice.caution(
                l10n.exportProjectNotFoundError,
                key: const ValueKey('exportProjectNotFound'),
              )
            else if (outputFrames <= 0)
              IconNotice.caution(
                l10n.exportNoFrames,
                key: const ValueKey('exportNoFrames'),
              ),
            if (gifEstimate >= gifSizeWarningBytes)
              IconNotice.caution(
                l10n.exportGifSizeWarning(fileSizeLabel(l10n, gifEstimate)),
                key: const ValueKey('exportGifSizeWarning'),
              ),
            // The output frame rate is not applied silently: the preview
            // plays at the work's own rate, or at this one when asked.
            if (project != null && project.fps != _fps) ...[
              wordsText(
                context,
                l10n.exportFpsDiffersNote(project.fps, _fps),
                key: const ValueKey('exportFpsDiffersNote'),
              ),
              if (project.fps >= _minCustomFps && project.fps <= _maxCustomFps)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: const ValueKey('exportUseWorkFps'),
                    onPressed: _isExporting
                        ? null
                        : () {
                            _changeSettings(() {
                              _preset = ExportPreset.custom;
                              _customFps = project.fps;
                            });
                            final settings = context.read<SettingsService?>();
                            unawaited(
                              settings?.setExportPreset(
                                ExportPreset.custom.name,
                              ),
                            );
                            unawaited(
                              settings?.setExportCustomFps(project.fps),
                            );
                          },
                    child: wordsText(
                      context,
                      l10n.exportUseWorkFps(project.fps),
                    ),
                  ),
                ),
              // Or see the export's frames at its rate: back on the
              // timeline, whose preview then plays at this rate (not from the
              // post screen, which waits for the finished video).
              if (!widget.forPost && GoRouter.of(context).canPop())
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: const ValueKey('exportPreviewAtFps'),
                    onPressed: _isExporting
                        ? null
                        : () => context.pop<int>(_fps),
                    child: wordsText(context, l10n.exportPreviewAtFps(_fps)),
                  ),
                ),
            ],
          ],
        ),
      ),
      if (needsLongExport) ...[
        wordsText(context, l10n.exportLongProjectNote),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => context.push(
              '/help?topic=${Uri.encodeComponent('特典の期限が切れたら')}',
            ),
            child: Text(l10n.helpPremiumExpiryTitle),
          ),
        ),
      ],
      if (premium.isCheckingBenefits)
        Text(l10n.exportBenefitsChecking)
      else if (verificationUnavailable) ...[
        Text(l10n.exportBenefitsUnavailable),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: _isExporting ? null : premium.refreshBenefits,
            child: Text(l10n.exportRetryBenefits),
          ),
        ),
      ],
      const SizedBox(height: 12),
      if (_error != null)
        Semantics(
          key: _errorKey,
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: IconNotice.caution(_error!),
          ),
        ),
    ];
    // 幅900px以上のPCでは本文を1040pxまで広げて2カラムで一覧表示する
    // （下部バーも同じ1040pxに揃える）。それより狭い画面は従来どおり。
    final wideExport = MediaQuery.sizeOf(context).width >= 1024;
    return desktopCentered(
      context,
      LayoutBuilder(
        builder: (context, constraints) {
          // 末尾は固定の「書き出し開始」段のすぐ上で切れて見えないよう
          // 下に余白を取る。
          const padding = EdgeInsets.fromLTRB(16, 16, 16, 40);
          const columnGap = 20.0;
          final columnWidth =
              (constraints.maxWidth - padding.horizontal - columnGap) / 2;
          // When the preset column gets too narrow for a scaled label, keep
          // both controls in the full-width layout.
          final minColumnWidth =
              MediaQuery.textScalerOf(context).scale(14) * 8 + 24;
          // 低い横画面（高さ380px未満）に加え、幅900px以上のPCでも
          // 2カラムにして、開閉やスクロールなしに設定を一覧できるようにする。
          final sideBySide =
              columnWidth >= minColumnWidth &&
              ((constraints.maxWidth >= 560 && constraints.maxHeight < 380) ||
                  constraints.maxWidth >= 1024);
          return SingleChildScrollView(
            padding: padding,
            child: sideBySide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: columnGap,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ...presetSection,
                            const SizedBox(height: 24),
                            ...sizeSection,
                            const SizedBox(height: 24),
                            ...outputDetails,
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ...formatSection,
                            const SizedBox(height: 24),
                            ...rangeSection,
                          ],
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...presetSection,
                      const SizedBox(height: 24),
                      // まとまりの間はどこも24px（ほかの設定の画面と同じ）。
                      ...formatSection,
                      const SizedBox(height: 24),
                      ...rangeSection,
                      const SizedBox(height: 24),
                      ...sizeSection,
                      const SizedBox(height: 24),
                      ...outputDetails,
                    ],
                  ),
          );
        },
      ),
      maxWidth: wideExport ? 1040 : null,
    );
  }

  /// Scrolls the settings (the presets, at the top) into view, to choose
  /// them for another export.
  void _revealSettings() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _settingsKey.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 200),
        );
      }
    });
  }

  void _revealError() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _errorKey.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          alignment: 1,
          duration: const Duration(milliseconds: 180),
        );
      }
    });
  }

  Future<void> _startExport() async {
    final l10n = AppLocalizations.of(context)!;
    final projectService = context.read<ProjectService>();
    final premiumService = context.read<PremiumService>();

    if (_startingExport || _isExporting || premiumService.isCheckingBenefits) {
      return;
    }
    if (projectService.hasOutdatedAutofillLayers(widget.projectId)) {
      setState(() => _startingExport = true);
      final proceed = await _confirmOutdatedAutofill();
      if (!mounted) return;
      setState(() => _startingExport = false);
      if (proceed != true || premiumService.isCheckingBenefits) return;
    }

    final project = projectService.projects
        .where((p) => p.id == widget.projectId)
        .firstOrNull;
    if (project == null) {
      setState(() => _error = l10n.exportProjectNotFoundError);
      _revealError();
      await _showExportFailedDialog(reason: l10n.exportProjectNotFoundError);
      return;
    }
    final scenes = projectService.scenesOf(widget.projectId);
    final window = _windowFor(scenes);
    // 書き出すコマが無ければ画面側で止める（ボタンも無効だが、念のため）。
    if (ExportTiming(
          sourceFps: project.fps,
          outputFps: _fps,
          window: window,
        ).outputFrames(scenes) <=
        0) {
      setState(() => _error = l10n.exportNoFrames);
      _revealError();
      return;
    }
    final size = _sizeAt(project, _sizeShare, evenSides: _evenSides);
    // GIFの推定容量が大きいときは、書き出す前に確かめる。
    if (_format == ExportFormat.gif) {
      final estimate = estimatedGifBytes(
        width: size.width,
        height: size.height,
        frames: ExportTiming(
          sourceFps: project.fps,
          outputFps: _fps,
          window: window,
        ).outputFrames(scenes),
      );
      if (estimate >= gifSizeWarningBytes) {
        setState(() => _startingExport = true);
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            scrollable: true,
            title: Text(l10n.exportGifSizeWarningTitle),
            content: Text(
              l10n.exportGifSizeWarning(fileSizeLabel(l10n, estimate)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                key: const ValueKey('exportGifSizeContinue'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l10n.exportContinueButton),
              ),
            ],
          ),
        );
        if (!mounted) return;
        setState(() => _startingExport = false);
        if (proceed != true) return;
      }
    }
    final quality = _quality;
    final needsLongExport =
        ExportTiming(
              sourceFps: project.fps,
              outputFps: project.fps,
              window: window,
            ).framesIn(scenes) >
            90 * project.fps &&
        !premiumService.isFeatureAvailable(PremiumFeature.unlimitedDuration);
    if (needsLongExport) {
      setState(() => _startingExport = true);
      final proceed = await showPremiumBanner(
        context,
        feature: PremiumFeature.unlimitedDuration,
        title: l10n.premiumBannerFullExportTitle,
        reason: l10n.exportLongProjectNote,
        continueLabel: l10n.exportFirst90Seconds,
      );
      if (!mounted) return;
      setState(() => _startingExport = false);
      if (!proceed) return;
    }
    final maxSeconds = needsLongExport ? 90 : null;
    final format = _format;
    final fps = _fps;
    final defaultHidden =
        context.read<SettingsService?>()?.endCardDefaultHiddenForPremium ??
        true;
    final cancelToken = ExportCancelToken();
    _cancelToken = cancelToken;
    setState(() {
      _isExporting = true;
      _error = null;
      _progress = 0;
      _stage = ExportStage.frames;
    });
    _showProgressDialog(format);

    try {
      final tileManager = projectService.tileManagerOf(widget.projectId);
      final engine = ExportEngine();

      final totalFrames = ExportTiming(
        sourceFps: project.fps,
        outputFps: fps,
        maxSeconds: maxSeconds,
        window: window,
      ).outputFrames(scenes);

      void onProgress(int current, int total) {
        if (!mounted) return;
        _progress = current / total;
        _refreshProgressDialog?.call();
      }

      void onStage(ExportStage stage) {
        if (!mounted) return;
        _stage = stage;
        _refreshProgressDialog?.call();
      }

      // Capture the output conditions once before rendering the first frame.
      final officialMark = _officialMarkDue(
        premiumService,
        project.hideEndCard,
        defaultHidden,
      );
      final shouldAppendEndCard = officialMark && format != ExportFormat.gif;

      // The timeline's sounds (audio clips and the sound of video
      // materials), placed as the timeline plays them. A GIF has no sound.
      final materials = context.read<MaterialService>();
      final audio = format == ExportFormat.gif
          ? ExportAudioPlan.empty
          : await buildExportAudioPlan(
              scenes: scenes,
              sourceFps: project.fps,
              maxSeconds: maxSeconds,
              window: window,
              pathOf: (id) => materials.pathOf(widget.projectId, id),
            );
      // The video materials this job reads, fixed before the first frame so
      // a material changed during the export does not change what it shows.
      final videoMaterials = await materials.videoSnapshotOf(widget.projectId);

      String outputPath;
      switch (format) {
        case ExportFormat.mp4:
          outputPath = await engine.exportMp4(
            projectName: project.name,
            scenes: scenes,
            tileManager: tileManager,
            fps: fps,
            sourceFps: project.fps,
            maxSeconds: maxSeconds,
            window: window,
            drawingWidth: project.drawingWidth,
            drawingHeight: project.drawingHeight,
            width: size.width,
            height: size.height,
            backgroundColor: project.backgroundColor,
            appendEndCard: shouldAppendEndCard,
            quality: quality,
            audio: audio,
            onProgress: onProgress,
            onStage: onStage,
            cancelToken: cancelToken,
            videoMaterials: videoMaterials,
          );
        case ExportFormat.gif:
          outputPath = await engine.exportGif(
            projectName: project.name,
            scenes: scenes,
            tileManager: tileManager,
            fps: fps,
            sourceFps: project.fps,
            maxSeconds: maxSeconds,
            window: window,
            drawingWidth: project.drawingWidth,
            drawingHeight: project.drawingHeight,
            width: size.width,
            height: size.height,
            backgroundColor: project.backgroundColor,
            cornerLogo: officialMark,
            onProgress: onProgress,
            onStage: onStage,
            cancelToken: cancelToken,
            videoMaterials: videoMaterials,
          );
        case ExportFormat.webm:
          outputPath = await engine.exportWebm(
            projectName: project.name,
            scenes: scenes,
            tileManager: tileManager,
            fps: fps,
            sourceFps: project.fps,
            maxSeconds: maxSeconds,
            window: window,
            drawingWidth: project.drawingWidth,
            drawingHeight: project.drawingHeight,
            width: size.width,
            height: size.height,
            backgroundColor: project.backgroundColor,
            appendEndCard: shouldAppendEndCard,
            quality: quality,
            audio: audio,
            onProgress: onProgress,
            onStage: onStage,
            cancelToken: cancelToken,
            videoMaterials: videoMaterials,
          );
        case ExportFormat.avi:
          outputPath = await engine.exportAvi(
            projectName: project.name,
            scenes: scenes,
            tileManager: tileManager,
            fps: fps,
            sourceFps: project.fps,
            maxSeconds: maxSeconds,
            window: window,
            drawingWidth: project.drawingWidth,
            drawingHeight: project.drawingHeight,
            width: size.width,
            height: size.height,
            backgroundColor: project.backgroundColor,
            appendEndCard: shouldAppendEndCard,
            quality: quality,
            audio: audio,
            onProgress: onProgress,
            onStage: onStage,
            cancelToken: cancelToken,
            videoMaterials: videoMaterials,
          );
      }

      _closeProgressDialog();
      if (!mounted) return;
      setState(() {
        _isExporting = false;
        _cancelToken = null;
      });
      if (cancelToken.isCancelled) {
        // 最終エンコード段階でキャンセルされていた場合：処理自体は完了して
        // いるが、キャンセル操作の意図に沿って出力ファイルを破棄する
        // （最終エンコードは安全に中断する手段がないため事後処理となる）。
        try {
          File(outputPath).deleteSync();
        } catch (_) {}
        _showCancelledSnackBar();
        return;
      }
      // The completed file is unchanged. Generate only a small standalone
      // cover in the background so the completion dialog appears immediately;
      // the saved-work list also retries when an app is relaunched mid-cache.
      unawaited(ExportedWorkCoverStore.ensureCached(File(outputPath)));
      // 書き出し完了のたびに評価を依頼する（所有者の決定、2026-12-24）。
      // 完了ダイアログの前に呼ぶ：次の作業（投稿など）へ移ってから
      // 割り込まないため。表示されるかはGoogle側の表示制限に委ねる。
      await (widget.reviewPromptService ?? ReviewPromptService.instance)
          .requestAfterExport();
      if (!mounted) return;
      await _showCompleteDialog(
        outputPath,
        totalFrames,
        soundsLeftOut: engine.audioLeftOut,
        videosLeftOut: engine.videoLeftOut,
      );
    } on ExportCancelledException {
      _closeProgressDialog();
      if (!mounted) return;
      setState(() {
        _isExporting = false;
        _cancelToken = null;
      });
      _showCancelledSnackBar();
    } catch (e) {
      _closeProgressDialog();
      if (mounted) {
        final reason = fileFailureReason(l10n, e);
        setState(() {
          _isExporting = false;
          _cancelToken = null;
          _error = l10n.exportFailedError(reason);
        });
        _revealError();
        await _showExportFailedDialog(reason: reason, onRetry: _startExport);
      }
    }
  }

  /// Every exported frame (the chosen scene and frames, or all of them) as
  /// numbered PNGs at the chosen size, gathered in a folder of their own in
  /// the works list (the owner's choice, 2026-11-27).
  Future<void> _exportFrameSequence(Project project) async {
    final l10n = AppLocalizations.of(context)!;
    final projectService = context.read<ProjectService>();
    final folders = context.read<WorkFolderService>();
    final materials = context.read<MaterialService>();
    final scenes = projectService.scenesOf(widget.projectId);
    final window = _windowFor(scenes);
    if (ExportTiming(
          sourceFps: project.fps,
          outputFps: project.fps,
          window: window,
        ).framesIn(scenes) <=
        0) {
      setState(() => _error = l10n.exportNoFrames);
      _revealError();
      return;
    }
    final size = _sizeAt(project, _sizeShare);
    final cancelToken = ExportCancelToken();
    _cancelToken = cancelToken;
    setState(() {
      _isExporting = true;
      _exportingSequence = true;
      _error = null;
      _progress = 0;
    });
    _showProgressDialog(null);
    try {
      final paths = await ExportEngine().exportFrameSequence(
        projectName: project.name,
        scenes: scenes,
        tileManager: projectService.tileManagerOf(widget.projectId),
        drawingWidth: project.drawingWidth,
        drawingHeight: project.drawingHeight,
        width: size.width,
        height: size.height,
        backgroundColor: project.backgroundColor,
        window: window,
        sourceFps: project.fps,
        cancelToken: cancelToken,
        videoMaterials: await materials.videoSnapshotOf(widget.projectId),
        onProgress: (current, total) {
          if (!mounted) return;
          _progress = current / total;
          _refreshProgressDialog?.call();
        },
      );
      final folder = await folders.createFolder(
        l10n.exportSequenceFolderName(project.name),
      );
      await folders.moveFilesToFolder([
        for (final path in paths) path.split(Platform.pathSeparator).last,
      ], folder.id);
      _closeProgressDialog();
      if (!mounted) return;
      setState(() {
        _isExporting = false;
        _exportingSequence = false;
        _cancelToken = null;
      });
      // 知らせは次の画面まで残るので、この画面を閉じた後に押されても開ける
      // ように、移る先は先に取っておく（この画面のcontextで移ると、閉じた
      // 後は例外になり何も起きなかった）。
      // 連番PNGの書き出し完了も同じく、完了のたびに評価を依頼する。
      await (widget.reviewPromptService ?? ReviewPromptService.instance)
          .requestAfterExport();
      if (!mounted) return;
      final router = GoRouter.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.exportSequenceDone(paths.length, folder.name)),
          action: SnackBarAction(
            label: l10n.exportOpenWorks,
            onPressed: () => router.go('/home?tab=works'),
          ),
          persist: false,
        ),
      );
    } on ExportCancelledException {
      _closeProgressDialog();
      if (!mounted) return;
      setState(() {
        _isExporting = false;
        _exportingSequence = false;
        _cancelToken = null;
      });
      _showCancelledSnackBar();
    } catch (e) {
      _closeProgressDialog();
      if (!mounted) return;
      final reason = fileFailureReason(l10n, e);
      setState(() {
        _isExporting = false;
        _exportingSequence = false;
        _cancelToken = null;
        _error = l10n.exportFailedError(reason);
      });
      _revealError();
      await _showExportFailedDialog(
        reason: reason,
        onRetry: () => _exportFrameSequence(project),
      );
    }
  }

  /// 処理中ダイアログ（動画書き出し・GIF生成・透過WebM生成時に
  /// プログレスバー下部へ正方形広告を表示、処理完了時に自動消去）。
  void _showProgressDialog(ExportFormat? format) {
    final l10n = AppLocalizations.of(context)!;
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          _refreshProgressDialog = () {
            if (ctx.mounted) setDialogState(() {});
          };
          return PopScope<void>(
            canPop: false,
            child: ProgressDialog(
              title: l10n.exportInProgressTitle,
              progress: _progress,
              // 段階を文で出す（最終工程は99%で止まって見えるため、
              // 音声合わせ・生成のどちらで待っているか分かるように）。
              subtitle: _exportingSequence
                  ? 'PNG'
                  : switch (_stage) {
                      ExportStage.frames =>
                        '${format?.name.toUpperCase() ?? ''} · ${l10n.exportStageFrames}',
                      ExportStage.mixingAudio => l10n.exportStageMixingAudio,
                      ExportStage.encoding =>
                        format == ExportFormat.gif
                            ? l10n.exportGifEncoding
                            : l10n.exportStageEncodingVideo,
                    },
              onCancel: () {
                _cancelToken?.cancel();
                _refreshProgressDialog?.call();
              },
              cancelHint: _cancelToken?.isCancelled == true
                  ? l10n.exportCancelHint
                  : null,
            ),
          );
        },
      ),
    );
    _progressRoute = route;
    unawaited(
      navigator.push(route).whenComplete(() {
        if (identical(_progressRoute, route)) {
          _progressRoute = null;
          _refreshProgressDialog = null;
        }
      }),
    );
  }

  /// 書き出しに失敗したときのポップアップ。画面下部の注意表示だけでは
  /// 気づきにくかった（所有者の依頼、2026-12-10）。閉じた後も画面内の
  /// 注意表示は残す。
  Future<void> _showExportFailedDialog({
    required String reason,
    Future<void> Function()? onRetry,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final retry = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(l10n.exportFailedTitle),
        content: Text(reason),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonClose),
          ),
          if (onRetry != null)
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.communityRetry),
            ),
        ],
      ),
    );
    if (retry == true && mounted) await onRetry?.call();
  }

  void _showCancelledSnackBar() {
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.exportCancelledSnackbar)));
  }

  void _closeProgressDialog() {
    final route = _progressRoute;
    _progressRoute = null;
    _refreshProgressDialog = null;
    if (route != null && route.isActive) {
      route.navigator?.removeRoute(route);
    }
  }

  Future<bool?> _confirmOutdatedAutofill() {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(l10n.exportOutdatedAutofillTitle),
        content: Text(l10n.exportOutdatedAutofillBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.exportContinueButton),
          ),
        ],
      ),
    );
  }

  Future<void> _showCompleteDialog(
    String outputPath,
    int totalFrames, {
    int soundsLeftOut = 0,
    int videosLeftOut = 0,
  }) async {
    final destination = await showDialog<ExportDestination>(
      context: context,
      builder: (_) => ExportCompleteDialog(
        file: File(outputPath),
        frames: totalFrames,
        soundsLeftOut: soundsLeftOut,
        videosLeftOut: videosLeftOut,
        forPost: widget.forPost,
      ),
    );
    if (!mounted || destination == null) return;
    switch (destination) {
      case ExportDestination.post:
        // The post screen pushed this screen on the navigator: hand it the
        // finished video.
        Navigator.of(context).pop<String>(outputPath);
      case ExportDestination.postToPlaza:
        // 通常の書き出しから、そのまま投稿画面へ（動画は選ばれた状態）。
        await Navigator.of(context).push<String>(
          adMockMaterialPageRoute<String>(
            builder: (_) => CommunityPostScreen(initialVideoPath: outputPath),
          ),
        );
      case ExportDestination.works:
        context.go('/home?tab=works');
      case ExportDestination.projects:
        context.go('/home');
      case ExportDestination.timeline:
        // The export screen is pushed from the timeline: going back keeps
        // the timeline's place and its Back.
        if (GoRouter.of(context).canPop()) {
          context.pop();
        } else {
          context.go('/timeline/${widget.projectId}');
        }
      case ExportDestination.again:
        _revealSettings();
    }
  }
}

enum ExportFormat { mp4, gif, webm, avi }
