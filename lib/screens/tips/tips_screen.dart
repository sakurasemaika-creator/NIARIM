import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import 'tip_diagram.dart';
import 'tip_diagram_data.dart';
import 'tip_capture_data.dart';
import '../../config/font_fallback.dart';
import '../../utils/name_collation.dart';
import '../../widgets/fit_or_hide_title.dart';
import '../../widgets/grouped_sheet.dart';
import '../../widgets/responsive.dart';
import '../../widgets/keep_together_text.dart';
import '../../widgets/menu_surface.dart';

/// ヘルプ（機能の説明）とは別に、「こうすると便利」という活用方法を
/// 紹介するTipsページ。ホーム画面のハンバーガーメニューから開く。
/// 一覧はタイトルだけのコンパクトな行にし、タップするとポップアップ
/// （_TipDetailDialog）でキャプチャと説明を横スライドで
/// 読める構成にしている。説明の分量に応じてページ数は可変（固定2ページ
/// に限らない）で、下部にページ位置インジケーター、右上に閉じるボタンを
/// 常設する。ヘルプ画面と同様、タイトル・説明・カテゴリ名から検索できる。
class TipsScreen extends StatefulWidget {
  const TipsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<TipsScreen> createState() => _TipsScreenState();
}

/// 進捗ダイアログ（ProgressDialog、書き出し・複数フレーム加工時に表示）が
/// 10秒おきにランダム表示するTips用に、全カテゴリのTipsをタイトル・説明の
/// ペアへ平坦化して返す。Tips画面本体（[_TipsScreenState._buildCategories]）
/// と同じ一覧を参照するため、内容を追加・変更してもここでの二重管理は不要。
List<(TipTopic, String, String)> allTipTopicEntries(AppLocalizations l10n) {
  return _buildTipCategories(l10n)
      .expand((category) => category.tips)
      .map((tip) => (tip.topic, tip.title, tip.description))
      .toList();
}

List<(String title, String description)> allTipEntries(AppLocalizations l10n) {
  return allTipTopicEntries(l10n).map((entry) => (entry.$2, entry.$3)).toList();
}

class _TipsScreenState extends State<TipsScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _resultsScroll = ScrollController(keepScrollOffset: false);
  String _searchQuery = '';

  @override
  void dispose() {
    _resultsScroll.dispose();
    _searchFocus.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _updateSearch(String value) {
    if (_resultsScroll.hasClients && _resultsScroll.offset != 0) {
      _resultsScroll.jumpTo(0);
    }
    setState(() => _searchQuery = value);
  }

  void _clearSearch() {
    _searchController.clear();
    _updateSearch('');
    _searchFocus.requestFocus();
  }

  List<_TipCategory> _buildCategories(AppLocalizations l10n) =>
      _buildTipCategories(l10n);

  // The text is written with ’ and no-break spaces (French), the keyboard
  // types ' and plain spaces: compare both in the same form.
  bool _matches(_Tip tip, String category) {
    if (_searchQuery.isEmpty) return true;
    final query = foldName(_searchQuery);
    return nameMatches(tip.title, query) ||
        nameMatches(tip.description, query) ||
        nameMatches(category, query);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final categories = _buildCategories(l10n)
        .map(
          (c) => _TipCategory(
            title: c.title,
            tips: c.tips.where((t) => _matches(t, c.title)).toList(),
          ),
        )
        .where((c) => c.tips.isNotEmpty)
        .toList();
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(title: FitOrHideTitle(l10n.tipsScreenTitle)),
      body: desktopCentered(
        context,
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocus,
                textInputAction: TextInputAction.search,
                // 欄はカードの色（メニューの背景色）で塗るので、打った字・ヒント・
                // アイコンもメニューの文字色（用紙の文字色だと、メニューだけ暗い
                // テーマで読めなかった）。
                style: TextStyle(color: menuSurfaceScheme(context).onSurface),
                decoration: InputDecoration(
                  hintText: l10n.tipsSearchHint,
                  hintStyle: TextStyle(
                    color: menuSurfaceScheme(context).onSurfaceVariant,
                  ),
                  // 入らないヒントは行を増やして全部出す（1行の欄のままだと、
                  // 仏語・文字2倍で「Rechercher une a…」と切れた）。
                  hintMaxLines: 4,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.projectListClearSearch,
                          icon: const Icon(Icons.clear),
                          onPressed: _clearSearch,
                        ),
                  prefixIconColor: menuSurfaceScheme(context).onSurfaceVariant,
                  filled: true,
                  // 検索欄も面と同じ色・細い縁（面の色は2種類だけ）。
                  fillColor:
                      Theme.of(context).cardTheme.color ?? scheme.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color:
                          Theme.of(context).dividerTheme.color ??
                          scheme.outlineVariant.withValues(alpha: .6),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color:
                          Theme.of(context).dividerTheme.color ??
                          scheme.outlineVariant.withValues(alpha: .6),
                    ),
                  ),
                  isDense: true,
                ),
                onChanged: _updateSearch,
              ),
            ),
            Expanded(
              child: categories.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            l10n.helpNoResults,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _resultsScroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      itemCount: categories.length,
                      itemBuilder: (context, index) {
                        final category = categories[index];
                        // 分類ごとに1枚の面。分類の名前は面の上に、補助の
                        // 文字色の小さな印と一緒に置く（差し色の見出し・行ごと
                        // のカードと電球の台をやめた）。
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // 分類の名前だけ（分類の印は付けない。名前と同じ
                              // ことしか言わない）。1行に入らない名前（仏語・
                              // 西語・大きな文字）は折り返す。韓国語の語は、
                              // 1行に入れば途中で折らない。
                              Padding(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: GroupedSheet.rowInset,
                                ),
                                child: Semantics(
                                  header: true,
                                  child: messageText(
                                    category.title,
                                    style: localizedHeadingStyle(
                                      context,
                                      TextStyle(
                                        fontSize: 13,
                                        height: 1.35,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              GroupedSheet(
                                children: [
                                  for (final tip in category.tips)
                                    _TipListTile(tip: tip),
                                ],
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
  }
}

List<_TipCategory> _buildTipCategories(AppLocalizations l10n) => [
  _TipCategory(
    title: l10n.tipsCategoryVideo,
    tips: [
      _Tip(
        TipTopic.clipDuplicate,
        l10n.tipsClipDuplicateTitle,
        l10n.tipsClipDuplicateDesc,
      ),
      _Tip(
        TipTopic.textCaption,
        l10n.tipsTextCaptionTitle,
        l10n.tipsTextCaptionDesc,
      ),
      _Tip(
        TipTopic.audioRepeat,
        l10n.tipsAudioRepeatTitle,
        l10n.tipsAudioRepeatDesc,
      ),
      _Tip(
        TipTopic.verticalRuby,
        l10n.tipsVerticalRubyTitle,
        l10n.tipsVerticalRubyDesc,
      ),
      _Tip(
        TipTopic.endCardWatermark,
        l10n.tipsEndCardWatermarkTitle,
        l10n.tipsEndCardWatermarkDesc,
      ),
      _Tip(
        TipTopic.verticalPixelFont,
        l10n.tipsVerticalPixelFontTitle,
        l10n.tipsVerticalPixelFontDesc,
      ),
      _Tip(
        TipTopic.stampBlendMode,
        l10n.tipsStampBlendModeTitle,
        l10n.tipsStampBlendModeDesc,
      ),
      _Tip(
        TipTopic.videoTrimReuse,
        l10n.tipsVideoTrimReuseTitle,
        l10n.tipsVideoTrimReuseDesc,
      ),
      _Tip(
        TipTopic.timelineMarker,
        l10n.tipsTimelineMarkerTitle,
        l10n.tipsTimelineMarkerDesc,
      ),
      _Tip(
        TipTopic.communityYoutube,
        l10n.tipsCommunityYoutubeTitle,
        l10n.tipsCommunityYoutubeDesc,
      ),
    ],
  ),
  _TipCategory(
    title: l10n.tipsCategoryEfficiency,
    tips: [
      _Tip(
        TipTopic.autofillPreset,
        l10n.tipsAutofillPresetTitle,
        l10n.tipsAutofillPresetDesc,
      ),
      _Tip(
        TipTopic.officialAutomationPresets,
        l10n.tipsOfficialAutomationPresetsTitle,
        l10n.tipsOfficialAutomationPresetsDesc,
      ),
      _Tip(
        TipTopic.autofillBaseCoat,
        l10n.tipsAutofillBaseCoatTitle,
        l10n.tipsAutofillBaseCoatDesc,
      ),
      _Tip(
        TipTopic.autofillManualPartColor,
        l10n.tipsAutofillManualPartColorTitle,
        l10n.tipsAutofillManualPartColorDesc,
      ),
      _Tip(
        TipTopic.brushFavorite,
        l10n.tipsBrushFavoriteTitle,
        l10n.tipsBrushFavoriteDesc,
      ),
      _Tip(
        TipTopic.brushTrySaveTree,
        l10n.tipsBrushTrySaveTreeTitle,
        l10n.tipsBrushTrySaveTreeDesc,
      ),
      _Tip(
        TipTopic.eyedropperGesture,
        l10n.tipsEyedropperGestureTitle,
        l10n.tipsEyedropperGestureDesc,
      ),
      _Tip(
        TipTopic.magicWandLasso,
        l10n.tipsMagicWandLassoTitle,
        l10n.tipsMagicWandLassoDesc,
      ),
      _Tip(
        TipTopic.commonLayerFolder,
        l10n.tipsCommonLayerFolderTitle,
        l10n.tipsCommonLayerFolderDesc,
      ),
      _Tip(
        TipTopic.selectionLayer,
        l10n.tipsSelectionLayerTitle,
        l10n.tipsSelectionLayerDesc,
      ),
      _Tip(
        TipTopic.quickToolPenSub,
        l10n.tipsQuickToolPenSubTitle,
        l10n.tipsQuickToolPenSubDesc,
      ),
      _Tip(
        TipTopic.quickToolVariant,
        l10n.tipsQuickToolVariantTitle,
        l10n.tipsQuickToolVariantDesc,
      ),
      _Tip(
        TipTopic.autofillToneReuse,
        l10n.tipsAutofillToneReuseTitle,
        l10n.tipsAutofillToneReuseDesc,
      ),
      _Tip(
        TipTopic.autofillMisfill,
        l10n.tipsAutofillMisfillTitle,
        l10n.tipsAutofillMisfillDesc,
      ),
      _Tip(
        TipTopic.homeWidget,
        l10n.tipsHomeWidgetTitle,
        l10n.tipsHomeWidgetDesc,
      ),
      _Tip(
        TipTopic.autofillTransparentFix,
        l10n.tipsAutofillTransparentFixTitle,
        l10n.tipsAutofillTransparentFixDesc,
      ),
      _Tip(
        TipTopic.saveSlotAutoSave,
        l10n.tipsSaveSlotAutoSaveTitle,
        l10n.tipsSaveSlotAutoSaveDesc,
      ),
      _Tip(
        TipTopic.quickToolSwipe,
        l10n.tipsQuickToolSwipeTitle,
        l10n.tipsQuickToolSwipeDesc,
      ),
      _Tip(
        TipTopic.toolbarCustomize,
        l10n.tipsToolbarCustomizeTitle,
        l10n.tipsToolbarCustomizeDesc,
      ),
      _Tip(
        TipTopic.pcDexLayout,
        l10n.tipsPcDexLayoutTitle,
        l10n.tipsPcDexLayoutDesc,
      ),
      _Tip(
        TipTopic.commonLayerLipSync,
        l10n.tipsCommonLayerLipSyncTitle,
        l10n.tipsCommonLayerLipSyncDesc,
      ),
      _Tip(
        TipTopic.commonLayerKeyframe,
        l10n.tipsCommonLayerKeyframeTitle,
        l10n.tipsCommonLayerKeyframeDesc,
      ),
    ],
  ),
  _TipCategory(
    title: l10n.tipsCategoryDrawing,
    tips: [
      _Tip(
        TipTopic.transparentColor,
        l10n.tipsTransparentColorTitle,
        l10n.tipsTransparentColorDesc,
      ),
      _Tip(
        TipTopic.pressureCurve,
        l10n.tipsPressureCurveTitle,
        l10n.tipsPressureCurveDesc,
      ),
      _Tip(
        TipTopic.rulerOnion,
        l10n.tipsRulerOnionTitle,
        l10n.tipsRulerOnionDesc,
      ),
      _Tip(
        TipTopic.fourPanelBrush,
        l10n.tipsFourPanelBrushTitle,
        l10n.tipsFourPanelBrushDesc,
      ),
      _Tip(
        TipTopic.gradientTrace,
        l10n.tipsGradientTraceTitle,
        l10n.tipsGradientTraceDesc,
      ),
      _Tip(
        TipTopic.gradientOutlineHair,
        l10n.tipsGradientOutlineHairTitle,
        l10n.tipsGradientOutlineHairDesc,
      ),
      _Tip(TipTopic.brushFold, l10n.tipsBrushFoldTitle, l10n.tipsBrushFoldDesc),
      _Tip(
        TipTopic.strokeDecayFade,
        l10n.tipsStrokeDecayFadeTitle,
        l10n.tipsStrokeDecayFadeDesc,
      ),
      _Tip(
        TipTopic.colorMixingFade,
        l10n.tipsColorMixingFadeTitle,
        l10n.tipsColorMixingFadeDesc,
      ),
      _Tip(
        TipTopic.radialVignette,
        l10n.tipsRadialVignetteTitle,
        l10n.tipsRadialVignetteDesc,
      ),
      _Tip(
        TipTopic.clippingGradient,
        l10n.tipsClippingGradientTitle,
        l10n.tipsClippingGradientDesc,
      ),
      _Tip(
        TipTopic.drawingAreaCamera,
        l10n.tipsDrawingAreaCameraTitle,
        l10n.tipsDrawingAreaCameraDesc,
      ),
      _Tip(
        TipTopic.autofillBlendMode,
        l10n.tipsAutofillBlendModeTitle,
        l10n.tipsAutofillBlendModeDesc,
      ),
      _Tip(
        TipTopic.roughLayerRescue,
        l10n.tipsRoughLayerRescueTitle,
        l10n.tipsRoughLayerRescueDesc,
      ),
      _Tip(
        TipTopic.lineArtExtraction,
        l10n.tipsLineArtExtractionTitle,
        l10n.tipsLineArtExtractionDesc,
      ),
      _Tip(
        TipTopic.lineColorUsage,
        l10n.tipsLineColorUsageTitle,
        l10n.tipsLineColorUsageDesc,
      ),
      _Tip(
        TipTopic.blushAutofill,
        l10n.tipsBlushAutofillTitle,
        l10n.tipsBlushAutofillDesc,
      ),
      _Tip(
        TipTopic.stockingDenier,
        l10n.tipsStockingDenierTitle,
        l10n.tipsStockingDenierDesc,
      ),
    ],
  ),
  _TipCategory(
    title: l10n.tipsCategoryEffects,
    tips: [
      _Tip(TipTopic.rainNoise, l10n.tipsRainNoiseTitle, l10n.tipsRainNoiseDesc),
      _Tip(
        TipTopic.texturePrismVhs,
        l10n.tipsTexturePrismVhsTitle,
        l10n.tipsTexturePrismVhsDesc,
      ),
      _Tip(
        TipTopic.partKeyframeGroup,
        l10n.tipsPartKeyframeGroupTitle,
        l10n.tipsPartKeyframeGroupDesc,
      ),
      _Tip(
        TipTopic.outlineAnimeStyle,
        l10n.tipsOutlineAnimeStyleTitle,
        l10n.tipsOutlineAnimeStyleDesc,
      ),
      _Tip(
        TipTopic.levelsToneCurve,
        l10n.tipsLevelsToneCurveTitle,
        l10n.tipsLevelsToneCurveDesc,
      ),
      _Tip(
        TipTopic.toneCurveSepia,
        l10n.tipsToneCurveSepiaTitle,
        l10n.tipsToneCurveSepiaDesc,
      ),
      _Tip(
        TipTopic.cameraLensBlur,
        l10n.tipsCameraLensBlurTitle,
        l10n.tipsCameraLensBlurDesc,
      ),
      _Tip(
        TipTopic.webmCommonLayer,
        l10n.tipsWebmCommonLayerTitle,
        l10n.tipsWebmCommonLayerDesc,
      ),
      _Tip(
        TipTopic.leftHandedWorkspace,
        l10n.tipsLeftHandedWorkspaceTitle,
        l10n.tipsLeftHandedWorkspaceDesc,
      ),
      _Tip(
        TipTopic.blendModeUsage,
        l10n.tipsBlendModeUsageTitle,
        l10n.tipsBlendModeUsageDesc,
      ),
      _Tip(
        TipTopic.fisheyeChromatic,
        l10n.tipsFisheyeChromaticTitle,
        l10n.tipsFisheyeChromaticDesc,
      ),
      _Tip(
        TipTopic.lensDistortion,
        l10n.tipsLensDistortionTitle,
        l10n.tipsLensDistortionDesc,
      ),
      _Tip(
        TipTopic.sphereShading,
        l10n.tipsSphereShadingTitle,
        l10n.tipsSphereShadingDesc,
      ),
      _Tip(
        TipTopic.backgroundBlend,
        l10n.tipsBackgroundBlendTitle,
        l10n.tipsBackgroundBlendDesc,
      ),
    ],
  ),
  _TipCategory(
    title: l10n.tipsCategoryExport,
    tips: [
      _Tip(
        TipTopic.exportFormat,
        l10n.tipsExportFormatTitle,
        l10n.tipsExportFormatDesc,
      ),
      _Tip(
        TipTopic.gestureShortcut,
        l10n.tipsGestureShortcutTitle,
        l10n.tipsGestureShortcutDesc,
      ),
      _Tip(
        TipTopic.lowSpecSettings,
        l10n.tipsLowSpecSettingsTitle,
        l10n.tipsLowSpecSettingsDesc,
      ),
      _Tip(
        TipTopic.seriesPresetFolder,
        l10n.tipsSeriesPresetFolderTitle,
        l10n.tipsSeriesPresetFolderDesc,
      ),
      _Tip(
        TipTopic.mosaicChromatic,
        l10n.tipsMosaicChromaticTitle,
        l10n.tipsMosaicChromaticDesc,
      ),
      _Tip(
        TipTopic.pixelToneRetro,
        l10n.tipsPixelToneRetroTitle,
        l10n.tipsPixelToneRetroDesc,
      ),
      _Tip(
        TipTopic.blurVignetteBg,
        l10n.tipsBlurVignetteBgTitle,
        l10n.tipsBlurVignetteBgDesc,
      ),
      _Tip(
        TipTopic.sepiaVignette,
        l10n.tipsSepiaVignetteTitle,
        l10n.tipsSepiaVignetteDesc,
      ),
      _Tip(
        TipTopic.transferDevice,
        l10n.tipsTransferDeviceTitle,
        l10n.tipsTransferDeviceDesc,
      ),
      _Tip(
        TipTopic.transferCustomization,
        l10n.tipsTransferCustomizationTitle,
        l10n.tipsTransferCustomizationDesc,
      ),
    ],
  ),
];

/// 一覧に並ぶ1件のTipsの行（面の行）。名前と矢印だけで、押すと詳細の
/// ポップアップ（_TipDetailDialog）を開く。
class _TipListTile extends StatelessWidget {
  final _Tip tip;
  const _TipListTile({required this.tip});

  @override
  Widget build(BuildContext context) {
    // 面（GroupedSheet）の中の1行：名前と矢印。どの行にも同じ電球の印を
    // 付けない（同じ印の繰り返しは見分けの役に立たない）。
    // 行の大きさは面の行（SheetRow）と同じ。題は長音符・小さいかな・閉じ括弧・
    // 最後の語で行を始めず、韓国語の語は1行に入れば途中で折らない。
    // SheetRowより字を1px小さく、矢印の側を詰める（320px・文字2倍で英語・
    // 仏語・西語・韓国語の長い語が1行に入る幅を取る）。
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => showDialog(
        context: context,
        builder: (_) => _TipDetailDialog(tip: tip),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          // 題は文の長さがあるので14px、矢印の側は8pxまで詰めて名前の幅を
          // 取る（320px・文字2倍で英語の長い語が1行に入る幅）。
          padding: const EdgeInsetsDirectional.fromSTEB(
            GroupedSheet.rowInset,
            12,
            8,
            12,
          ),
          child: Row(
            children: [
              Expanded(
                child: messageText(
                  tip.title,
                  keepLineStarts: true,
                  keepLastPhrase: true,
                  style: localizedHeadingStyle(
                    context,
                    const TextStyle(fontSize: 14, height: 1.35),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tips詳細のポップアップ。各ページに図解と本文を表示する。
/// 説明文を読みやすい分量ごとに分割し、1ページに収まる分量ならページ数は
/// 1のまま（＝スワイプ不要）、収まらない場合は必要なだけページ数を
/// 増やして横スライドで読み進める（ページ数の上限は設けない）。右上の
/// 閉じるボタンと、下部のページ位置インジケーター（何ページ中何ページ目か）
/// を表示する。
class _TipDetailDialog extends StatefulWidget {
  final _Tip tip;
  const _TipDetailDialog({required this.tip});

  @override
  State<_TipDetailDialog> createState() => _TipDetailDialogState();
}

class _TipDetailDialogState extends State<_TipDetailDialog> {
  final _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// A screenshot and the explanation that belongs to it form one page.
  /// Split at sentence boundaries first, then at clause/word boundaries only
  /// when a topic has more screenshots than complete sentences.
  static List<String> _splitDescriptionToPageCount(String text, int pageCount) {
    if (pageCount <= 1) return [text];
    if (text.trim().isEmpty) return List<String>.filled(pageCount, '');

    final paragraphs = text
        .split('\n')
        .where((paragraph) => paragraph.trim().isNotEmpty)
        .toList();
    // Explicit authoring breaks are intentional page boundaries. When the
    // copy already has one paragraph per screenshot, keep each paragraph
    // intact instead of splitting a sentence into a neighboring page.
    if (paragraphs.length == pageCount) return paragraphs;
    var segments = <String>[];
    for (var index = 0; index < paragraphs.length; index++) {
      final pieces = _splitAt(paragraphs[index], const <int>{
        0x3002,
        0xFF01,
        0xFF1F,
        0x21,
        0x3F,
        0x2E,
      });
      if (index > 0 && pieces.isNotEmpty) {
        pieces[0] = '\n${pieces[0]}';
      }
      segments.addAll(pieces);
    }

    if (segments.length < pageCount) {
      // 中国語の「、」は並べた語の区切りで、文の区切りではない（「，」の
      // ある文は中国語として、「、」では分けない）。括弧・ダッシュで挟んだ
      // 挿入の中でも分けない（以前は英語の「— skin, hair, clothes —」の
      // 途中でページが替わった）。
      final clauses = <String>[
        for (final segment in segments)
          ..._splitAt(segment, <int>{
            if (!text.contains('\uFF0C')) 0x3001,
            0xFF0C,
            0x2C,
            0x3B,
            0xFF1B,
            0x3A,
            0xFF1A,
          }, keepAsidesWhole: true),
      ];
      if (clauses.length > segments.length) segments = clauses;
    }

    if (segments.length < pageCount) {
      final words = <String>[
        for (final segment in segments) ..._splitAtWhitespace(segment),
      ];
      if (words.length > segments.length) segments = words;
    }

    // Only used when the copy contains fewer natural breaks than screenshots.
    // Split by Unicode code points, never in the middle of a surrogate pair.
    while (segments.length < pageCount) {
      var longestIndex = -1;
      var longestLength = 1;
      for (var index = 0; index < segments.length; index++) {
        final length = segments[index].runes.length;
        if (length > longestLength) {
          longestIndex = index;
          longestLength = length;
        }
      }
      if (longestIndex < 0) break;
      final runes = segments[longestIndex].runes.toList();
      final midpoint = runes.length ~/ 2;
      segments[longestIndex] = String.fromCharCodes(runes.sublist(0, midpoint));
      segments.insert(
        longestIndex + 1,
        String.fromCharCodes(runes.sublist(midpoint)),
      );
    }
    while (segments.length < pageCount) {
      segments.add('');
    }

    // Keep the original reading order while distributing the text as evenly
    // as possible. Every screenshot receives at least one segment.
    final pages = <String>[];
    var cursor = 0;
    var remainingLength = segments.fold<int>(
      0,
      (sum, segment) => sum + segment.runes.length,
    );
    for (var page = 0; page < pageCount; page++) {
      final pagesLeft = pageCount - page;
      final targetLength = remainingLength / pagesLeft;
      var currentLength = 0;
      final parts = <String>[];
      while (cursor < segments.length) {
        final part = segments[cursor++];
        parts.add(part);
        final length = part.runes.length;
        currentLength += length;
        remainingLength -= length;
        if (segments.length - cursor == pagesLeft - 1 ||
            currentLength >= targetLength) {
          break;
        }
      }
      // ページの頭の空白・改行は付けない（「 clothes …」と空白で始まった）。
      pages.add(parts.join().trimLeft());
    }
    return pages;
  }

  static List<String> _splitAt(
    String text,
    Set<int> delimiters, {
    bool keepAsidesWhole = false,
  }) {
    final runes = text.runes.toList();
    final parts = <String>[];
    var start = 0;
    var depth = 0;
    var inDash = false;
    for (var index = 0; index < runes.length; index++) {
      if (keepAsidesWhole) {
        switch (runes[index]) {
          case 0x28 || 0xFF08 || 0xAB || 0x201C || 0x300C || 0x2018:
            depth++;
          case 0x29 || 0xFF09 || 0xBB || 0x201D || 0x300D || 0x2019:
            if (depth > 0) depth--;
          case 0x2014:
            inDash = !inDash;
        }
        if (depth > 0 || inDash) continue;
      }
      if (!delimiters.contains(runes[index])) continue;
      final part = String.fromCharCodes(runes.sublist(start, index + 1));
      if (part.trim().isNotEmpty) parts.add(part);
      start = index + 1;
    }
    final tail = String.fromCharCodes(runes.sublist(start));
    if (tail.trim().isNotEmpty) parts.add(tail);
    return parts.isEmpty ? [text] : parts;
  }

  static List<String> _splitAtWhitespace(String text) {
    final runes = text.runes.toList();
    final parts = <String>[];
    var start = 0;
    for (var index = 0; index < runes.length; index++) {
      if (runes[index] != 0x20 && runes[index] != 0x09) continue;
      final part = String.fromCharCodes(runes.sublist(start, index + 1));
      if (part.trim().isNotEmpty) parts.add(part);
      start = index + 1;
    }
    final tail = String.fromCharCodes(runes.sublist(start));
    if (tail.trim().isNotEmpty) parts.add(tail);
    return parts.isEmpty ? [text] : parts;
  }

  /// Topics without individual captures retain the original readable text
  /// pagination. Captured topics use the screenshot count as the page count.
  static List<String> _splitLongTextIntoPages(
    String text, {
    required bool illustrateByParagraph,
  }) {
    const maxCharsPerPage = 220;
    final paragraphs = text
        .split('\n')
        .where((paragraph) => paragraph.trim().isNotEmpty)
        .toList();
    if (paragraphs.isEmpty) return [text];
    if (illustrateByParagraph) return paragraphs;
    final totalLength =
        paragraphs.fold<int>(0, (sum, paragraph) => sum + paragraph.length) +
        (paragraphs.length - 1);
    final pageCount = (totalLength / maxCharsPerPage).ceil().clamp(
      1,
      paragraphs.length,
    );
    if (pageCount <= 1) return [paragraphs.join('\n')];
    final targetPerPage = totalLength / pageCount;
    final pages = <String>[];
    var current = '';
    for (final paragraph in paragraphs) {
      final candidate = current.isEmpty ? paragraph : '$current\n$paragraph';
      final remainingPages = pageCount - pages.length;
      if (candidate.length > targetPerPage &&
          current.isNotEmpty &&
          remainingPages > 1) {
        pages.add(current);
        current = paragraph;
      } else {
        current = candidate;
      }
    }
    if (current.isNotEmpty) pages.add(current);
    return pages.isEmpty ? [text] : pages;
  }

  void _goToPage(int page, int pageCount) {
    if (page < 0 || page >= pageCount || !_pageController.hasClients) return;
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  void _step(int direction, int pageCount) {
    _goToPage(_page + direction, pageCount);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final screenSize = MediaQuery.sizeOf(context);
    final dialogWidth = (screenSize.width - 24).clamp(0.0, 600.0);
    final dialogHeight = (screenSize.height - 64).clamp(0.0, 680.0);
    final words = MaterialLocalizations.of(context);
    final l10n = AppLocalizations.of(context)!;
    final scaler = MediaQuery.textScalerOf(context);
    final capturePages = tipCapturePages(widget.tip.topic, l10n);
    final textPages = capturePages.isNotEmpty
        ? _splitDescriptionToPageCount(
            widget.tip.description,
            capturePages.length,
          )
        : _splitLongTextIntoPages(
            widget.tip.description,
            illustrateByParagraph: widget.tip.topic.illustrateByParagraph,
          );
    final totalPages = capturePages.isNotEmpty
        ? capturePages.length
        : textPages.length;

    // Illustrated steps and text start at the same positions for every tip.
    final longTitle = screenSize.width < 360 || scaler.scale(15) > 18;
    final titleHeight = scaler.scale(15) * (longTitle ? 4.2 : 2.8);

    Widget buildPage(int index) {
      return SingleChildScrollView(
        key: ValueKey('tip-page-${widget.tip.topic.name}-$index'),
        primary: false,
        padding: const EdgeInsets.fromLTRB(16, 48, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: titleHeight),
              child: Semantics(
                header: true,
                child: messageText(
                  widget.tip.title,
                  keepLineStarts: true,
                  keepLastPhrase: true,
                  style: localizedHeadingStyle(
                    context,
                    // 題は面の文字色（差し色は押せる物・選んでいる物だけ）。
                    const TextStyle(
                      fontSize: 15,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TipDiagram(
              key: ValueKey((widget.tip.topic, index)),
              steps: widget.tip.topic.steps(l10n, index),
              height: dialogHeight * .60,
              isComparison: widget.tip.topic.isComparison,
              captures: capturePages.isEmpty ? const [] : [capturePages[index]],
            ),
            const SizedBox(height: 12),
            Text(
              textPages[index],
              key: const ValueKey('tipPageDescription'),
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
          ],
        ),
      );
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _step(-1, totalPages),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _step(1, totalPages),
      },
      child: Focus(
        autofocus: true,
        child: Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 24,
          ),
          constraints: BoxConstraints(maxHeight: dialogHeight),
          child: RepaintBoundary(
            key: ValueKey('tip-detail-capture-${widget.tip.topic.name}'),
            child: SizedBox(
              width: dialogWidth,
              height: dialogHeight,
              child: Stack(
                children: [
                  if (totalPages == 1)
                    buildPage(0)
                  else
                    Column(
                      children: [
                        Expanded(
                          child: PageView.builder(
                            controller: _pageController,
                            itemCount: totalPages,
                            onPageChanged: (page) =>
                                setState(() => _page = page),
                            itemBuilder: (_, index) => buildPage(index),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              key: const ValueKey('tipPreviousTextPage'),
                              tooltip: words.previousPageTooltip,
                              onPressed: _page == 0
                                  ? null
                                  : () => _goToPage(_page - 1, totalPages),
                              icon: const Icon(Icons.chevron_left),
                            ),
                            if (totalPages <= 6)
                              for (var index = 0; index < totalPages; index++)
                                Semantics(
                                  selected: index == _page,
                                  child: IconButton(
                                    constraints: const BoxConstraints.tightFor(
                                      width: 32,
                                      height: 48,
                                    ),
                                    padding: EdgeInsets.zero,
                                    tooltip: words.pageRowsInfoTitle(
                                      index + 1,
                                      index + 1,
                                      totalPages,
                                      false,
                                    ),
                                    icon: Icon(
                                      index == _page
                                          ? Icons.circle
                                          : Icons.circle_outlined,
                                      size: 9,
                                      color: index == _page
                                          ? scheme.primary
                                          : scheme.outline,
                                    ),
                                    onPressed: () =>
                                        _goToPage(index, totalPages),
                                  ),
                                )
                            else
                              Text(
                                '${_page + 1} / $totalPages',
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            IconButton(
                              key: const ValueKey('tipNextTextPage'),
                              tooltip: words.nextPageTooltip,
                              onPressed: _page == totalPages - 1
                                  ? null
                                  : () => _goToPage(_page + 1, totalPages),
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                      ],
                    ),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonTooltip,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TipCategory {
  final String title;
  final List<_Tip> tips;
  const _TipCategory({required this.title, required this.tips});
}

class _Tip {
  final TipTopic topic;
  final String title;
  final String description;
  const _Tip(this.topic, this.title, this.description);
}
