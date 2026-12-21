import '../../../services/shared_asset_card_service.dart';

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:file_picker/file_picker.dart';

import 'dart:convert';

import 'package:provider/provider.dart';

import '../../../config/font_fallback.dart';
import '../../../engine/auto_lineart_engine.dart';
import '../../../engine/filter_engine.dart';
import '../../../engine/filter_lens_mask.dart';
import '../../../engine/filter_preview.dart';
import '../../../engine/filter_selection.dart';
import '../../../engine/layer_compositor.dart';
import '../../../engine/pixel_art_engine.dart';
import '../../../engine/prism_filter_engine.dart';
import '../../../engine/tile_manager.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/custom_automation.dart';
import '../../../models/filter_def.dart';
import '../../../models/layer.dart' as model;
import '../../../models/pixel_color_mode.dart';
import '../../../services/custom_automation_service.dart';
import '../../../services/filter_service.dart';
import '../../../services/premium_service.dart';
import '../../../services/project_service.dart';
import '../../../services/theme_service.dart';
import '../../../utils/blend_mode_label.dart';
import '../../../utils/filter_display_name.dart';
import '../../../utils/line_break.dart' show japaneseWordParts;
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/layer_locked_notice.dart';
import '../../../widgets/layer_state_icons.dart' show SelectionInvertIcon;
import '../../../widgets/filter_preset_actions.dart';
import '../../../widgets/filter_sample_preview.dart';
import '../../../widgets/confirm_delete.dart';
import '../../../widgets/frame_preview_background.dart';
import '../../../widgets/labeled_slider.dart';
import '../../../widgets/grab_pan_gesture_recognizer.dart';
import '../../../widgets/name_entry_dialog.dart';
import '../../../widgets/pixel_color_mode_selector.dart';
import '../../../widgets/premium_lock_widget.dart';
import '../../../widgets/progress_dialog.dart';
import '../../../widgets/docked_panel_scope.dart';
import 'auto_lineart_canvas_editor.dart';
import 'canvas_icon_button.dart';
import 'color_picker_panel.dart';
import 'panel_close_bar.dart';
import 'focus_mode_menu.dart';
import '../../../engine/premultiplied.dart';
import '../../../engine/tone_curve.dart';
import '../../../config/accent_text_theme.dart';
import '../../../widgets/list_ink_clip.dart';
import '../../../widgets/typing_dialog_inset.dart';
import '../../../widgets/menu_card.dart';
import '../../../utils/file_failure_reason.dart';
import '../../../widgets/icon_notice.dart';
import '../../../models/asset_tags.dart';
import '../../../widgets/asset_tag_label.dart';
import 'asset_tag_dialog.dart';
import 'creative_folder_sheets.dart';

enum FilterColorEyedropperTarget { inkPool, outline }

enum _FilterCardAction { duplicate, rename, move, tags, delete }

enum _FocusFilterMenuAction {
  toggleFavoritesOnly,
  toggleSearch,
  importFilter,
  folders,
  reorder,
  backToList,
  exportFilter,
  toggleCollapse,
}

/// 知らせ（SnackBar）を出す。出す先の Scaffold が無い文脈では出さない。
///
/// [ScaffoldMessenger.maybeOf] が取れても、その下に Scaffold が1つも無いと
/// `showSnackBar` は assertion で落ちる（MaterialApp のメッセンジャーは
/// あるが画面が Scaffold を持たない文脈。パネル単体を出す文脈で起きた）。
/// ダイアログやシートの上からでも、下の画面の Scaffold があれば今までどおり
/// 出すので、祖先の Scaffold ではなくメッセンジャーの下全体を探す。
void _showFilterSnackBar(BuildContext context, SnackBar snackBar) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  Element? messengerElement;
  context.visitAncestorElements((element) {
    if (element.widget is ScaffoldMessenger) {
      messengerElement = element;
      return false;
    }
    return true;
  });
  if (messengerElement == null) return;
  var hasScaffold = false;
  void visit(Element element) {
    if (hasScaffold) return;
    if (element.widget is Scaffold) {
      hasScaffold = true;
      return;
    }
    element.visitChildElements(visit);
  }

  messengerElement!.visitChildElements(visit);
  if (!hasScaffold) return;
  messenger.showSnackBar(snackBar);
}

/// Auto line art's control points, the automatic graph they are an edit of,
/// and whether they were edited by hand.
typedef _AutoLineartEditState = ({
  AutoLineartGraph? graph,
  AutoLineartGraph? baseline,
  bool manual,
});

class FilterPanel extends StatefulWidget {
  final String projectId;
  final String sceneId;
  final String? layerId;
  final int frameIndex;
  final Set<int>? bulkFrameIndices;
  final VoidCallback onClose;
  final ValueChanged<FilterColorEyedropperTarget>? onStartCanvasEyedropper;
  final FilterColorEyedropperTarget? activeCanvasEyedropperTarget;

  /// Laid out as a full-width bar along the bottom of the screen (phones,
  /// where the canvas chrome is hidden while a filter is adjusted) rather
  /// than as a narrow floating or docked panel.
  final bool bottomBar;

  /// When a PC dock hands off its selected filter to the immersive bottom
  /// controls, do not reset the live edit during the widget replacement.
  final bool preserveCurrentFilterOnMount;

  /// Receives each new preview of the filter (the layer as it would look),
  /// to be shown on the canvas in place of the layer; the receiver owns the
  /// image. When set, the panel shows no preview of its own.
  // Null clears an uncommitted preview when switching or cancelling.
  final ValueChanged<ui.Image?>? onCanvasPreviewChanged;

  /// The canvas selection (one byte per canvas pixel, non-zero inside), or
  /// null: when set, the filter changes only what is inside it.
  final Uint8List? selectionMask;

  /// The target layer is the selection layer: the selection itself is what
  /// the filter changes. Only the kinds in [filterAppliesToSelection] are
  /// offered; the rest are hidden, and an already-open one is sent back to
  /// the list.
  final bool targetIsSelection;

  /// Inverts the canvas selection (shown with [selectionMask]): the filter
  /// then changes what was outside it.
  final VoidCallback? onInvertSelection;

  /// The glasses filter's lens area, painted on the canvas with the tools
  /// the panel offers while that filter is adjusted.
  final FilterLensMask? lensMask;

  /// Where auto line art's control-point editor is published while that
  /// filter is adjusted, for the canvas to draw and edit the points over
  /// its preview (null when auto line art is not being edited, or in
  /// bulk, where the points are not edited by hand). The panel keeps
  /// only the controls; there is no small preview of its own.
  final ValueNotifier<AutoLineartCanvasEditor?>? autoLineartEditor;

  const FilterPanel({
    super.key,
    required this.projectId,
    required this.sceneId,
    required this.layerId,
    required this.frameIndex,
    this.bulkFrameIndices,
    required this.onClose,
    this.onStartCanvasEyedropper,
    this.activeCanvasEyedropperTarget,
    this.bottomBar = false,
    this.preserveCurrentFilterOnMount = false,
    this.onCanvasPreviewChanged,
    this.selectionMask,
    this.targetIsSelection = false,
    this.onInvertSelection,
    this.lensMask,
    this.autoLineartEditor,
  });

  @override
  State<FilterPanel> createState() => _FilterPanelState();
}

/// The longest side of a filter's preview, in pixels. It is shown on the
/// canvas, so it is large enough to judge the result there; the filter runs
/// in a background isolate so the controls stay smooth.
const int kFilterPreviewMaxSide = 640;

/// The width of a colour setting's name in front of its colour chip when
/// the panel runs along the bottom of the screen.
const double _kBottomLabelWidth = 112;

class _FilterPanelState extends State<FilterPanel> {
  bool _showFavoritesOnly = false;
  bool _showSearch = false;
  // The folder the list shows: null for every filter, '' for the filters in
  // no folder, otherwise the folder's id.
  String? _folderFilter;
  // Whether the list is shown as rows to drag into another order.
  bool _reordering = false;
  bool _applying = false;
  int _toneCurveChannel = 0; // 0=RGB, 1=R, 2=G, 3=B

  /// The tone-curve point being dragged, if any, in curve coordinates.
  Offset? _toneCurveSelectedPoint;
  int _levelsChannel = 0; // 0=RGB, 1=R, 2=G, 3=B
  // While editing, the controls can be folded away to leave only the name
  // and Undo / Redo / Apply over the canvas (to see it, and to reach what a
  // filter shows on it, such as sphere shading's light).
  bool _collapsed = false;

  Uint8List? _previewBase;
  // Auto line art analyses the layer at its own size, in the background:
  // the preview's lines are the lines Apply draws, and the control points
  // are canvas pixels (moved by hand, they are not coarse on the canvas).
  // The layer is read when auto line art is first previewed and dropped
  // when it is left; the session changes then, so that an analysis
  // finishing afterwards is not used.
  Uint8List? _lineartSource;
  Future<Uint8List?>? _lineartSourceLoading;
  int _lineartSession = 0;
  // The analysis running or done for a rough width, shared by the preview
  // and Apply.
  ({int session, double rough, Future<AutoLineartGraph> graph})?
  _lineartAnalysis;
  // How many waits on an analysis there are (the preview shows that it is
  // being brought up to date).
  final ValueNotifier<int> _lineartAnalysesWaiting = ValueNotifier(0);
  // Only one preview runs in the background at a time; a change while it
  // runs asks for one more run with the latest settings.
  bool _previewRunning = false;
  bool _previewAgain = false;
  Uint8List? _previewMask;
  Uint8List? _previewBackgroundBytes;
  // The canvas selection and the glasses filter's lens area at the
  // preview's size (coverage, and the lens area as the RGBA mask the
  // filter reads), and the lens coverage that was scaled.
  Uint8List? _previewSelection;
  Uint8List? _previewLensMask;
  Uint8List? _previewLensMaskOf;
  // The glasses filter whose lens area has been started (from the
  // selection layer or the canvas selection), so it is started once.
  String? _lensMaskStartedFor;
  AutoLineartGraph? _autoLineartBaseGraph;
  AutoLineartGraph? _autoLineartPreviewGraph;
  AutoLineartGraph? _autoLineartEditBaselineGraph;
  double? _autoLineartPreviewRoughWidth;
  int? _autoLineartPreviewSmoothingLevel;
  bool _autoLineartManualEdited = false;
  bool _autoLineartPreviewUpdateScheduled = false;
  int _autoLineartPreviewRevision = 0;
  int _previewW = 0;
  int _previewH = 0;
  AutoLineartControlMode _autoLineartControlMode = AutoLineartControlMode.move;
  // What was last published to the canvas (graph identity + mode), so an
  // unchanged editor is not republished on every build.
  AutoLineartGraph? _publishedAutoLineartGraph;
  AutoLineartControlMode? _publishedAutoLineartMode;
  bool _publishedAutoLineartEditor = false;
  double _previewScale = 1;
  int _canvasW = 1;
  int _canvasH = 1;
  ui.Image? _previewImage;
  FilterDef? _previewRequestedFor;
  final Set<int> _editPointers = {};
  FilterService? _editGroupService;
  FocusModeMenuController? _focusMenuController;

  // Filter0025 is a one-tap color inversion. Its engine intentionally
  // reuses the tone-curve inversion preset, but must not expose the general
  // tone-curve editor (RGB graph, curve presets, etc.) in the UI.
  bool _isInstantColorInvert(FilterDef filter) =>
      filter.id == 'Filter0025' && filter.kind == FilterKind.toneCurve;

  bool _isPrism(FilterDef filter) => filter.kind == FilterKind.prism;
  bool _isVhs(FilterDef filter) =>
      filter.kind == FilterKind.noise && filter.noiseStyle == NoiseStyle.vhs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.preserveCurrentFilterOnMount) {
        context.read<FilterService>().clearCurrentFilter();
      }
    });
    widget.lensMask?.addListener(_onLensMaskChanged);
    _loadPreviewBase();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = widget.bottomBar
        ? FocusModeMenuScope.maybeOf(context)
        : null;
    if (identical(controller, _focusMenuController)) return;
    _focusMenuController = controller;
    if (controller != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(_focusMenuController, controller)) return;
        controller.setHeaderMenuBuilder(_buildFocusHeaderMenu);
      });
    }
  }

  @override
  void didUpdateWidget(FilterPanel old) {
    super.didUpdateWidget(old);
    if (old.lensMask != widget.lensMask) {
      old.lensMask?.removeListener(_onLensMaskChanged);
      widget.lensMask?.addListener(_onLensMaskChanged);
    }
    if (old.autoLineartEditor != widget.autoLineartEditor) {
      // Publish afresh to the new canvas, and clear the old one.
      _publishedAutoLineartEditor = false;
      final oldEditor = old.autoLineartEditor;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        oldEditor?.value = null;
      });
    }
    if (!identical(old.selectionMask, widget.selectionMask)) {
      _refreshPreviewSelection();
      _updatePreview();
    }
    if (old.layerId != widget.layerId) {
      // The target layer changed under the open panel (a PC dock stays
      // open while layers are picked, including the selection layer): the
      // preview is of the new layer, not the old one. Deferred past the
      // build: clearing the preview calls back into the canvas screen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _clearPendingPreview();
        _previewBase = null;
        if (widget.layerId != null) _loadPreviewBase();
      });
    }
    if (widget.targetIsSelection &&
        (old.targetIsSelection != widget.targetIsSelection ||
            old.layerId != widget.layerId)) {
      // The selection itself only takes [filterAppliesToSelection]: a
      // filter already open for a picture layer goes back to the list
      // (its unapplied edits are put back, as when another filter is
      // chosen), where the note says why only some are listed.
      final current = context.read<FilterService>().currentFilter;
      if (current != null && !filterAppliesToSelection(current.kind)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) context.read<FilterService>().clearCurrentFilter();
        });
      }
    }
  }

  /// The canvas selection at the preview's size, or null when there is
  /// none (or it is not the canvas's size).
  void _refreshPreviewSelection() {
    final mask = widget.selectionMask;
    _previewSelection =
        mask == null || mask.length != _canvasW * _canvasH || _previewW == 0
        ? null
        : scaleSelectionCoverage(
            selectionCoverage(mask),
            _canvasW,
            _canvasH,
            _previewW,
            _previewH,
          );
  }

  /// The canvas selection at full size, as coverage, or null.
  Uint8List? _canvasSelectionCoverage(TileManager tm) {
    final mask = widget.selectionMask;
    if (mask == null || mask.length != tm.canvasWidth * tm.canvasHeight) {
      return null;
    }
    return selectionCoverage(mask);
  }

  void _onLensMaskChanged() {
    final mask = widget.lensMask;
    final coverage = mask?.coverage;
    if (!identical(coverage, _previewLensMaskOf)) {
      _previewLensMaskOf = coverage;
      _previewLensMask =
          coverage == null ||
              mask == null ||
              _previewW == 0 ||
              coverage.length != mask.width * mask.height
          ? null
          : coverageAsRgbaMask(
              scaleSelectionCoverage(
                coverage,
                mask.width,
                mask.height,
                _previewW,
                _previewH,
              ),
            );
      _updatePreview();
    }
    if (mounted) setState(() {});
  }

  /// Starts the glasses filter's lens area from what is already marked:
  /// the selection layer's paint, else the canvas selection, else nothing
  /// (with the pen ready, to paint it).
  Future<void> _startLensMask() async {
    final mask = widget.lensMask;
    if (mask == null) return;
    final ps = context.read<ProjectService>();
    final tm = ps.tileManagerOf(widget.projectId);
    final w = tm.canvasWidth, h = tm.canvasHeight;
    Uint8List? initial;
    final selectionLayer = ps
        .layersOf(widget.projectId, widget.sceneId, widget.frameIndex)
        .where((l) => l.type == model.LayerType.selection)
        .firstOrNull;
    if (selectionLayer != null) {
      final image = await tm.compositeLayerToImage(
        ps.tileKeyFor(
          widget.projectId,
          widget.sceneId,
          widget.frameIndex,
          selectionLayer.id,
        ),
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      if (bytes != null) {
        final coverage = rgbaMaskCoverage(bytes.buffer.asUint8List());
        if (selectsAnything(coverage)) initial = coverage;
      }
    }
    initial ??= _canvasSelectionCoverage(tm);
    if (!mounted || widget.lensMask != mask) return;
    mask.replace(selectsAnything(initial) ? initial : null, w, h);
    mask.setTool(FilterLensMaskTool.pen);
  }

  @override
  void dispose() {
    // The canvas stops showing the control points with the panel. (The
    // canvas screen also gates them on the panel being open, so they go
    // in the same frame the panel closes.)
    widget.autoLineartEditor?.value = null;
    widget.lensMask?.removeListener(_onLensMaskChanged);
    _previewImage?.dispose();
    _editGroupService?.endFilterEditGroup();
    _forgetAutoLineartSource();
    _lineartAnalysesWaiting.dispose();
    super.dispose();
  }

  void _editPointerDown(int pointer) {
    if (_editPointers.add(pointer) && _editPointers.length == 1) {
      _editGroupService = context.read<FilterService>()..beginFilterEditGroup();
    }
  }

  void _editPointerUp(int pointer) {
    if (_editPointers.remove(pointer) && _editPointers.isEmpty) {
      _recordAutoLineartHandEdit();
      _editGroupService?.endFilterEditGroup();
      _editGroupService = null;
    }
  }

  // Auto line art's control points as they were before the touch (or the
  // confirmed delete) now editing them by hand, with the automatic graph
  // they are an edit of; null when none is pending.
  _AutoLineartEditState? _autoLineartBeforeHandEdit;

  _AutoLineartEditState get _autoLineartEditState => (
    graph: _autoLineartPreviewGraph,
    baseline: _autoLineartEditBaselineGraph,
    manual: _autoLineartManualEdited,
  );

  /// Publishes auto line art's control points to the canvas (or clears
  /// them), after this frame: the canvas rebuilds from the notifier,
  /// which must not happen during the panel's build. Called from build
  /// with the filter being edited, so every path that changes the graph
  /// or the mode — analysis finishing, a slider, Undo/Redo, choosing
  /// another filter — reaches the canvas without each having to say so.
  /// A point being dragged is already moving in the canvas's own copy;
  /// the graph published here catches up when the preview updates.
  void _scheduleAutoLineartEditorPublish(FilterDef? current) {
    final notifier = widget.autoLineartEditor;
    if (notifier == null) return;
    final bulk = widget.bulkFrameIndices;
    final graph =
        current?.kind == FilterKind.autoLineart &&
            (bulk == null || bulk.length <= 1)
        ? _autoLineartPreviewGraph
        : null;
    final mode = _autoLineartControlMode;
    if (_publishedAutoLineartEditor &&
        identical(_publishedAutoLineartGraph, graph) &&
        (graph == null || _publishedAutoLineartMode == mode)) {
      return;
    }
    _publishedAutoLineartEditor = true;
    _publishedAutoLineartGraph = graph;
    _publishedAutoLineartMode = mode;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      notifier.value = graph == null
          ? null
          : AutoLineartCanvasEditor(
              graph: graph,
              mode: mode,
              onPointMoved: _moveAutoLineartPoint,
              onGraphChanged: _replaceAutoLineartGraph,
              // One touch on the canvas is one Undo step, grouped exactly
              // as a touch on the panel's own controls is.
              onEditStart: _editPointerDown,
              onEditEnd: _editPointerUp,
            );
    });
  }

  void _moveAutoLineartPoint(
    int pathIndex,
    int pointIndex,
    AutoLineartPoint point,
  ) {
    _autoLineartBeforeHandEdit ??= _autoLineartEditState;
    _autoLineartPreviewGraph = AutoLineartEngine.moveControlPoint(
      _autoLineartPreviewGraph!,
      pathIndex: pathIndex,
      pointIndex: pointIndex,
      point: point,
    );
    _autoLineartManualEdited = true;
    _scheduleAutoLineartPreviewUpdate();
  }

  void _replaceAutoLineartGraph(AutoLineartGraph graph) {
    _autoLineartBeforeHandEdit ??= _autoLineartEditState;
    _autoLineartPreviewGraph = graph;
    _autoLineartManualEdited = true;
    _scheduleAutoLineartPreviewUpdate();
    // A delete confirmed in a dialog comes after the touch has ended.
    if (_editPointers.isEmpty) _recordAutoLineartHandEdit();
  }

  /// Puts the control-point edit just finished into the filter's Undo
  /// history, in order with the settings' own steps: one drag, one tap or
  /// one confirmed delete is one step.
  void _recordAutoLineartHandEdit() {
    final before = _autoLineartBeforeHandEdit;
    _autoLineartBeforeHandEdit = null;
    if (before == null || identical(before.graph, _autoLineartPreviewGraph)) {
      return;
    }
    final after = _autoLineartEditState;
    void restore(_AutoLineartEditState state) {
      if (!mounted) return;
      setState(() {
        _autoLineartPreviewGraph = state.graph;
        _autoLineartEditBaselineGraph = state.baseline;
        _autoLineartManualEdited = state.manual;
      });
      _scheduleAutoLineartPreviewUpdate();
    }

    context.read<FilterService>().recordFilterEdit(
      undo: () => restore(before),
      redo: () => restore(after),
    );
  }

  Future<Uint8List?> _downscaleToBytes(
    ui.Image image,
    int width,
    int height,
    int previewWidth,
    int previewHeight,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImageRect(
      image,
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Rect.fromLTWH(0, 0, previewWidth.toDouble(), previewHeight.toDouble()),
      ui.Paint(),
    );
    image.dispose();
    final picture = recorder.endRecording();
    final small = await picture.toImage(previewWidth, previewHeight);
    final bytes = await small.toByteData(format: ui.ImageByteFormat.rawRgba);
    small.dispose();
    return bytes?.buffer.asUint8List();
  }

  Future<void> _loadPreviewBase() async {
    final layerId = widget.layerId;
    if (layerId == null) return;
    final ps = context.read<ProjectService>();
    final tm = ps.tileManagerOf(widget.projectId);
    final width = tm.canvasWidth;
    final height = tm.canvasHeight;
    if (width <= 0 || height <= 0) return;

    final key = ps.tileKeyFor(
      widget.projectId,
      widget.sceneId,
      widget.frameIndex,
      layerId,
    );
    final image = await tm.compositeLayerToImage(key);
    const maxSize = kFilterPreviewMaxSide;
    final scale = math.min(1.0, maxSize / math.max(width, height));
    final previewWidth = (width * scale).round().clamp(1, maxSize);
    final previewHeight = (height * scale).round().clamp(1, maxSize);
    final bytes = await _downscaleToBytes(
      image,
      width,
      height,
      previewWidth,
      previewHeight,
    );
    if (!mounted || bytes == null) return;

    final layers = ps.layersOf(
      widget.projectId,
      widget.sceneId,
      widget.frameIndex,
    );
    final selectionLayer = layers
        .where((l) => l.type == model.LayerType.selection)
        .firstOrNull;
    Uint8List? maskBytes;
    if (selectionLayer != null) {
      final maskImage = await tm.compositeLayerToImage(
        ps.tileKeyFor(
          widget.projectId,
          widget.sceneId,
          widget.frameIndex,
          selectionLayer.id,
        ),
      );
      maskBytes = await _downscaleToBytes(
        maskImage,
        width,
        height,
        previewWidth,
        previewHeight,
      );
      if (!mounted) return;
    }

    final otherImage = await LayerCompositor.composite(
      tm,
      layers,
      (layer) => ps.tileKeyFor(
        widget.projectId,
        widget.sceneId,
        widget.frameIndex,
        layer.id,
      ),
      width,
      height,
      keyframeOf: ps
          .frameKeyframes(widget.projectId, widget.sceneId, widget.frameIndex)
          .keyframeOf,
      groupKeyframeOf: ps
          .frameKeyframes(widget.projectId, widget.sceneId, widget.frameIndex)
          .groupKeyframeOf,
      transformOf: ps
          .frameKeyframes(widget.projectId, widget.sceneId, widget.frameIndex)
          .transformOf,
      meshOf: ps
          .frameKeyframes(widget.projectId, widget.sceneId, widget.frameIndex)
          .meshOf,
      shouldRender: (layer, _) => layer.id != layerId,
    );
    final backgroundBytes = await _downscaleToBytes(
      otherImage,
      width,
      height,
      previewWidth,
      previewHeight,
    );
    if (!mounted || layerId != widget.layerId) return;

    _previewScale = scale;
    _canvasW = width;
    _canvasH = height;
    _previewBase = bytes;
    // The layer may have changed (an applied filter): auto line art reads
    // it again.
    _forgetAutoLineartSource();
    _previewMask = maskBytes;
    _previewBackgroundBytes = backgroundBytes;
    _previewW = previewWidth;
    _previewH = previewHeight;
    _refreshPreviewSelection();
    // The lens area may have been started before the preview's size was
    // known.
    _previewLensMaskOf = null;
    _onLensMaskChanged();
    await _updatePreview();
  }

  void _scheduleAutoLineartPreviewUpdate() {
    if (_autoLineartPreviewUpdateScheduled) return;
    _autoLineartPreviewUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoLineartPreviewUpdateScheduled = false;
      if (mounted) _updatePreview();
    });
  }

  /// Switching candidates or cancelling never edits the drawing pixels.
  /// Clear the old image immediately, before the next asynchronous preview
  /// finishes, so the previous filter cannot appear on the new selection.
  void _clearPendingPreview() {
    _autoLineartPreviewRevision++;
    _previewRequestedFor = null;
    _previewImage?.dispose();
    _previewImage = null;
    _forgetAutoLineartSource();
    // The control points belong to the preview that was just dropped
    // (another filter, a cancel, an apply, or a different layer under
    // the open panel): they must not stay editable on the canvas over
    // whatever is shown next.
    _autoLineartBaseGraph = null;
    _autoLineartPreviewGraph = null;
    _autoLineartEditBaselineGraph = null;
    _autoLineartPreviewRoughWidth = null;
    _autoLineartPreviewSmoothingLevel = null;
    _autoLineartManualEdited = false;
    _autoLineartBeforeHandEdit = null;
    if (mounted) {
      _scheduleAutoLineartEditorPublish(
        context.read<FilterService>().currentFilter,
      );
    }
    widget.onCanvasPreviewChanged?.call(null);
  }

  /// Drops auto line art's full-size copy of the layer and its analysis
  /// (another filter is chosen, the preview is cancelled or applied, or the
  /// layer is read again); one still running is not used when it finishes.
  void _forgetAutoLineartSource() {
    _lineartSession++;
    _lineartSource = null;
    _lineartSourceLoading = null;
    _lineartAnalysis = null;
  }

  /// The layer at the canvas's size, as Apply reads it, for auto line art's
  /// analysis: read once, then kept until it is forgotten. Null when the
  /// layer is gone or the copy was forgotten while it was read.
  Future<Uint8List?> _autoLineartSource() {
    final source = _lineartSource;
    if (source != null) return Future.value(source);
    return _lineartSourceLoading ??= () async {
      final session = _lineartSession;
      final layerId = widget.layerId;
      if (layerId == null) return null;
      final ps = context.read<ProjectService>();
      final tm = ps.tileManagerOf(widget.projectId);
      final image = await tm.compositeLayerToImage(
        ps.tileKeyFor(
          widget.projectId,
          widget.sceneId,
          widget.frameIndex,
          layerId,
        ),
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      if (!mounted || session != _lineartSession || bytes == null) return null;
      return _lineartSource = bytes.buffer.asUint8List();
    }();
  }

  /// Auto line art's analysis of [source] for [rough] (canvas pixels), in a
  /// background isolate: the one already running or done for this width is
  /// shared (the preview and Apply may ask at once); a new width starts a
  /// new one.
  Future<AutoLineartGraph> _analyseAutoLineart(Uint8List source, double rough) {
    final known = _lineartAnalysis;
    if (known != null &&
        known.session == _lineartSession &&
        known.rough == rough) {
      return known.graph;
    }
    final tm = context.read<ProjectService>().tileManagerOf(widget.projectId);
    final graph = compute(analyzeAutoLineartInIsolate, (
      source,
      tm.canvasWidth,
      tm.canvasHeight,
      rough,
    ));
    _lineartAnalysis = (session: _lineartSession, rough: rough, graph: graph);
    return graph;
  }

  /// Brings auto line art's lines up to date with [filter]: the layer
  /// analysed at full size for its rough width, the control points for its
  /// smoothing, and the points moved by hand carried over to them. False
  /// when there is nothing to show: the layer could not be read, auto line
  /// art was left while it was analysed, or (with [latestOnly]) the rough
  /// width has changed since, for the preview that follows to finish.
  Future<bool> _syncAutoLineartGraph(
    FilterDef filter, {
    bool latestOnly = true,
  }) async {
    final session = _lineartSession;
    final source = _lineartSource ?? await _autoLineartSource();
    if (source == null || !mounted || session != _lineartSession) {
      return false;
    }
    final rough = filter.autoLineartRoughWidth;
    final smoothingLevel = filter.autoLineartSmoothing.round().clamp(0, 10);
    if (_autoLineartBaseGraph == null ||
        _autoLineartPreviewRoughWidth != rough) {
      final AutoLineartGraph graph;
      _lineartAnalysesWaiting.value++;
      try {
        graph = await _analyseAutoLineart(source, rough);
      } finally {
        if (mounted) _lineartAnalysesWaiting.value--;
      }
      if (!mounted || session != _lineartSession) return false;
      if (latestOnly &&
          context.read<FilterService>().currentFilter?.autoLineartRoughWidth !=
              rough) {
        return false;
      }
      // The preview and Apply may both have waited for this analysis.
      if (_autoLineartBaseGraph == null ||
          _autoLineartPreviewRoughWidth != rough) {
        _autoLineartBaseGraph = graph;
        _autoLineartPreviewRoughWidth = rough;
        _prepareAutoLineartControls(smoothingLevel);
      }
    }
    if (_autoLineartPreviewSmoothingLevel != smoothingLevel ||
        _autoLineartPreviewGraph == null) {
      _prepareAutoLineartControls(smoothingLevel);
    }
    return true;
  }

  /// Auto line art's control points for [smoothingLevel] from the analysed
  /// lines, with the points moved by hand carried over.
  void _prepareAutoLineartControls(int smoothingLevel) {
    final previousBaseline = _autoLineartEditBaselineGraph;
    final previousEdited = _autoLineartPreviewGraph;
    final preserveManual =
        _autoLineartManualEdited &&
        previousBaseline != null &&
        previousEdited != null;
    final prepared = AutoLineartEngine.prepareEditableGraph(
      _autoLineartBaseGraph!,
      smoothingLevel: smoothingLevel,
    );
    final transferred = preserveManual
        ? AutoLineartEngine.transferControlEditsWithBaseline(
            previousBaseline,
            previousEdited,
            prepared,
          )
        : (graph: prepared, baseline: prepared);
    _autoLineartPreviewGraph = transferred.graph;
    _autoLineartEditBaselineGraph = transferred.baseline;
    _autoLineartPreviewSmoothingLevel = smoothingLevel;
    _autoLineartManualEdited = preserveManual;
  }

  /// Auto line art for Apply on this frame, drawn at the canvas's size from
  /// the lines the preview shows: the points as moved by hand, or else the
  /// analysis the preview made of these very pixels ([data]). Null when
  /// there is none to use (the layer has changed since it was read): the
  /// filter then analyses [data] itself, as the preview would.
  Future<Uint8List?> _autoLineartForApply(
    FilterDef filter,
    Uint8List data,
    int width,
    int height,
  ) async {
    final bulk = widget.bulkFrameIndices;
    final editable = bulk == null || bulk.length <= 1;
    final current =
        _sameBytes(_lineartSource, data) &&
        await _syncAutoLineartGraph(filter, latestOnly: false);
    if (!mounted) return null;
    final AutoLineartGraph graph;
    if (editable &&
        _autoLineartManualEdited &&
        _autoLineartPreviewGraph != null) {
      graph = _autoLineartPreviewGraph!;
    } else if (current && _autoLineartBaseGraph != null) {
      // In bulk the other frames are analysed as they are: this one is
      // drawn the same way (without the points moved by hand).
      graph = AutoLineartEngine.prepareEditableGraph(
        _autoLineartBaseGraph!,
        smoothingLevel: filter.autoLineartSmoothing.round().clamp(0, 10),
      );
    } else {
      return null;
    }
    return compute(renderAutoLineartInIsolate, (
      graph: graph,
      width: width,
      height: height,
      outputWidthPx: filter.autoLineartOutputWidth,
      taperLengthPx: filter.autoLineartTaper
          ? filter.autoLineartTaperLength
          : 0.0,
      color: filter.autoLineartColor,
    ));
  }

  /// Whether [a] holds the same bytes as [b] (compared four at a time).
  static bool _sameBytes(Uint8List? a, Uint8List b) {
    if (a == null || a.length != b.length) return false;
    if (a.length % 4 == 0 &&
        a.offsetInBytes % 4 == 0 &&
        b.offsetInBytes % 4 == 0) {
      final wa = a.buffer.asInt32List(a.offsetInBytes, a.length ~/ 4);
      final wb = b.buffer.asInt32List(b.offsetInBytes, b.length ~/ 4);
      for (var i = 0; i < wa.length; i++) {
        if (wa[i] != wb[i]) return false;
      }
      return true;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _chooseFilter(
    FilterService service,
    FilterDef filter, {
    bool reload = false,
  }) {
    if (_applying || (!reload && service.currentFilter?.id == filter.id)) {
      return;
    }
    // The selection itself only takes [filterAppliesToSelection]; the
    // rest are hidden from its list, and this is the guard for any other
    // way one could be chosen.
    if (widget.targetIsSelection && !filterAppliesToSelection(filter.kind)) {
      _showNotForSelectionNotice();
      return;
    }
    // A locked layer is told when the filter is opened, not after the
    // settings are adjusted (the owner's choice, 2026-11-27).
    if (_targetLayerLocked()) {
      _showLockedFilterNotice();
      return;
    }
    _clearPendingPreview();
    // Leaving the open filter without applying puts its values back first,
    // so that the tile's own fix below is not taken for an edit to undo.
    if (service.currentFilter?.id != filter.id) service.clearCurrentFilter();
    _autoLineartBaseGraph = null;
    _autoLineartPreviewGraph = null;
    _autoLineartEditBaselineGraph = null;
    _autoLineartPreviewRoughWidth = null;
    _autoLineartPreviewSmoothingLevel = null;
    _autoLineartManualEdited = false;
    _autoLineartBeforeHandEdit = null;
    setState(() => _collapsed = false);
    if (_isInstantColorInvert(filter) &&
        (filter.toneCurvePreset != ToneCurvePreset.invert ||
            filter.toneCurvePoints.isNotEmpty ||
            filter.toneCurveRedPoints.isNotEmpty ||
            filter.toneCurveGreenPoints.isNotEmpty ||
            filter.toneCurveBluePoints.isNotEmpty)) {
      // A previously edited Filter0025 must still be a pure inversion.
      // Custom tone curves remain editable through the separate Tone Curve
      // filter; the named Invert tile always performs an exact inversion.
      service.updateFilterParams(
        filter.id,
        toneCurvePreset: ToneCurvePreset.invert,
        toneCurvePoints: const [],
        toneCurveRedPoints: const [],
        toneCurveGreenPoints: const [],
        toneCurveBluePoints: const [],
      );
    }
    service.selectFilter(filter.id);
  }

  void _cancelPreview() {
    if (_applying) return;
    _clearPendingPreview();
    context.read<FilterService>().clearCurrentFilter();
    setState(() => _collapsed = false);
  }

  Future<void> _updatePreview() async {
    final base = _previewBase;
    final filter = context.read<FilterService>().currentFilter;
    _previewRequestedFor = filter;
    if (base == null || filter == null || !mounted) return;
    if (_previewRunning) {
      _previewAgain = true;
      return;
    }
    _previewRunning = true;
    try {
      await _runPreview(base, filter);
    } finally {
      _previewRunning = false;
    }
    if (_previewAgain && mounted) {
      _previewAgain = false;
      await _updatePreview();
    }
  }

  Future<void> _runPreview(Uint8List base, FilterDef filter) async {
    final previewRevision = ++_autoLineartPreviewRevision;
    final Uint8List filtered;
    if (filter.kind == FilterKind.autoLineart) {
      // The layer analysed at its own size (in the background, when the
      // rough width changes): the lines are the ones Apply draws, shown
      // here at the preview's size.
      if (!await _syncAutoLineartGraph(filter) || !mounted) return;
      final line = AutoLineartEngine.render(
        _autoLineartPreviewGraph!,
        _previewW,
        _previewH,
        outputWidthPx: math.max(
          1.0,
          filter.autoLineartOutputWidth * _previewScale,
        ),
        taperLengthPx: filter.autoLineartTaper
            ? filter.autoLineartTaperLength * _previewScale
            : 0,
        smoothing: 0,
        color: filter.autoLineartColor,
      );
      final composed = AutoLineartEngine.composePreview(
        base,
        line,
        roughOpacity: 0.4,
      );
      final selection = _previewSelection;
      // The selection itself is the target: the filter reshapes it, so the
      // preview is not kept inside the old selection (that would clip the
      // feather/warp the filter is for).
      final restrictTo = widget.targetIsSelection ? null : selection;
      filtered = restrictTo == null
          ? composed
          : restrictToSelection(base, composed, restrictTo);
    } else {
      final selection = _previewSelection;
      // The selection itself is the target: the filter reshapes it, so the
      // preview is not kept inside the old selection (that would clip the
      // feather/warp the filter is for).
      final restrictTo = widget.targetIsSelection ? null : selection;
      // The glasses filter bends its own lens area (started from the
      // selection); sphere shading takes the selection as its area when no
      // selection layer is painted.
      final mask = switch (filter.kind) {
        FilterKind.lensDistortion when widget.lensMask != null =>
          _previewLensMask,
        FilterKind.sphereShading
            when _previewMask == null && selection != null =>
          coverageAsRgbaMask(selection),
        _ => _previewMask,
      };
      filtered = await compute(runFilterPreviewInSelection, (
        (
          filter: filter,
          data: base,
          width: _previewW,
          height: _previewH,
          scale: _previewScale,
          canvasWidth: _canvasW,
          canvasHeight: _canvasH,
          mask: mask,
          background: _previewBackgroundBytes,
          frameIndex: widget.frameIndex,
        ),
        restrictTo,
      ));
      if (!mounted) return;
    }
    // An opacity-locked layer keeps the opacity of every pixel when the
    // filter is applied (as a stroke does): the preview shows the same.
    final shown =
        !filterGeneratesLayer(filter.kind) && _targetLayerOpacityLocked()
        ? TileManager.opacityLocked(filtered, base) ??
              Uint8List(filtered.length)
        : filtered;
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      shown,
      _previewW,
      _previewH,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final image = await completer.future;
    if (!mounted ||
        previewRevision != _autoLineartPreviewRevision ||
        !identical(context.read<FilterService>().currentFilter, filter)) {
      image.dispose();
      return;
    }
    setState(() {
      _previewImage?.dispose();
      _previewImage = image;
    });
    widget.onCanvasPreviewChanged?.call(image.clone());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final service = context.watch<FilterService>();
    final query = service.searchQuery;
    final folderIds = {for (final folder in service.folders) folder.id};
    final folderFilter =
        _folderFilter == '' || folderIds.contains(_folderFilter)
        ? _folderFilter
        : null;
    final filters = service.galleryFilters.where((f) {
      // The selection itself only takes filters that reshape its coverage
      // (see [filterAppliesToSelection]): the rest are not listed at all.
      if (widget.targetIsSelection && !filterAppliesToSelection(f.kind)) {
        return false;
      }
      if (_showFavoritesOnly && !f.isFavorite) return false;
      if (folderFilter == '' && folderIds.contains(f.folderId)) return false;
      if (folderFilter != null &&
          folderFilter != '' &&
          f.folderId != folderFilter) {
        return false;
      }
      // The name, or one of the tags (in this language).
      return filterSearchMatches(l10n, f, query) ||
          (query.trim().isNotEmpty &&
              tagsMatch(localizeAssetTags(l10n, f.tags), query));
    }).toList();
    final current = service.currentFilter;
    _scheduleAutoLineartEditorPublish(current);

    // Also follows changes made outside the panel (dragging sphere
    // shading's light or the fisheye's centre on the canvas). Every change
    // replaces the filter, so identity says whether this one was previewed.
    if (current != null && !identical(current, _previewRequestedFor)) {
      _previewRequestedFor = current;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updatePreview();
      });
    }
    final lensFilterId = current?.kind == FilterKind.lensDistortion
        ? current!.id
        : null;
    if (lensFilterId != _lensMaskStartedFor && widget.lensMask != null) {
      _lensMaskStartedFor = lensFilterId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (lensFilterId == null) {
          widget.lensMask?.reset();
        } else {
          unawaited(_startLensMask());
        }
      });
    }

    if (widget.bottomBar) {
      return _buildBottomBar(context, l10n, service, filters, current);
    }

    // While a filter is edited the panel floats over the canvas with no
    // background, and touches on its empty parts go through to the canvas
    // (a Card would take them, as would the scroll view's own area).
    // PC/DeXモードのドックでは、ペインの面をそのまま使い、ペインいっぱいに
    // 広げる（たたむのもペインの見出しで行う）。
    final docked = DockedPanelScope.of(context);
    final shell = docked
        ? (Widget child) => child
        : current == null
        ? (Widget child) => MenuCard(
            elevation: 0, // Prevent black shadows around the floating panel.
            surfaceTintColor: Colors.transparent,
            child: child,
          )
        : (Widget child) =>
              Material(type: MaterialType.transparency, child: child);
    final collapsed = !docked && current != null && _collapsed;
    final instantInvert = current != null && _isInstantColorInvert(current);
    return shell(
      SizedBox(
        width: 300,
        height: current == null
            ? 520
            : instantInvert
            ? (widget.selectionMask == null ? 196 : 268)
            : collapsed
            ? 244
            // Auto line art's preview and control points are on the
            // canvas now, so its panel is controls only and shorter,
            // leaving more of the canvas clear to edit the points on.
            : current.kind == FilterKind.autoLineart
            ? 460
            : 578,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: _outlinedOverCanvas(
            context,
            enabled: !docked && current != null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (current == null) ...[
                  PanelCenterCloseBar(onClose: widget.onClose),
                  _listTitleRow(l10n),
                  if (widget.targetIsSelection) _selectionTargetNote(l10n),
                  if (_showSearch && !_reordering) _searchField(l10n, service),
                  if (service.folders.isNotEmpty && !_reordering)
                    _folderChips(l10n, service, folderFilter),
                  const SizedBox(height: 6),
                  Expanded(
                    child: _reordering
                        ? _reorderList(l10n, service)
                        : _filterCards(l10n, service, filters, current),
                  ),
                  if (filters.isEmpty && !_reordering)
                    _emptyList(l10n, service),
                ] else ...[
                  _editHeader(
                    l10n,
                    service,
                    current,
                    collapsed,
                    withClose: false,
                  ),
                  if (!collapsed && !instantInvert)
                    Expanded(child: _editControls(l10n, service, current)),
                  if (instantInvert && widget.selectionMask != null)
                    Flexible(
                      child: SingleChildScrollView(
                        child: _selectionScope(l10n),
                      ),
                    ),
                  const SizedBox(height: 6),
                  _settingsPresetButtons(l10n, service, current),
                  _actionRow(l10n, service, current),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Phones: the panel runs along the bottom of the screen at full width,
  /// under the canvas (whose chrome is hidden meanwhile), so it never covers
  /// the picture, and the preview shows on the canvas itself.
  Widget _buildBottomBar(
    BuildContext context,
    AppLocalizations l10n,
    FilterService service,
    List<FilterDef> filters,
    FilterDef? current,
  ) {
    final collapsed = current != null && _collapsed;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final maxControls = screenHeight * 0.26;
    return Material(
      key: const ValueKey('filter-bottom-bar'),
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        child: _outlinedOverCanvas(
          context,
          enabled: current != null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (current == null) ...[
                if (widget.targetIsSelection) _selectionTargetNote(l10n),
                if (_showSearch && !_reordering) _searchField(l10n, service),
                if (service.folders.isNotEmpty && !_reordering)
                  _folderChips(l10n, service, _folderFilterIn(service)),
                SizedBox(
                  height: math.min(228.0, screenHeight * 0.30),
                  child: _reordering
                      ? _reorderList(l10n, service)
                      : _filterCards(l10n, service, filters, current),
                ),
                if (filters.isEmpty && !_reordering)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: _emptyList(l10n, service),
                  ),
              ] else ...[
                if (!collapsed && !_isInstantColorInvert(current))
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxControls),
                    child: _editControls(l10n, service, current),
                  ),
                if (_isInstantColorInvert(current) &&
                    widget.selectionMask != null)
                  _selectionScope(l10n),
                const SizedBox(height: 4),
                _settingsPresetButtons(l10n, service, current),
                _actionRow(l10n, service, current),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFocusHeaderMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<FilterService>();
    return PopupMenuButton<_FocusFilterMenuAction>(
      key: const ValueKey('filter-focus-menu-actions'),
      icon: const Icon(Icons.more_vert, size: 20),
      padding: EdgeInsets.zero,
      itemBuilder: (menuContext) {
        // Read the current mode when the menu opens rather than when the
        // focus window first builds; the child may switch list/edit mode later.
        final current = service.currentFilter;
        if (current == null) {
          return [
            // 入れている間は右端に印を付ける（一覧が絞られていることが
            // 分かる）。チェックの付く項目は字下げされ、ほかの項目と文字の
            // 始まりがずれるので使わない。
            PopupMenuItem(
              key: const ValueKey('filter-focus-menu-favorites-only'),
              value: _FocusFilterMenuAction.toggleFavoritesOnly,
              child: Row(
                children: [
                  Expanded(child: Text(l10n.creativePanelFavoritesOnlyTooltip)),
                  if (_showFavoritesOnly)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 8),
                      // メニューの文字色で描く（本文の色を受け継ぐと、
                      // メニューの背景だけ暗いテーマで見えない）。
                      child: Icon(
                        Icons.check,
                        color: PopupMenuTheme.of(menuContext).iconColor,
                        key: const ValueKey(
                          'filter-focus-menu-favorites-only-on',
                        ),
                        size: 20,
                      ),
                    ),
                ],
              ),
            ),
            PopupMenuItem(
              value: _FocusFilterMenuAction.toggleSearch,
              child: Text(l10n.creativePanelSearchTooltip),
            ),
            PopupMenuItem(
              value: _FocusFilterMenuAction.importFilter,
              child: Text(l10n.creativePanelImportButton),
            ),
            PopupMenuItem(
              value: _FocusFilterMenuAction.folders,
              child: Text(l10n.creativePanelFolderButton),
            ),
            PopupMenuItem(
              value: _FocusFilterMenuAction.reorder,
              child: Text(
                _reordering ? l10n.filterReorderDone : l10n.filterReorder,
              ),
            ),
          ];
        }
        return [
          PopupMenuItem(
            value: _FocusFilterMenuAction.backToList,
            child: Text(l10n.filterBackToList),
          ),
          PopupMenuItem(
            value: _FocusFilterMenuAction.exportFilter,
            child: Text(l10n.shareCardExportMenu),
          ),
          if (!_isInstantColorInvert(current))
            PopupMenuItem(
              value: _FocusFilterMenuAction.toggleCollapse,
              child: Text(
                _collapsed ? l10n.filterPanelExpand : l10n.filterPanelCollapse,
              ),
            ),
        ];
      },
      onSelected: (action) {
        switch (action) {
          case _FocusFilterMenuAction.toggleFavoritesOnly:
            setState(() => _showFavoritesOnly = !_showFavoritesOnly);
            break;
          case _FocusFilterMenuAction.toggleSearch:
            _setSearchShown(!_showSearch);
            break;
          case _FocusFilterMenuAction.importFilter:
            unawaited(_importFilterCard());
            break;
          case _FocusFilterMenuAction.folders:
            _openFolderManagement(service);
            break;
          case _FocusFilterMenuAction.reorder:
            setState(() => _reordering = !_reordering);
            break;
          case _FocusFilterMenuAction.backToList:
            _cancelPreview();
            break;
          case _FocusFilterMenuAction.exportFilter:
            final selected = service.currentFilter;
            if (selected != null) {
              unawaited(
                SharedAssetCardService.exportSettings(
                  context,
                  kind: 'filter',
                  name: filterDisplayName(l10n, selected),
                  settings: selected.toJson(),
                ),
              );
            }
            break;
          case _FocusFilterMenuAction.toggleCollapse:
            setState(() => _collapsed = !_collapsed);
            break;
        }
      },
    );
  }

  /// The list's title, favourites-only and search toggles (and, in the
  /// bottom bar, the close button).
  Widget _listTitleRow(AppLocalizations l10n, {bool withClose = false}) {
    final bulk = widget.bulkFrameIndices;
    // ドックでは窓の見出しが「フィルター」を出すので、同じ題を重ねない
    // （一括適用の件数の題は窓の見出しに無いので出す）。
    final hideTitle = bulk == null && DockedPanelScope.of(context);
    final buttons = [
      IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: l10n.creativePanelFavoritesOnlyTooltip,
        icon: Icon(
          _showFavoritesOnly ? Icons.star : Icons.star_outline,
          size: 18,
        ),
        onPressed: () =>
            setState(() => _showFavoritesOnly = !_showFavoritesOnly),
      ),
      IconButton(
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.search, size: 18),
        tooltip: l10n.creativePanelSearchTooltip,
        onPressed: () => _setSearchShown(!_showSearch),
      ),
      IconButton(
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.file_open_outlined, size: 18),
        tooltip: l10n.creativePanelImportButton,
        onPressed: _importFilterCard,
      ),
      IconButton(
        key: const ValueKey('filter-folders'),
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.folder_outlined, size: 18),
        tooltip: l10n.creativePanelFolderButton,
        onPressed: () => _openFolderManagement(context.read<FilterService>()),
      ),
      IconButton(
        key: const ValueKey('filter-reorder'),
        visualDensity: VisualDensity.compact,
        isSelected: _reordering,
        icon: const Icon(Icons.swap_vert, size: 18),
        tooltip: _reordering ? l10n.filterReorderDone : l10n.filterReorder,
        onPressed: () => setState(() => _reordering = !_reordering),
      ),
    ];
    if (hideTitle && !withClose) {
      // ドックの窓では題を出さないので、操作だけを行の終わりにそろえ、
      // 窓の幅に入らなければ次の行へ回す（PCの作業画面の幅600pxの窓で、
      // 5つの操作が窓の外へ54pxはみ出した）。
      return SizedBox(
        width: double.infinity,
        child: Wrap(alignment: WrapAlignment.end, children: buttons),
      );
    }
    return Row(
      children: [
        Expanded(
          child: hideTitle
              ? const SizedBox.shrink()
              : Text(
                  bulk != null
                      ? l10n.filterPanelTitleBulk(bulk.length)
                      : l10n.filterPanelTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: localizedHeadingStyle(
                    context,
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
        ),
        ...buttons,
        if (withClose) PanelCenterCloseBar(onClose: widget.onClose),
      ],
    );
  }

  Future<void> _importFilterCard() async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['png'],
      );
      final path = selection?.files.firstOrNull?.path;
      if (path == null || !mounted) return;
      final data =
          jsonDecode(
                await SharedAssetCardService.readSettingsFile(
                  path,
                  kind: 'filter',
                ),
              )
              as Map<String, dynamic>;
      if (!FilterDef.hasKnownKind(data)) {
        throw const FormatException('Unknown filter');
      }
      if (!mounted) return;
      final filter = FilterDef.fromJson(data);
      final service = context.read<FilterService>();
      if (filter.isSettingsPreset) {
        await service.saveSettingsPreset(filter, filter.name);
      } else {
        service.addFilter(
          filter.copyWith(
            id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
            isFavorite: false,
            clearFolder: true,
          ),
          select: false,
        );
      }
    } catch (error) {
      if (mounted) {
        _showFilterSnackBar(
          context,
          SnackBar(
            content: Text(
              l10n.shareCardImportFailedSnackbar(
                fileFailureReason(l10n, error),
              ),
            ),
          ),
        );
      }
    }
  }

  /// 一覧が空のときの文。フィルターはあるのに、お気に入りのみ・フォルダ・
  /// 検索で全部隠れたときは「ありません」と言わず、絞り込みを外す道を出す
  /// （お気に入りのみを入れたまま閉じると、次に開いた一覧が空に見えた）。
  Widget _emptyList(AppLocalizations l10n, FilterService service) {
    if (service.galleryFilters.isEmpty) {
      return Text(l10n.filterEmpty, textAlign: TextAlign.center);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.filterNoMatch, textAlign: TextAlign.center),
        TextButton(
          key: const ValueKey('filter-list-show-all'),
          onPressed: () {
            setState(() {
              _showFavoritesOnly = false;
              _folderFilter = null;
            });
            _setSearchShown(false);
          },
          child: Text(l10n.filterShowAll),
        ),
      ],
    );
  }

  void _setSearchShown(bool shown) => setState(() {
    _showSearch = shown;
    // 閉じた検索の言葉で一覧を隠したままにしない（開き直した欄は空なのに、
    // 一致しないフィルターが出なかった）。
    if (!shown) context.read<FilterService>().setSearchQuery('');
  });

  Widget _searchField(AppLocalizations l10n, FilterService service) =>
      _FilterSearchField(
        hint: l10n.filterSearchHint,
        onChanged: service.setSearchQuery,
        onClose: () => _setSearchShown(false),
      );

  Future<void> _showFilterActions(
    FilterService service,
    FilterDef filter,
    AppLocalizations l10n,
  ) async {
    final action = await showDialog<_FilterCardAction>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(filterDisplayName(l10n, filter)),
        children: [
          SimpleDialogOption(
            onPressed: () =>
                Navigator.pop(dialogContext, _FilterCardAction.duplicate),
            child: Text(l10n.commonDuplicate),
          ),
          // The folder and the tags sort the list; built-in filters can
          // have them too (as the built-in brushes, tones and stamps).
          SimpleDialogOption(
            key: const ValueKey('filter-action-move'),
            onPressed: () =>
                Navigator.pop(dialogContext, _FilterCardAction.move),
            child: Text(l10n.folderMoveToTitle),
          ),
          SimpleDialogOption(
            key: const ValueKey('filter-action-tags'),
            onPressed: () =>
                Navigator.pop(dialogContext, _FilterCardAction.tags),
            child: Text(l10n.creativePanelTagsLabel),
          ),
          if (!service.isBuiltIn(filter.id)) ...[
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.pop(dialogContext, _FilterCardAction.rename),
              child: Text(l10n.commonRename),
            ),
            if (!filter.isFavorite)
              SimpleDialogOption(
                onPressed: () =>
                    Navigator.pop(dialogContext, _FilterCardAction.delete),
                child: Text(l10n.commonDelete),
              ),
          ],
        ],
      ),
    );
    if (mounted && action != null) {
      await _manageFilter(action, service, filter, l10n);
    }
  }

  Future<void> _manageFilter(
    _FilterCardAction action,
    FilterService service,
    FilterDef filter,
    AppLocalizations l10n,
  ) async {
    final name = filterDisplayName(l10n, filter);
    switch (action) {
      case _FilterCardAction.duplicate:
        service.duplicateFilter(filter.id);
      case _FilterCardAction.rename:
        await showDialog<void>(
          context: context,
          builder: (_) => NameEntryDialog(
            title: l10n.commonRename,
            confirmLabel: l10n.commonSave,
            cancelLabel: l10n.commonCancel,
            initialName: name,
            onSubmit: (name) async => service.renameFilter(filter.id, name),
          ),
        );
      case _FilterCardAction.move:
        showMoveToCreativeFolderSheet(
          context,
          desktopMode: DockedPanelScope.of(context),
          folders: [
            for (final folder in service.folders)
              (id: folder.id, name: folder.name),
          ],
          onSelect: (folderId) => service.moveToFolder(filter.id, folderId),
        );
      case _FilterCardAction.tags:
        await showAssetTagDialog(
          context,
          assetName: name,
          currentTags: localizeAssetTags(l10n, filter.tags),
          suggestions: localizeAssetTags(l10n, service.allTags()),
          // The dialog edits the tags as shown; the built-in tags are kept
          // by their keys.
          onSave: (tags) =>
              service.setTags(filter.id, delocalizeAssetTags(l10n, tags)),
        );
      case _FilterCardAction.delete:
        if (await confirmDelete(context, itemName: name) && mounted) {
          service.removeFilter(filter.id);
        }
    }
  }

  /// [_folderFilter] if its folder still exists ('' and null as they are).
  String? _folderFilterIn(FilterService service) =>
      _folderFilter == '' ||
          service.folders.any((folder) => folder.id == _folderFilter)
      ? _folderFilter
      : null;

  /// Every filter, the filters in no folder, then each folder (shown once
  /// there is a folder).
  Widget _folderChips(
    AppLocalizations l10n,
    FilterService service,
    String? selected,
  ) {
    Widget chip(Key key, String label, String? value) => Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: ChoiceChip(
        key: key,
        label: Text(
          label,
          style: localizedHeadingStyle(context, const TextStyle(fontSize: 12)),
        ),
        selected: selected == value,
        onSelected: (_) => setState(() => _folderFilter = value),
        visualDensity: VisualDensity.compact,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            chip(
              const ValueKey('filter-folder-all'),
              l10n.creativePanelFolderAllChip,
              null,
            ),
            chip(const ValueKey('filter-folder-none'), l10n.folderNone, ''),
            for (final folder in service.folders)
              chip(
                ValueKey('filter-folder-${folder.id}'),
                folder.name,
                folder.id,
              ),
          ],
        ),
      ),
    );
  }

  void _openFolderManagement(FilterService service) {
    showFolderManagementSheet(
      context,
      desktopMode: DockedPanelScope.of(context),
      getFolders: () => [
        for (final folder in service.folders)
          (id: folder.id, name: folder.name, isFavorite: folder.isFavorite),
      ],
      onCreate: (name) => service.createFolder(name),
      onRename: service.renameFolder,
      onToggleFavorite: service.toggleFolderFavorite,
      onReorder: service.reorderFolder,
      onDelete: (id) async {
        await service.deleteFolder(id);
        if (mounted && _folderFilter == id) {
          setState(() => _folderFilter = null);
        }
      },
    );
  }

  /// The whole list (no folder, favourite or search narrowing it) as rows
  /// with a handle to drag each into another place.
  Widget _reorderList(AppLocalizations l10n, FilterService service) {
    final all = service.galleryFilters;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.filterReorderHint,
          style: TextStyle(fontSize: 12, color: muted),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: ReorderableListView.builder(
            key: const ValueKey('filter-reorder-list'),
            buildDefaultDragHandles: false,
            itemCount: all.length,
            // The place it lands once taken out, as [moveInGallery] wants.
            onReorderItem: (oldIndex, newIndex) =>
                service.moveInGallery(all[oldIndex].id, newIndex),
            itemBuilder: (context, index) {
              final filter = all[index];
              return ListTile(
                key: ValueKey('filter-reorder-${filter.id}'),
                dense: true,
                contentPadding: const EdgeInsetsDirectional.only(start: 4),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: FilterSamplePreview(filter, width: 44, height: 32),
                ),
                title: Text(
                  filterDisplayName(l10n, filter),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: ReorderableDragStartListener(
                  index: index,
                  child: SizedBox(
                    width: dockedControlExtent(context),
                    height: dockedControlExtent(context),
                    child: Icon(
                      Icons.drag_handle,
                      semanticLabel: l10n.filterReorder,
                    ),
                  ),
                ),
              );
            },
          ).clipListInk(),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            if (service.inUserOrder)
              TextButton(
                key: const ValueKey('filter-reorder-reset'),
                onPressed: service.resetGalleryOrder,
                child: Text(l10n.filterReorderReset),
              ),
            TextButton(
              key: const ValueKey('filter-reorder-done'),
              onPressed: () => setState(() => _reordering = false),
              child: Text(l10n.filterReorderDone),
            ),
          ],
        ),
      ],
    );
  }

  /// The catalog is a vertical 2/3-column gallery. It is only mounted while
  /// no preview is active, so the canvas and filter adjustments have room.
  Widget _filterCards(
    AppLocalizations l10n,
    FilterService service,
    List<FilterDef> filters,
    FilterDef? current,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 名前は12pxで2行まで（以前は9px・11pxで、見本の下で読みにくかった）。
        // 名前の行は文字の大きさに合わせて高くし、見本の高さは今までどおり。
        // 名前の欄（カードの幅から星の欄と余白を引いた幅）が、12pxの
        // 7.5文字ぶんより狭くなる列の数は使わない（大きな文字の2列で、
        // 仏語の「Encrage」が「Encra / ge」と語の途中で折れた）。
        final scaler = MediaQuery.textScalerOf(context);
        final docked = DockedPanelScope.of(context);
        // PCドックでは2列を基本にし、カードを詰める（以前は名前幅の判定で
        // 1列になり、1枚約110px高で3枚しか見えなかった。2026-12-21監査）。
        final minNameWidth = scaler.scale(12) * (docked ? 5 : 7.5);
        double nameWidth(int n) =>
            (constraints.maxWidth - 6 * (n - 1)) / n -
            10 -
            (docked ? 24 : 32) -
            6;
        var columns = constraints.maxWidth >= 390 ? 3 : 2;
        while (columns > (docked ? 2 : 1) &&
            nameWidth(columns) < minNameWidth) {
          columns--;
        }
        if (docked && constraints.maxWidth < 200) columns = 1;
        final nameRowHeight = docked
            ? math.max(32.0, scaler.scale(12) * 1.25 * 2 + 2)
            : math.max(40.0, scaler.scale(12) * 1.25 * 2 + 4);
        final previewHeight = docked ? 44.0 : 81 + scaler.scale(18) - 18;
        // カードを押したときの色を一覧の中に限る（パネルの面へ描くと、
        // スクロールで半分隠れたカードの色が一覧の上下へはみ出す）。
        return GridView.builder(
          key: const ValueKey('filter-tile-grid'),
          scrollDirection: Axis.vertical,
          padding: const EdgeInsets.symmetric(vertical: 4),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            mainAxisExtent: previewHeight + (docked ? 10 : 13) + nameRowHeight,
          ),
          itemCount: filters.length,
          itemBuilder: (context, index) {
            final filter = filters[index];
            final premium = _premiumFeatureFor(filter);
            final locked =
                premium != null &&
                !context.watch<PremiumService>().isFeatureAvailable(premium);
            final selected = filter.id == current?.id;
            final scheme = Theme.of(context).colorScheme;
            final builtIn = service.isBuiltIn(filter.id);
            final docked = DockedPanelScope.of(context);
            final actionExtent = dockedControlExtent(context);
            final actionOffset = docked ? 3.0 : -3.0;
            final actionBottom = docked ? 7.0 : 1.0;
            final shape = RoundedRectangleBorder(
              side: BorderSide(
                color: selected ? scheme.primary : scheme.outlineVariant,
                width: selected ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(8),
            );
            final child = Material(
              type: MaterialType.transparency,
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(5),
                    child: Column(
                      children: [
                        // 見本は実際にかけた結果だけを見せる（右下に重ねて
                        // いた種類の小さな印は、見本と名前で分かることを
                        // 繰り返すだけで、何を表すか読み取れなかった）。
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, size) => FilterSamplePreview(
                              filter,
                              width: math.max(1.0, size.maxWidth),
                              height: math.max(1.0, size.maxHeight),
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        SizedBox(
                          height: nameRowHeight,
                          child: Row(
                            children: [
                              SizedBox(width: docked ? 24 : 32),
                              Expanded(
                                child: Text(
                                  filterDisplayName(l10n, filter),
                                  maxLines: 2,
                                  textAlign: TextAlign.start,
                                  overflow: TextOverflow.ellipsis,
                                  // 名前はブラシ・トーン・スタンプの一覧と同じ
                                  // 見出しの書体。
                                  style: localizedHeadingStyle(
                                    context,
                                    const TextStyle(fontSize: 12, height: 1.25),
                                  ),
                                ),
                              ),
                              // 右の書き出しのボタンは自作のフィルターだけ。
                              // 組み込みでは名前の欄に使う。
                              SizedBox(width: builtIn ? 6 : (docked ? 24 : 32)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // The picture is opaque, so the card's touch feedback is
                  // painted on a transparent surface above it.
                  Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      key: ValueKey('filter-card-${filter.id}'),
                      onTap: locked
                          ? null
                          : () => _chooseFilter(service, filter),
                      onLongPress: locked
                          ? null
                          : () => _showFilterActions(service, filter, l10n),
                      onSecondaryTap: locked
                          ? null
                          : () => _showFilterActions(service, filter, l10n),
                    ),
                  ),
                  // PC docks use a 36px pointer target; phones keep 48px.
                  // Shift the smaller desktop target so the icon stays on the
                  // same centerline as the filter-name row.
                  PositionedDirectional(
                    start: actionOffset,
                    bottom: actionBottom,
                    child: IconButton(
                      key: ValueKey('filter-favorite-${filter.id}'),
                      padding: EdgeInsets.zero,
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      constraints: BoxConstraints.tightFor(
                        width: actionExtent,
                        height: actionExtent,
                      ),
                      tooltip: filter.isFavorite
                          ? l10n.colorPickerFavoriteRemove
                          : l10n.colorPickerFavoriteAdd,
                      onPressed: () => service.toggleFavorite(filter.id),
                      icon: Icon(
                        filter.isFavorite ? Icons.star : Icons.star_outline,
                        size: 15,
                      ),
                    ),
                  ),
                  if (!builtIn)
                    PositionedDirectional(
                      end: actionOffset,
                      bottom: actionBottom,
                      child: IconButton(
                        key: ValueKey('filter-export-${filter.id}'),
                        padding: EdgeInsets.zero,
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        constraints: BoxConstraints.tightFor(
                          width: actionExtent,
                          height: actionExtent,
                        ),
                        tooltip: l10n.shareCardExportMenu,
                        onPressed: () => SharedAssetCardService.exportSettings(
                          context,
                          kind: 'filter',
                          name: filterDisplayName(l10n, filter),
                          settings: filter.toJson(),
                        ),
                        icon: const Icon(Icons.image_outlined, size: 17),
                      ),
                    ),
                ],
              ),
            );
            return locked
                ? PremiumLockWidget(feature: premium, child: child)
                : child;
          },
        ).clipListInk();
      },
    );
  }

  /// The edited filter's name, with the way back to the list, the button
  /// that folds the controls away and the close button.
  Widget _editHeader(
    AppLocalizations l10n,
    FilterService service,
    FilterDef current,
    bool collapsed, {
    bool withClose = true,
  }) {
    final headerConstraints = dockedControlConstraints(
      context,
      desktop: 36,
      touch: 44,
    );
    return Row(
      children: [
        // Dismiss the uncommitted preview; the gallery itself stays visible.
        IconButton(
          key: const ValueKey('filter-back-to-list'),
          icon: const Icon(Icons.arrow_back, size: 18),
          tooltip: l10n.filterBackToList,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: headerConstraints,
          onPressed: _cancelPreview,
        ),
        Expanded(
          child: Text(
            filterDisplayName(l10n, current),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: localizedHeadingStyle(
              context,
              const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.image_outlined, size: 18),
          tooltip: l10n.shareCardExportMenu,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: dockedControlConstraints(context),
          onPressed: () => SharedAssetCardService.exportSettings(
            context,
            kind: 'filter',
            name: filterDisplayName(l10n, current),
            settings: current.toJson(),
          ),
        ),
        if (!DockedPanelScope.of(context) && !_isInstantColorInvert(current))
          IconButton(
            key: const ValueKey('filter-collapse-button'),
            icon: Icon(
              collapsed ? Icons.expand_less : Icons.expand_more,
              size: 18,
            ),
            tooltip: collapsed
                ? l10n.filterPanelExpand
                : l10n.filterPanelCollapse,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: headerConstraints,
            onPressed: () => setState(() => _collapsed = !_collapsed),
          ),
        if (withClose) PanelCenterCloseBar(onClose: widget.onClose),
      ],
    );
  }

  /// The edited filter's controls, scrolling when they don't fit. When the
  /// canvas shows the preview there is no preview box here, except auto
  /// line art's control-point editor.
  /// Shown while the canvas has a selection: the filter keeps inside it,
  /// and the selection can be inverted here to change what was outside it.
  /// Why only some filters are listed while the selection itself is the
  /// target (see [filterAppliesToSelection]).
  Widget _selectionTargetNote(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Icon(Icons.highlight_alt, size: 14, color: AccentTextTheme.of(context)),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            l10n.filterSelectionTargetNote,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    ),
  );

  Widget _selectionScope(AppLocalizations l10n) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            Icon(
              Icons.highlight_alt,
              size: 14,
              color: AccentTextTheme.of(context),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                l10n.filterSelectionOnlyHint,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
      if (widget.onInvertSelection case final invert?)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const ValueKey('filterInvertSelection'),
            onPressed: _applying ? null : invert,
            icon: const SelectionInvertIcon(size: 18),
            label: Text(l10n.canvasInvertSelectionTooltip),
          ),
        ),
    ],
  );

  Widget _editControls(
    AppLocalizations l10n,
    FilterService service,
    FilterDef current,
  ) {
    // The preview is on the canvas, in the layer's place — auto line
    // art's control points included, edited there at canvas size. The
    // panel keeps only the controls. (With nowhere to show a canvas
    // preview, other filters keep a small one here; auto line art does
    // not, as its points belong on the canvas.)
    final showPreviewBox =
        widget.onCanvasPreviewChanged == null &&
        current.kind != FilterKind.autoLineart;
    const previewSide = 120.0;
    // One touch on the controls (a slider drag, a curve drag) is one step
    // for the filter's Undo.
    return Listener(
      onPointerDown: (e) => _editPointerDown(e.pointer),
      onPointerUp: (e) => _editPointerUp(e.pointer),
      onPointerCancel: (e) => _editPointerUp(e.pointer),
      // The app's scroll behaviour shows the scrollbar on the right; the
      // padding keeps the controls clear of it. 行（ノイズの種類・スイッチ）を
      // 押したときの色は設定の欄の中に限る（パネルの面へ描くと、半分隠れた
      // 行の色が見出しや下のボタンの段へはみ出す）。透明な面なので、何も無い
      // 所のタッチは下へ通る。
      child: SingleChildScrollView(
        hitTestBehavior: HitTestBehavior.deferToChild,
        padding: const EdgeInsets.only(right: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showPreviewBox) ...[
              Center(
                child: Container(
                  width: previewSide,
                  height: previewSide,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: FramePreviewBackground(
                    backgroundColor:
                        context
                            .read<ProjectService>()
                            .projects
                            .where((project) => project.id == widget.projectId)
                            .firstOrNull
                            ?.backgroundColor ??
                        0x00000000,
                    checkerSize: 8,
                    child: _previewImage == null
                        ? const Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: RawImage(
                              image: _previewImage,
                              fit: BoxFit.contain,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
            ],
            if (widget.selectionMask != null) _selectionScope(l10n),
            _buildControls(l10n, service, current),
          ],
        ),
      ).clipListInk(),
    );
  }

  Widget _settingsPresetButtons(
    AppLocalizations l10n,
    FilterService service,
    FilterDef current,
  ) {
    final save = TextButton(
      key: const ValueKey('filter-save-settings'),
      onPressed: _applying
          ? null
          : () => _saveSettingsPreset(l10n, service, current),
      // 語の途中（「この設定 / を / 保存する」）で折らない。
      child: wordsText(
        context,
        l10n.filterSaveSettings,
        textAlign: TextAlign.center,
        keepLastPhrase: true,
      ),
    );
    final load = TextButton(
      key: const ValueKey('filter-load-settings'),
      onPressed: _applying
          ? null
          : () => _showSavedSettings(l10n, service, current),
      child: wordsText(
        context,
        l10n.filterLoadSettings,
        textAlign: TextAlign.center,
        keepLastPhrase: true,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // 2つを半分ずつの幅に並べると名前の1語が入らない幅（長い言語・大きな
        // 文字）では、1つずつの行に分ける（仏語の文字2倍で「Enregistr / er」
        // 「Applique / r」と語の途中で折れた）。
        final half = constraints.maxWidth / 2;
        final widest = math.max(
          _widestLabelWord(context, l10n.filterSaveSettings),
          _widestLabelWord(context, l10n.filterLoadSettings),
        );
        // 文字のボタンの左右の余白（テーマの指定か、Material 3の既定と同じく
        // 文字の大きさで12→8→4px）。
        final padding =
            Theme.of(
              context,
            ).textButtonTheme.style?.padding?.resolve(const {}) ??
            ButtonStyleButton.scaledPadding(
              const EdgeInsets.symmetric(horizontal: 12),
              const EdgeInsets.symmetric(horizontal: 8),
              const EdgeInsets.symmetric(horizontal: 4),
              MediaQuery.textScalerOf(context).scale(14) / 14,
            );
        if (!constraints.maxWidth.isFinite ||
            widest + padding.horizontal <= half) {
          return Row(
            children: [
              Expanded(child: save),
              Expanded(child: load),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [save, load],
        );
      },
    );
  }

  /// 文字のボタンの名前[label]の、途中で折らない語のうちいちばん広い幅
  /// （空白で区切った語。日本語は[japaneseWordParts]、韓国語は空白の語）。
  double _widestLabelWord(BuildContext context, String label) {
    final style = DefaultTextStyle.of(context).style.merge(
      Theme.of(context).textButtonTheme.style?.textStyle?.resolve(const {}),
    );
    final cjk = RegExp(r'[\u3040-\u30FF\u3400-\u9FFF]');
    // 日本語は語（[japaneseWordParts]）、中国語は字、ほかは空白で区切った語。
    final words = showsJapanese(context)
        ? japaneseWordParts(label)
        : [
            for (final word in label.split(RegExp(r'\s+')))
              if (cjk.hasMatch(word)) ...word.characters else word,
          ];
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    );
    var widest = 0.0;
    for (final word in words) {
      if (word.isEmpty) continue;
      painter
        ..text = TextSpan(text: word, style: style)
        ..layout();
      widest = math.max(widest, painter.width);
    }
    painter.dispose();
    return widest;
  }

  Future<void> _saveSettingsPreset(
    AppLocalizations l10n,
    FilterService service,
    FilterDef current,
  ) => saveFilterPresetWithConfirm(context, service, current).then((_) {});

  Future<void> _showSavedSettings(
    AppLocalizations l10n,
    FilterService service,
    FilterDef current,
  ) async {
    final chosen = await showSavedFilterPresets(
      context,
      service,
      current.kind,
      where: (preset) {
        if (!_isInstantColorInvert(current)) return true;
        return preset.toneCurvePreset == ToneCurvePreset.invert &&
            preset.toneCurvePoints.isEmpty &&
            preset.toneCurveRedPoints.isEmpty &&
            preset.toneCurveGreenPoints.isEmpty &&
            preset.toneCurveBluePoints.isEmpty;
      },
    );
    if (!mounted || chosen == null || service.currentFilter?.id != current.id) {
      return;
    }
    _chooseFilter(service, chosen, reload: true);
  }

  /// Undo / Redo of the filter's settings, Apply, and auto line art's
  /// control-point modes.
  Widget _actionRow(
    AppLocalizations l10n,
    FilterService service,
    FilterDef current,
  ) {
    final bulk = widget.bulkFrameIndices;
    final compact = dockedControlConstraints(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_isInstantColorInvert(current)) ...[
          Row(
            children: [
              IconButton(
                key: const ValueKey('filter-undo-button'),
                constraints: compact,
                padding: EdgeInsets.zero,
                onPressed: service.canUndoFilterEdit
                    ? () {
                        service.undoFilterEdit();
                        _updatePreview();
                      }
                    : null,
                icon: const Icon(Icons.undo, size: 18),
                tooltip: l10n.commonUndo,
              ),
              IconButton(
                key: const ValueKey('filter-redo-button'),
                constraints: compact,
                padding: EdgeInsets.zero,
                onPressed: service.canRedoFilterEdit
                    ? () {
                        service.redoFilterEdit();
                        _updatePreview();
                      }
                    : null,
                icon: const Icon(Icons.redo, size: 18),
                tooltip: l10n.commonRedo,
              ),
              if (current.kind == FilterKind.autoLineart) ...[
                IconButton(
                  key: const ValueKey('auto-lineart-add-point-button'),
                  constraints: compact,
                  padding: EdgeInsets.zero,
                  onPressed: () => setState(
                    () => _autoLineartControlMode =
                        _autoLineartControlMode == AutoLineartControlMode.add
                        ? AutoLineartControlMode.move
                        : AutoLineartControlMode.add,
                  ),
                  icon: const Icon(Icons.add_circle_outline, size: 20),
                  tooltip: l10n.filterAutoLineartAddPointTooltip,
                  isSelected:
                      _autoLineartControlMode == AutoLineartControlMode.add,
                ),
                IconButton(
                  key: const ValueKey('auto-lineart-delete-point-button'),
                  constraints: compact,
                  padding: EdgeInsets.zero,
                  onPressed: () => setState(
                    () => _autoLineartControlMode =
                        _autoLineartControlMode == AutoLineartControlMode.delete
                        ? AutoLineartControlMode.move
                        : AutoLineartControlMode.delete,
                  ),
                  icon: const Icon(Icons.remove_circle_outline, size: 20),
                  tooltip: l10n.filterAutoLineartDeletePointTooltip,
                  isSelected:
                      _autoLineartControlMode == AutoLineartControlMode.delete,
                ),
                // Analysing the layer for a new rough width: the lines
                // on the canvas are the previous ones until it is done.
                ValueListenableBuilder<int>(
                  valueListenable: _lineartAnalysesWaiting,
                  builder: (context, waiting, _) => waiting == 0
                      ? const SizedBox.shrink()
                      : const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: SizedBox(
                            key: ValueKey('auto-lineart-analysing'),
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
        ],
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('filter-cancel-button'),
                onPressed: _applying ? null : _cancelPreview,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(l10n.commonCancel),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('filter-apply-button'),
                onPressed:
                    widget.layerId == null ||
                        _applying ||
                        _currentFilterNotForTarget(current)
                    ? null
                    : _applyFilter,
                icon: _applying
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      )
                    : const Icon(Icons.check, size: 16),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    bulk != null
                        ? l10n.filterApplyBulkButton(bulk.length)
                        : l10n.filterApplyButton,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// While a filter is being edited the panel has no background and floats
  /// over the canvas, like the canvas toolbar: give its text and icons the
  /// toolbar's outline so they read over any picture.
  Widget _outlinedOverCanvas(
    BuildContext context, {
    required bool enabled,
    required Widget child,
  }) {
    if (!enabled) return child;
    final shadows = CanvasIconButton.outlineShadows(
      context.watch<ThemeService>().current.menuBgColor,
    );
    return DefaultTextStyle.merge(
      style: TextStyle(shadows: shadows),
      child: IconTheme.merge(
        data: IconThemeData(shadows: shadows),
        child: child,
      ),
    );
  }

  Widget _buildControls(
    AppLocalizations l10n,
    FilterService service,
    FilterDef current,
  ) {
    if (_isPrism(current)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.filterPrismDescription,
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 6),
          _integerStepperSlider(
            l10n.filterPrismBlurAmount,
            current.prismBlurPx.round(),
            PrismFilterEngine.minBlurPx.toInt(),
            PrismFilterEngine.maxBlurPx.toInt(),
            (value) => service.updateFilterParams(
              current.id,
              prismBlurPx: value.toDouble(),
            ),
            suffix: 'px',
          ),
          _integerStepperSlider(
            l10n.filterPrismColorDirection,
            PrismFilterEngine.normalizeDirectionDegrees(
                  current.prismDirectionDegrees,
                ).round() %
                360,
            0,
            359,
            (value) => service.updateFilterParams(
              current.id,
              prismDirectionDegrees: value.toDouble(),
            ),
            suffix: '°',
            wrap: true,
          ),
        ],
      );
    }

    if (current.kind == FilterKind.noise) {
      return Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(l10n.filterNoiseStyle, style: _overCanvasTextStyle()),
          ),
          for (final style in NoiseStyle.values)
            InkWell(
              key: ValueKey('noise-style-option-${style.name}'),
              borderRadius: BorderRadius.circular(6),
              onTap: () {
                service.selectNoiseStyle(current.id, style);
                _updatePreview();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                child: Row(
                  children: [
                    Icon(
                      style == current.noiseStyle
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 18,
                      color: style == current.noiseStyle
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(switch (style) {
                        NoiseStyle.filmGrain => l10n.filterNameNoise,
                        NoiseStyle.color => l10n.filterNoiseColor,
                        NoiseStyle.vhs => l10n.filterNameVhsNoise,
                      }, style: _overCanvasTextStyle()),
                    ),
                  ],
                ),
              ),
            ),
          _paramSlider(
            l10n.filterNoiseStrength,
            current.strength,
            0,
            100,
            (v) => service.updateFilterParams(current.id, strength: v),
          ),
          if (_isVhs(current)) ...[
            _paramSlider(
              l10n.filterVhsScanlineStrength,
              current.caSaturation,
              0,
              100,
              (v) => service.updateFilterParams(current.id, caSaturation: v),
            ),
            _paramSlider(
              l10n.filterVhsColorBleed,
              current.caBrightness,
              0,
              100,
              (v) => service.updateFilterParams(current.id, caBrightness: v),
            ),
            _paramSlider(
              l10n.filterVhsTracking,
              current.caContrast,
              0,
              100,
              (v) => service.updateFilterParams(current.id, caContrast: v),
            ),
          ],
          _integerStepperSlider(
            l10n.filterNoiseSeed,
            current.noiseSeed,
            0,
            65535,
            (v) => service.updateFilterParams(current.id, noiseSeed: v),
          ),
        ],
      );
    }

    switch (current.kind) {
      case FilterKind.sphereShading:
        return _sphereShadingControls(l10n, service, current);
      case FilterKind.gaussianBlur:
      case FilterKind.lensBlur:
      case FilterKind.prism:
        return _paramSlider(
          l10n.filterStrengthBlurRadius,
          current.strength,
          1,
          60,
          (v) => service.updateFilterParams(current.id, strength: v),
        );
      case FilterKind.mosaic:
        return _paramSlider(
          l10n.filterPixelateBlockSize,
          current.strength,
          1,
          kPixelArtMaxBlockSize.toDouble(),
          (v) => service.updateFilterParams(current.id, strength: v),
        );
      case FilterKind.pixelate:
        // The block size and the dot counts are two views of one size (the
        // filter's strength): setting either moves the other, and the counts
        // are always the dots the result really has on this canvas.
        final canvas = context.read<ProjectService>().tileManagerOf(
          widget.projectId,
        );
        final canvasW = canvas.canvasWidth, canvasH = canvas.canvasHeight;
        final cell = current.pixelArtCellSize(canvasW, canvasH);
        int dotsAlong(int side, double size) =>
            PixelArtEngine.cellEdges(side, size).length - 1;
        final wide = dotsAlong(canvasW, cell);
        final high = dotsAlong(canvasH, cell);
        void setDots(int count, {required bool vertical}) {
          final side = vertical ? canvasH : canvasW;
          service.updateFilterParams(
            current.id,
            strength: side / count.clamp(1, side),
          );
        }

        return Column(
          children: [
            SegmentedButton<bool>(
              key: const ValueKey('pixel-art-size-mode'),
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(l10n.filterPixelateModeBlock),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(l10n.filterPixelateModeDots),
                ),
              ],
              selected: {current.pixelArtByDots},
              showSelectedIcon: false,
              onSelectionChanged: (v) {
                service.updateFilterParams(current.id, pixelArtByDots: v.first);
                _updatePreview();
              },
            ),
            const SizedBox(height: 6),
            if (current.pixelArtByDots) ...[
              // Dots across and down, from 1 to the canvas's own size. Both
              // set the same square dot, so moving one moves the other and
              // the picture keeps its proportions.
              _integerStepperSlider(
                l10n.filterPixelateDotsWide,
                wide,
                1,
                canvasW,
                (n) => setDots(n, vertical: false),
                key: const ValueKey('pixel-art-dots-wide'),
              ),
              _integerStepperSlider(
                l10n.filterPixelateDotsHigh,
                high,
                1,
                canvasH,
                (n) => setDots(n, vertical: true),
                key: const ValueKey('pixel-art-dots-high'),
              ),
            ] else ...[
              _paramSlider(
                l10n.filterPixelateBlockSize,
                cell,
                1,
                kPixelArtMaxBlockSize.toDouble(),
                (v) => service.updateFilterParams(
                  current.id,
                  strength: v.roundToDouble(),
                ),
                shownValue: cell,
              ),
              Text(
                l10n.filterPixelateDotsSummary(wide, high),
                key: const ValueKey('pixel-art-dots-summary'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 6),
            PixelColorModeSelector(
              decoration: _overCanvasDecoration(),
              style: _overCanvasTextStyle(),
              mode: current.pixelColorMode,
              colorLevels: current.colorLevels,
              explicitColors: current.pixelExplicitColors,
              onModeChanged: (v) {
                service.updateFilterParams(current.id, pixelColorMode: v);
                _updatePreview();
              },
              onColorLevelsChanged: (v) {
                service.updateFilterParams(current.id, colorLevels: v);
                _updatePreview();
              },
              onExplicitColorsChanged: (v) {
                service.updateFilterParams(current.id, pixelExplicitColors: v);
                _updatePreview();
              },
            ),
            // Dithering only matters once the colours are limited.
            if (current.pixelColorMode != PixelColorMode.none)
              SwitchListTile.adaptive(
                key: const ValueKey('pixel-art-dither-toggle'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  l10n.filterPixelateDither,
                  style: const TextStyle(fontSize: 13),
                ),
                subtitle: Text(
                  l10n.filterPixelateDitherHint,
                  style: const TextStyle(fontSize: 12),
                ),
                value: current.pixelDither,
                onChanged: (v) {
                  service.updateFilterParams(current.id, pixelDither: v);
                  _updatePreview();
                },
              ),
          ],
        );
      case FilterKind.auroraHologram:
        return Column(
          children: [
            _paramSlider(
              l10n.filterAuroraHologramStrength,
              current.strength,
              0,
              100,
              (v) => service.updateFilterParams(current.id, strength: v),
            ),
            _paramSlider(
              l10n.filterAuroraHologramBrightness,
              current.hologramBrightness,
              -100,
              100,
              (v) =>
                  service.updateFilterParams(current.id, hologramBrightness: v),
            ),
            _paramSlider(
              l10n.filterAuroraHologramSaturation,
              current.hologramSaturation,
              -100,
              100,
              (v) =>
                  service.updateFilterParams(current.id, hologramSaturation: v),
            ),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: AuroraHologramPreset.values
                  .map(
                    (preset) => ChoiceChip(
                      label: Text(
                        _auroraPresetLabel(l10n, preset),
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: current.hologramPreset == preset,
                      onSelected: (selected) {
                        if (!selected) return;
                        service.updateFilterParams(
                          current.id,
                          hologramPreset: preset,
                        );
                        _updatePreview();
                      },
                    ),
                  )
                  .toList(),
            ),
            SwitchListTile(
              key: const ValueKey('hologram-auto-relief'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.filterHologramAutoRelief,
                style: const TextStyle(fontSize: 13),
              ),
              subtitle: Text(
                l10n.filterHologramAutoReliefHint,
                style: const TextStyle(fontSize: 12),
              ),
              value: current.hologramAutoRelief,
              onChanged: (v) {
                service.updateFilterParams(current.id, hologramAutoRelief: v);
                _updatePreview();
              },
            ),
            SwitchListTile(
              key: const ValueKey('hologram-keep-lines'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.filterHologramKeepLines,
                style: const TextStyle(fontSize: 13),
              ),
              subtitle: Text(
                l10n.filterHologramKeepLinesHint,
                style: const TextStyle(fontSize: 12),
              ),
              value: current.hologramKeepLines,
              onChanged: (v) {
                service.updateFilterParams(current.id, hologramKeepLines: v);
                _updatePreview();
              },
            ),
          ],
        );
      case FilterKind.animeStyle:
        return Column(
          children: [
            _paramSlider(
              l10n.filterColorLevels,
              current.colorLevels.toDouble(),
              2,
              32,
              (v) => service.updateFilterParams(
                current.id,
                colorLevels: v.round(),
              ),
            ),
            _paramSlider(
              l10n.filterEdgeStrength,
              current.edgeStrength,
              0,
              1,
              (v) => service.updateFilterParams(current.id, edgeStrength: v),
              decimals: 2,
            ),
            _paramSlider(
              l10n.filterAnimeBorderWidth,
              current.animeBorderWidth,
              0,
              10,
              (v) => service.updateFilterParams(
                current.id,
                animeBorderWidth: (v * 10).roundToDouble() / 10,
              ),
              decimals: 1,
            ),
            _paramSlider(
              l10n.filterAnimeBorderThreshold,
              current.animeBorderThreshold,
              1,
              100,
              (v) => service.updateFilterParams(
                current.id,
                animeBorderThreshold: v.roundToDouble(),
              ),
            ),
            _hint(l10n.filterAnimeBorderHint),
          ],
        );
      case FilterKind.outline:
        return Column(
          children: [
            _colorControl(
              l10n.filterOutlineColor,
              current.outlineColor,
              (c) => service.updateFilterParams(current.id, outlineColor: c),
              eyedropperTarget: FilterColorEyedropperTarget.outline,
            ),
            _paramSlider(
              l10n.filterOutlineWidth,
              current.outlineWidth,
              1,
              60,
              (v) => service.updateFilterParams(current.id, outlineWidth: v),
            ),
            _paramSlider(
              l10n.filterOutlineErosion,
              current.outlineErosion,
              0,
              100,
              (v) => service.updateFilterParams(current.id, outlineErosion: v),
            ),
          ],
        );
      case FilterKind.autoLineart:
        return Column(
          children: [
            _integerStepperSlider(
              l10n.filterAutoLineartRoughWidth,
              current.autoLineartRoughWidth.round(),
              2,
              80,
              (v) {
                service.updateFilterParams(
                  current.id,
                  autoLineartRoughWidth: v.toDouble(),
                );
                _updatePreview();
              },
              suffix: 'px',
            ),
            _colorControl(
              l10n.autofillPartLineColorLabel,
              current.autoLineartColor,
              (c) =>
                  service.updateFilterParams(current.id, autoLineartColor: c),
            ),
            _integerStepperSlider(
              l10n.filterAutoLineartOutputWidth,
              current.autoLineartOutputWidth.round(),
              1,
              30,
              (v) {
                service.updateFilterParams(
                  current.id,
                  autoLineartOutputWidth: v.toDouble(),
                );
                _updatePreview();
              },
              suffix: 'px',
            ),
            SwitchListTile.adaptive(
              key: const ValueKey('auto-lineart-taper-toggle'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.filterAutoLineartTaper,
                style: const TextStyle(fontSize: 13),
              ),
              value: current.autoLineartTaper,
              onChanged: (v) {
                service.updateFilterParams(current.id, autoLineartTaper: v);
                _updatePreview();
              },
            ),
            if (current.autoLineartTaper)
              _integerStepperSlider(
                l10n.filterAutoLineartTaperLength,
                current.autoLineartTaperLength.round(),
                0,
                100,
                (v) {
                  service.updateFilterParams(
                    current.id,
                    autoLineartTaperLength: v.toDouble(),
                  );
                  _updatePreview();
                },
                suffix: 'px',
              ),
            _integerStepperSlider(
              l10n.filterAutoLineartSmoothing,
              current.autoLineartSmoothing.round().clamp(0, 10),
              0,
              10,
              (v) {
                service.updateFilterParams(
                  current.id,
                  autoLineartSmoothing: v.toDouble(),
                );
                _updatePreview();
              },
            ),
          ],
        );
      case FilterKind.inkPool:
        return Column(
          children: [
            _colorControl(
              l10n.filterInkPoolColor,
              current.inkPoolColor,
              (c) => service.updateFilterParams(current.id, inkPoolColor: c),
              eyedropperTarget: FilterColorEyedropperTarget.inkPool,
            ),
            _integerStepperSlider(
              l10n.filterInkPoolRange,
              current.inkPoolRange.round(),
              1,
              80,
              (v) => service.updateFilterParams(
                current.id,
                inkPoolRange: v.toDouble(),
              ),
              suffix: 'px',
            ),
            _integerStepperSlider(
              l10n.filterInkPoolCenterWidth,
              current.inkPoolCenterWidth.round(),
              1,
              60,
              (v) => service.updateFilterParams(
                current.id,
                inkPoolCenterWidth: v.toDouble(),
              ),
              suffix: 'px',
            ),
            _integerStepperSlider(
              l10n.filterInkPoolMaxAngle,
              current.inkPoolMaxAngle.round(),
              0,
              180,
              (v) => service.updateFilterParams(
                current.id,
                inkPoolMaxAngle: v.toDouble(),
              ),
              suffix: '°',
            ),
            _hint(l10n.filterInkPoolMaxAngleHint),
          ],
        );
      case FilterKind.toneCurve:
        return Column(
          children: [
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: ToneCurvePreset.values
                  .map(
                    (preset) => ChoiceChip(
                      label: Text(
                        _toneCurveLabel(l10n, preset),
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected:
                          current.toneCurvePoints.isEmpty &&
                          current.toneCurvePreset == preset,
                      onSelected: (selected) {
                        if (!selected) return;
                        service.updateFilterParams(
                          current.id,
                          toneCurvePreset: preset,
                          toneCurvePoints: const [],
                        );
                        _updatePreview();
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<int>(
                    key: const ValueKey('tone-curve-channel-selector'),
                    segments: const [
                      ButtonSegment(value: 0, label: Text('RGB')),
                      ButtonSegment(value: 1, label: Text('R')),
                      ButtonSegment(value: 2, label: Text('G')),
                      ButtonSegment(value: 3, label: Text('B')),
                    ],
                    selected: {_toneCurveChannel},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() {
                      _toneCurveChannel = v.first;
                      _toneCurveSelectedPoint = null;
                    }),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: const ValueKey('tone-curve-reset-channel-button'),
                  icon: const Icon(Icons.restart_alt),
                  tooltip: l10n.filterToneCurveResetChannel,
                  onPressed: () {
                    service.updateFilterParams(
                      current.id,
                      toneCurvePoints: _toneCurveChannel == 0
                          ? const <double>[]
                          : null,
                      toneCurveRedPoints: _toneCurveChannel == 1
                          ? const <double>[]
                          : null,
                      toneCurveGreenPoints: _toneCurveChannel == 2
                          ? const <double>[]
                          : null,
                      toneCurveBluePoints: _toneCurveChannel == 3
                          ? const <double>[]
                          : null,
                    );
                    setState(() => _toneCurveSelectedPoint = null);
                    _updatePreview();
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            _ToneCurveEditor(
              key: ValueKey('tone-curve-editor-$_toneCurveChannel'),
              points: (() {
                final stored = switch (_toneCurveChannel) {
                  1 => current.toneCurveRedPoints,
                  2 => current.toneCurveGreenPoints,
                  3 => current.toneCurveBluePoints,
                  _ => current.toneCurvePoints,
                };
                if (stored.isEmpty) {
                  return _toneCurveChannel == 0
                      ? toneCurvePoints(
                          current.toneCurvePreset,
                        ).map((p) => Offset(p.dx, p.dy)).toList()
                      : const [Offset(0, 0), Offset(1, 1)];
                }
                return [
                  for (var i = 0; i + 1 < stored.length; i += 2)
                    Offset(stored[i], stored[i + 1]),
                ];
              })(),
              sourceRgba: _previewBase,
              histogramChannel: _toneCurveChannel,
              onSelectedPoint: (point) =>
                  setState(() => _toneCurveSelectedPoint = point),
              onChanged: (points) {
                final values = [
                  for (final p in points) ...[p.dx, p.dy],
                ];
                service.updateFilterParams(
                  current.id,
                  toneCurvePoints: _toneCurveChannel == 0 ? values : null,
                  toneCurveRedPoints: _toneCurveChannel == 1 ? values : null,
                  toneCurveGreenPoints: _toneCurveChannel == 2 ? values : null,
                  toneCurveBluePoints: _toneCurveChannel == 3 ? values : null,
                );
                _updatePreview();
              },
            ),
            if (_toneCurveSelectedPoint != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'x ${_toneCurveSelectedPoint!.dx.toStringAsFixed(2)} · '
                  'y ${_toneCurveSelectedPoint!.dy.toStringAsFixed(2)}',
                  key: const ValueKey('tone-curve-selected-point'),
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            _hint(l10n.filterToneCurveHint),
          ],
        );
      case FilterKind.levels:
        final channelValues = switch (_levelsChannel) {
          1 => current.levelsRed,
          2 => current.levelsGreen,
          3 => current.levelsBlue,
          _ => const <double>[],
        };
        // A channel's own levels apply on top of the RGB ones, so an
        // untouched channel starts at the defaults (no change).
        final values = channelValues.length >= 5
            ? channelValues
            : _levelsChannel == 0
            ? <double>[
                current.inputBlack.toDouble(),
                current.inputWhite.toDouble(),
                current.inputGamma,
                current.outputBlack.toDouble(),
                current.outputWhite.toDouble(),
              ]
            : const <double>[0, 255, 1, 0, 255];
        void updateLevel(int index, double rawValue) {
          // The input black stays below the input white.
          final value = switch (index) {
            0 => math.min(rawValue, values[1] - 1),
            1 => math.max(rawValue, values[0] + 1),
            _ => rawValue,
          };
          if (_levelsChannel == 0) {
            if (index == 0) {
              service.updateFilterParams(current.id, inputBlack: value.round());
            } else if (index == 1) {
              service.updateFilterParams(current.id, inputWhite: value.round());
            } else if (index == 2) {
              service.updateFilterParams(current.id, inputGamma: value);
            } else if (index == 3) {
              service.updateFilterParams(
                current.id,
                outputBlack: value.round(),
              );
            } else {
              service.updateFilterParams(
                current.id,
                outputWhite: value.round(),
              );
            }
          } else {
            final next = [...values]..[index] = value;
            service.updateFilterParams(
              current.id,
              levelsRed: _levelsChannel == 1 ? next : null,
              levelsGreen: _levelsChannel == 2 ? next : null,
              levelsBlue: _levelsChannel == 3 ? next : null,
            );
          }
        }
        return Column(
          children: [
            SegmentedButton<int>(
              key: const ValueKey('levels-channel-selector'),
              segments: const [
                ButtonSegment(value: 0, label: Text('RGB')),
                ButtonSegment(value: 1, label: Text('R')),
                ButtonSegment(value: 2, label: Text('G')),
                ButtonSegment(value: 3, label: Text('B')),
              ],
              selected: {_levelsChannel},
              showSelectedIcon: false,
              onSelectionChanged: (v) =>
                  setState(() => _levelsChannel = v.first),
            ),
            const SizedBox(height: 8),
            _paramSlider(
              l10n.filterLevelsInputBlack,
              values[0],
              0,
              255,
              (v) => updateLevel(0, v),
            ),
            _paramSlider(
              l10n.filterLevelsInputWhite,
              values[1],
              0,
              255,
              (v) => updateLevel(1, v),
            ),
            // The gamma is a fraction (1.40): shown, stepped and typed with
            // its decimals.
            _paramSlider(
              l10n.filterLevelsGamma,
              values[2],
              0.1,
              10.0,
              (v) => updateLevel(2, v),
              decimals: 2,
            ),
            _paramSlider(
              l10n.filterLevelsOutputBlack,
              values[3],
              0,
              255,
              (v) => updateLevel(3, v),
            ),
            _paramSlider(
              l10n.filterLevelsOutputWhite,
              values[4],
              0,
              255,
              (v) => updateLevel(4, v),
            ),
            _hint(l10n.filterLevelsHint),
          ],
        );
      case FilterKind.sharpen:
        return _paramSlider(
          l10n.filterSharpenStrength,
          current.strength,
          0,
          100,
          (v) => service.updateFilterParams(current.id, strength: v),
        );
      case FilterKind.unsharpMask:
        return Column(
          children: [
            _paramSlider(
              l10n.filterStrengthBlurRadius,
              current.strength,
              1,
              20,
              (v) => service.updateFilterParams(current.id, strength: v),
            ),
            _paramSlider(
              l10n.filterUnsharpAmount,
              current.edgeStrength,
              0,
              3,
              (v) => service.updateFilterParams(current.id, edgeStrength: v),
              decimals: 2,
            ),
          ],
        );
      case FilterKind.watercolorBorder:
        return Column(
          children: [
            _hint(l10n.filterWatercolorBorderHint),
            _paramSlider(
              l10n.filterWatercolorBorderRange,
              current.watercolorBorderRange,
              1,
              50,
              (v) => service.updateFilterParams(
                current.id,
                watercolorBorderRange: v.roundToDouble(),
              ),
            ),
            _paramSlider(
              l10n.filterWatercolorBorderDarken,
              current.watercolorBorderDarken,
              0,
              100,
              (v) => service.updateFilterParams(
                current.id,
                watercolorBorderDarken: v,
              ),
            ),
            _paramSlider(
              l10n.filterWatercolorBorderBlur,
              current.watercolorBorderBlur,
              0,
              20,
              (v) => service.updateFilterParams(
                current.id,
                watercolorBorderBlur: v.roundToDouble(),
              ),
            ),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.filterWatercolorBorderColorEdges,
                style: const TextStyle(fontSize: 13),
              ),
              value: current.watercolorBorderColorEdges,
              onChanged: (v) {
                service.updateFilterParams(
                  current.id,
                  watercolorBorderColorEdges: v,
                );
                _updatePreview();
              },
            ),
          ],
        );
      case FilterKind.vignette:
        return Column(
          children: [
            _colorControl(
              l10n.filterVignetteColor,
              current.vignetteColor,
              (c) => service.updateFilterParams(current.id, vignetteColor: c),
            ),
            _paramSlider(
              l10n.filterVignetteRange,
              current.vignetteRange,
              0,
              100,
              (v) => service.updateFilterParams(current.id, vignetteRange: v),
            ),
            _paramSlider(
              l10n.filterVignetteDensity,
              current.strength,
              0,
              100,
              (v) => service.updateFilterParams(current.id, strength: v),
            ),
            _hint(l10n.filterVignetteHint),
          ],
        );
      case FilterKind.noise:
        return _paramSlider(
          l10n.filterNoiseStrength,
          current.strength,
          0,
          100,
          (v) => service.updateFilterParams(current.id, strength: v),
        );
      case FilterKind.retroAnime:
        return _paramSlider(
          l10n.filterRetroStrength,
          current.strength,
          0,
          100,
          (v) => service.updateFilterParams(current.id, strength: v),
        );
      case FilterKind.crt:
        return Column(
          children: [
            _paramSlider(
              l10n.filterCrtScreenStrength,
              current.strength,
              0,
              100,
              (v) => service.updateFilterParams(current.id, strength: v),
            ),
            _paramSlider(
              l10n.filterCrtAberration,
              current.crtAberration,
              0,
              100,
              (v) => service.updateFilterParams(current.id, crtAberration: v),
            ),
            _paramSlider(
              l10n.filterCrtBleed,
              current.crtBleed,
              0,
              100,
              (v) => service.updateFilterParams(current.id, crtBleed: v),
            ),
          ],
        );
      case FilterKind.monitor:
        return Column(
          children: [
            _hint(l10n.filterMonitorHint),
            _paramSlider(
              l10n.filterMonitorSize,
              current.monitorSize,
              0,
              100,
              (v) => service.updateFilterParams(current.id, monitorSize: v),
            ),
            _paramSlider(
              l10n.filterMonitorDistance,
              current.monitorDistance,
              0,
              100,
              (v) => service.updateFilterParams(current.id, monitorDistance: v),
            ),
            _paramSlider(
              l10n.filterMonitorGlow,
              current.monitorGlow,
              0,
              100,
              (v) => service.updateFilterParams(current.id, monitorGlow: v),
            ),
            _paramSlider(
              l10n.filterMonitorVignette,
              current.monitorVignette,
              0,
              100,
              (v) => service.updateFilterParams(current.id, monitorVignette: v),
            ),
          ],
        );
      case FilterKind.colorAdjust:
        return Column(
          children: [
            _paramSlider(
              l10n.filterColorAdjustSaturationLabel,
              current.caSaturation,
              -100,
              100,
              (v) => service.updateFilterParams(current.id, caSaturation: v),
            ),
            _paramSlider(
              l10n.filterColorAdjustBrightnessLabel,
              current.caBrightness,
              -100,
              100,
              (v) => service.updateFilterParams(current.id, caBrightness: v),
            ),
            _paramSlider(
              l10n.filterColorAdjustContrastLabel,
              current.caContrast,
              -100,
              100,
              (v) => service.updateFilterParams(current.id, caContrast: v),
            ),
            _paramSlider(
              l10n.filterColorAdjustValueLabel,
              current.caValue,
              -100,
              100,
              (v) => service.updateFilterParams(current.id, caValue: v),
            ),
          ],
        );
      case FilterKind.value:
        return Column(
          children: [
            _paramSlider(
              l10n.filterValueTargetLuminance,
              current.valueFilterLuminance,
              0,
              255,
              (value) => service.updateFilterParams(
                current.id,
                valueFilterLuminance: value,
              ),
            ),
            _paramSlider(
              l10n.filterValueAmount,
              current.strength,
              0,
              100,
              (value) =>
                  service.updateFilterParams(current.id, strength: value),
            ),
            _paramSlider(
              l10n.filterColorAdjustSaturationLabel,
              current.valueFilterSaturation,
              -100,
              100,
              (value) => service.updateFilterParams(
                current.id,
                valueFilterSaturation: value,
              ),
            ),
            _hint(l10n.filterValueDescription),
          ],
        );
      case FilterKind.threshold:
        return _paramSlider(
          l10n.filterThresholdLabel,
          current.thresholdValue,
          0,
          255,
          (v) => service.updateFilterParams(current.id, thresholdValue: v),
        );
      case FilterKind.fisheye:
        return Column(
          children: [
            // Above 0 the middle bulges (a fisheye), below 0 it pinches.
            _paramSlider(
              l10n.filterFisheyeStrength,
              current.strength,
              -100,
              100,
              (v) => service.updateFilterParams(current.id, strength: v),
            ),
            _paramSlider(
              l10n.filterFisheyeRadius,
              current.fisheyeRadius,
              1,
              100,
              (v) => service.updateFilterParams(current.id, fisheyeRadius: v),
            ),
            // Moves the centre from the middle by a percentage of the
            // canvas: ±50 reaches the edges.
            _paramSlider(
              l10n.filterCenterX,
              current.fisheyeCenterX,
              -50,
              50,
              (v) => service.updateFilterParams(current.id, fisheyeCenterX: v),
            ),
            _paramSlider(
              l10n.filterCenterY,
              current.fisheyeCenterY,
              -50,
              50,
              (v) => service.updateFilterParams(current.id, fisheyeCenterY: v),
            ),
            _hint(l10n.filterFisheyeCanvasHint),
          ],
        );
      case FilterKind.chromaticAberration:
        return Column(
          children: [
            _paramSlider(
              l10n.filterChromaticAberrationStrength,
              current.strength,
              0,
              30,
              (v) => service.updateFilterParams(current.id, strength: v),
            ),
            // How much of the shift goes sideways (X, Y) and radially (Z).
            _paramSlider(
              l10n.filterAxisX,
              current.chromaticShiftX,
              -100,
              100,
              (v) => service.updateFilterParams(current.id, chromaticShiftX: v),
            ),
            _paramSlider(
              l10n.filterAxisY,
              current.chromaticShiftY,
              -100,
              100,
              (v) => service.updateFilterParams(current.id, chromaticShiftY: v),
            ),
            _paramSlider(
              l10n.filterAxisZ,
              current.chromaticShiftZ,
              -100,
              100,
              (v) => service.updateFilterParams(current.id, chromaticShiftZ: v),
            ),
          ],
        );
      case FilterKind.lensDistortion:
        return Column(
          children: [
            _lensMaskControls(l10n),
            if (widget.lensMask?.isEmpty ?? _previewMask == null)
              IconNotice(
                l10n.filterLensDistortionNoMaskHint,
                icon: Icons.info_outline,
                fontSize: 12,
              ),
            _paramSlider(
              l10n.filterLensDistortionStrength,
              current.strength,
              -100,
              100,
              (v) => service.updateFilterParams(current.id, strength: v),
            ),
            _paramSlider(
              l10n.filterLensDistortionOffsetX,
              current.lensCenterOffsetX,
              -100,
              100,
              (v) =>
                  service.updateFilterParams(current.id, lensCenterOffsetX: v),
            ),
            _paramSlider(
              l10n.filterLensDistortionOffsetY,
              current.lensCenterOffsetY,
              -100,
              100,
              (v) =>
                  service.updateFilterParams(current.id, lensCenterOffsetY: v),
            ),
          ],
        );
      case FilterKind.backgroundBlend:
        return Column(
          children: [
            _paramSlider(
              l10n.filterBackgroundBlendDirection,
              current.bgBlendDirection,
              0,
              360,
              (v) =>
                  service.updateFilterParams(current.id, bgBlendDirection: v),
            ),
            _paramSlider(
              l10n.filterBackgroundBlendLength,
              current.bgBlendLength,
              1,
              80,
              (v) => service.updateFilterParams(current.id, bgBlendLength: v),
            ),
            _paramSlider(
              l10n.filterBackgroundBlendBlur,
              current.bgBlendBlur,
              0,
              40,
              (v) => service.updateFilterParams(current.id, bgBlendBlur: v),
            ),
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.filterBgBlendAutoLight,
                style: const TextStyle(fontSize: 13),
              ),
              value: current.bgBlendAutoLight,
              onChanged: (v) {
                service.updateFilterParams(current.id, bgBlendAutoLight: v);
                _updatePreview();
              },
            ),
            _paramSlider(
              l10n.filterBgBlendStrength,
              current.bgBlendStrength,
              0,
              100,
              (v) => service.updateFilterParams(current.id, bgBlendStrength: v),
            ),
            _paramSlider(
              l10n.filterBgBlendLightStrength,
              current.bgBlendLightStrength,
              0,
              100,
              (v) => service.updateFilterParams(
                current.id,
                bgBlendLightStrength: v,
              ),
            ),
            _paramSlider(
              l10n.filterBgBlendShadowStrength,
              current.bgBlendShadowStrength,
              0,
              100,
              (v) => service.updateFilterParams(
                current.id,
                bgBlendShadowStrength: v,
              ),
            ),
            _paramSlider(
              l10n.filterBgBlendAmbient,
              current.bgBlendAmbientStrength,
              0,
              100,
              (v) => service.updateFilterParams(
                current.id,
                bgBlendAmbientStrength: v,
              ),
            ),
            _paramSlider(
              l10n.filterBgBlendToneMatch,
              current.bgBlendToneMatch,
              0,
              100,
              (v) =>
                  service.updateFilterParams(current.id, bgBlendToneMatch: v),
            ),
            _paramSlider(
              l10n.filterBgBlendBounce,
              current.bgBlendReflectionStrength,
              0,
              100,
              (v) => service.updateFilterParams(
                current.id,
                bgBlendReflectionStrength: v,
              ),
            ),
            _paramSlider(
              l10n.filterBgBlendColorSpill,
              current.bgBlendColorBleed,
              0,
              100,
              (v) =>
                  service.updateFilterParams(current.id, bgBlendColorBleed: v),
            ),
            _paramSlider(
              l10n.filterBgBlendSoftness,
              current.bgBlendSoftness,
              0,
              100,
              (v) => service.updateFilterParams(current.id, bgBlendSoftness: v),
            ),
            _paramSlider(
              l10n.filterBgBlendSecondary,
              current.bgBlendSecondaryStrength,
              0,
              100,
              (v) => service.updateFilterParams(
                current.id,
                bgBlendSecondaryStrength: v,
              ),
            ),
            _paramSlider(
              l10n.filterBgBlendMaterialProtection,
              current.bgBlendMaterialProtection,
              0,
              100,
              (v) => service.updateFilterParams(
                current.id,
                bgBlendMaterialProtection: v,
              ),
            ),
            _paramSlider(
              l10n.filterBgBlendSamplingBand,
              current.bgBlendSamplingBand,
              4,
              120,
              (v) => service.updateFilterParams(
                current.id,
                bgBlendSamplingBand: v,
              ),
            ),
          ],
        );
    }
  }

  /// A dropdown over the canvas: no filled box behind it (the panel is
  /// see-through while a filter is edited), only a line under it.
  InputDecoration _overCanvasDecoration({String? label}) {
    final line = UnderlineInputBorder(
      borderSide: BorderSide(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
      ),
    );
    return InputDecoration(
      labelText: label,
      isDense: true,
      filled: false,
      border: line,
      enabledBorder: line,
      labelStyle: _overCanvasTextStyle(),
      floatingLabelStyle: _overCanvasTextStyle(),
    );
  }

  /// The panel's text over the canvas: outlined in the menu colour, as
  /// [_outlinedOverCanvas] gives the rest of the editing controls.
  TextStyle _overCanvasTextStyle() =>
      Theme.of(context).textTheme.bodyMedium!.copyWith(
        fontSize: 12,
        shadows: CanvasIconButton.outlineShadows(
          context.read<ThemeService>().current.menuBgColor,
        ),
      );

  /// A short note under a filter's controls.
  /// The glasses filter's lens area: the tool a touch on the canvas uses
  /// (pen, eraser, or the bucket, which adds the region tapped as the magic
  /// wand would select it), the pen's size, and clearing it. Each stroke,
  /// fill or clear is one step of the filter's Undo.
  Widget _lensMaskControls(AppLocalizations l10n) {
    final mask = widget.lensMask;
    if (mask == null) return const SizedBox.shrink();
    final tool = mask.tool;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.filterLensMaskTitle,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: SegmentedButton<FilterLensMaskTool>(
                  key: const ValueKey('lens-mask-tool'),
                  segments: [
                    ButtonSegment(
                      value: FilterLensMaskTool.pen,
                      icon: const Icon(Icons.brush, size: 16),
                      label: Text(l10n.filterLensMaskPen),
                    ),
                    ButtonSegment(
                      value: FilterLensMaskTool.eraser,
                      icon: const Icon(Icons.auto_fix_normal, size: 16),
                      label: Text(l10n.filterLensMaskEraser),
                    ),
                    ButtonSegment(
                      value: FilterLensMaskTool.bucket,
                      icon: const Icon(Icons.format_color_fill, size: 16),
                      label: Text(l10n.filterLensMaskBucket),
                    ),
                  ],
                  selected: {?tool},
                  emptySelectionAllowed: true,
                  showSelectedIcon: false,
                  onSelectionChanged: (v) =>
                      mask.setTool(v.isEmpty ? null : v.first),
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('lens-mask-clear'),
              tooltip: l10n.filterLensMaskClear,
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: mask.isEmpty
                  ? null
                  : () => mask.edit(
                      null,
                      mask.width,
                      mask.height,
                      context.read<FilterService>().recordFilterEdit,
                    ),
            ),
          ],
        ),
        if (tool == FilterLensMaskTool.pen || tool == FilterLensMaskTool.eraser)
          _paramSlider(
            l10n.filterLensMaskBrushSize,
            mask.brushRadius,
            2,
            80,
            mask.setBrushRadius,
          ),
      ],
    );
  }

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        height: 1.4,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );

  /// A blend mode picker (all of the layer blend modes).
  Widget _blendModeControl(
    String label,
    model.LayerBlendMode value,
    ValueChanged<model.LayerBlendMode> onChanged, {
    required String keyName,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      // menu-surface: n/a — 塗らない欄（キャンバスの上に縁取りの字で書く）。
      child: DropdownButtonFormField<model.LayerBlendMode>(
        // The value is part of the key so Undo, which changes it from
        // outside, shows the restored mode.
        key: ValueKey('$keyName-${value.name}'),
        decoration: _overCanvasDecoration(label: label),
        style: _overCanvasTextStyle(),
        initialValue: value,
        isExpanded: true,
        items: [
          for (final mode in model.LayerBlendMode.values)
            DropdownMenuItem(
              value: mode,
              child: Text(
                blendModeLabel(l10n, mode),
                style: const TextStyle(fontSize: 12),
              ),
            ),
        ],
        onChanged: (mode) {
          if (mode == null) return;
          onChanged(mode);
          _updatePreview();
        },
      ),
    );
  }

  /// Sphere shading: the two colours and their blend modes (each its own,
  /// or both as one map in one mode), and the light ellipse, which can also
  /// be dragged on the canvas.
  Widget _sphereShadingControls(
    AppLocalizations l10n,
    FilterService service,
    FilterDef current,
  ) {
    final combined = current.sphereCombined;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<bool>(
          key: const ValueKey('sphere-shading-mode'),
          segments: [
            ButtonSegment(
              value: false,
              label: Text(l10n.filterSphereModeSeparate),
            ),
            ButtonSegment(
              value: true,
              label: Text(l10n.filterSphereModeCombined),
            ),
          ],
          selected: {combined},
          showSelectedIcon: false,
          onSelectionChanged: (v) {
            service.updateFilterParams(current.id, sphereCombined: v.first);
            _updatePreview();
          },
        ),
        if (combined) _hint(l10n.filterSphereCombinedHint),
        // Each colour with its blend mode on the same row.
        _colorControl(
          l10n.filterSphereShadowColor,
          current.sphereShadowColor,
          (c) => service.updateFilterParams(current.id, sphereShadowColor: c),
          trailing: combined
              ? null
              : _blendModeControl(
                  l10n.filterSphereShadowBlend,
                  current.sphereShadowBlend,
                  (m) => service.updateFilterParams(
                    current.id,
                    sphereShadowBlend: m,
                  ),
                  keyName: 'sphere-shadow-blend',
                ),
        ),
        _colorControl(
          l10n.filterSphereLightColor,
          current.sphereLightColor,
          (c) => service.updateFilterParams(current.id, sphereLightColor: c),
          trailing: combined
              ? null
              : _blendModeControl(
                  l10n.filterSphereLightBlend,
                  current.sphereLightBlend,
                  (m) => service.updateFilterParams(
                    current.id,
                    sphereLightBlend: m,
                  ),
                  keyName: 'sphere-light-blend',
                ),
        ),
        if (combined)
          _blendModeControl(
            l10n.filterSphereBlend,
            current.sphereCombinedBlend,
            (m) =>
                service.updateFilterParams(current.id, sphereCombinedBlend: m),
            keyName: 'sphere-combined-blend',
          ),
        _paramSlider(
          l10n.filterSphereLightX,
          current.sphereLightX,
          0,
          100,
          (v) => service.updateFilterParams(current.id, sphereLightX: v),
        ),
        _paramSlider(
          l10n.filterSphereLightY,
          current.sphereLightY,
          0,
          100,
          (v) => service.updateFilterParams(current.id, sphereLightY: v),
        ),
        _paramSlider(
          l10n.filterSphereLightWidth,
          current.sphereLightWidth,
          1,
          200,
          (v) => service.updateFilterParams(current.id, sphereLightWidth: v),
        ),
        _paramSlider(
          l10n.filterSphereLightHeight,
          current.sphereLightHeight,
          1,
          200,
          (v) => service.updateFilterParams(current.id, sphereLightHeight: v),
        ),
        _paramSlider(
          l10n.filterSphereLightBlur,
          current.sphereLightBlur,
          0,
          100,
          (v) => service.updateFilterParams(current.id, sphereLightBlur: v),
        ),
        _paramSlider(
          l10n.filterSphereShadowBlur,
          current.sphereShadowBlur,
          0,
          100,
          (v) => service.updateFilterParams(current.id, sphereShadowBlur: v),
        ),
        _hint(l10n.filterSphereCanvasHint),
      ],
    );
  }

  Widget _colorControl(
    String label,
    int value,
    ValueChanged<int> onChanged, {
    FilterColorEyedropperTarget? eyedropperTarget,
    // Shown after the colour chip on the same row (a blend mode for it).
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          if (widget.bottomBar)
            SizedBox(
              width: _kBottomLabelWidth,
              child: Text(label, style: const TextStyle(fontSize: 13)),
            )
          else
            Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          InkWell(
            // Everything changed in one visit to the colour picker is one
            // step of the filter's Undo (not one per tick of a drag).
            onTap: () async {
              final service = context.read<FilterService>()
                ..beginFilterEditGroup();
              try {
                await showDialog(
                  context: context,
                  builder: (ctx) => Dialog(
                    insetPadding: typingDialogInsetPadding(ctx),
                    backgroundColor: Colors.transparent,
                    child: ColorPickerPanel(
                      currentColor: Color(value),
                      onColorChanged: (color) {
                        onChanged(color.toARGB32());
                        _updatePreview();
                      },
                      onClose: () => Navigator.of(ctx).pop(),
                    ),
                  ),
                );
              } finally {
                service.endFilterEditGroup();
              }
            },
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: Color(value),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ),
          ),
          // An eyedropper without a canvas callback would look actionable
          // but silently do nothing (for example in a standalone panel).
          if (eyedropperTarget != null &&
              widget.onStartCanvasEyedropper != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.colorize, size: 18),
              tooltip: AppLocalizations.of(
                context,
              )!.filterCanvasEyedropperTooltip,
              onPressed: () =>
                  widget.onStartCanvasEyedropper?.call(eyedropperTarget),
            ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            Expanded(child: trailing),
          ] else if (widget.bottomBar)
            const Spacer(),
        ],
      ),
    );
  }

  Widget _paramSlider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged, {
    int decimals = 0,
    // The value to print when it differs from the slider's (one beyond the
    // slider's range, or a fractional size).
    double? shownValue,
  }) {
    final safeValue = value.clamp(min, max).toDouble();
    final shown = shownValue ?? safeValue;
    final valueLabel = decimals > 0
        ? shown.toStringAsFixed(decimals)
        : shownValue != null && shown != shown.roundToDouble()
        ? shown.toStringAsFixed(1)
        : shown.round().toString();
    // The app's one slider layout: the name and value (tap to type it) on a
    // line of their own, the slider across the whole row between −/+.
    return LabeledSlider(
      padding: const EdgeInsets.symmetric(vertical: 2),
      label: label,
      value: safeValue,
      min: min,
      max: max,
      valueText: valueLabel,
      isInt: decimals == 0,
      step: decimals > 0 ? 0.1 : 1,
      onChanged: (v) {
        onChanged(v);
        _updatePreview();
      },
    );
  }

  Widget _integerStepperSlider(
    String label,
    int value,
    int min,
    int max,
    ValueChanged<int> onChanged, {
    String suffix = '',
    bool wrap = false,
    Key? key,
  }) {
    int normalize(int next) {
      if (!wrap) return next.clamp(min, max);
      final span = max - min + 1;
      return ((next - min) % span + span) % span + min;
    }

    void change(int next) {
      onChanged(normalize(next));
      _updatePreview();
    }

    final shown = normalize(value);
    return LabeledSlider(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: 2),
      label: label,
      value: shown.toDouble(),
      min: min.toDouble(),
      max: max.toDouble(),
      valueText: '$shown$suffix',
      unit: suffix.isEmpty ? null : suffix,
      wrap: wrap,
      onChanged: (v) => change(v.round()),
    );
  }

  String _toneCurveLabel(AppLocalizations l10n, ToneCurvePreset preset) =>
      switch (preset) {
        ToneCurvePreset.linear => l10n.filterToneCurveLinear,
        ToneCurvePreset.brighten => l10n.filterToneCurveBrighten,
        ToneCurvePreset.darken => l10n.filterToneCurveDarken,
        ToneCurvePreset.highContrast => l10n.filterToneCurveHighContrast,
        ToneCurvePreset.lowContrast => l10n.filterToneCurveLowContrast,
        ToneCurvePreset.invert => l10n.filterToneCurveInvert,
      };

  String _auroraPresetLabel(
    AppLocalizations l10n,
    AuroraHologramPreset preset,
  ) => switch (preset) {
    AuroraHologramPreset.silverHologram =>
      l10n.filterAuroraHologramPresetSilverHologram,
    AuroraHologramPreset.sampledGold =>
      l10n.filterAuroraHologramPresetSampledGold,
    AuroraHologramPreset.silverFoil =>
      l10n.filterAuroraHologramPresetSilverFoil,
    AuroraHologramPreset.luminousPearl =>
      l10n.filterAuroraHologramPresetLuminousPearl,
    AuroraHologramPreset.auroraPastel =>
      l10n.filterAuroraHologramPresetAuroraPastel,
    AuroraHologramPreset.darkRainbow =>
      l10n.filterAuroraHologramPresetDarkRainbow,
  };

  /// The premium feature a filter needs. The Invert tile is free (the
  /// owner's choice, 2026-11-27): it only inverts, and the tone curve it is
  /// made with stays premium.
  PremiumFeature? _premiumFeatureFor(FilterDef filter) {
    if (_isInstantColorInvert(filter)) return null;
    return switch (filter.kind) {
      FilterKind.toneCurve => PremiumFeature.toneCurve,
      FilterKind.levels => PremiumFeature.levelAdjustment,
      _ => null,
    };
  }

  model.Layer? _filterLayer(ProjectService projects, int frame, String id) =>
      projects
          .layersOf(widget.projectId, widget.sceneId, frame)
          .where((layer) => layer.id == id)
          .firstOrNull;

  /// Whether the layer the filter changes is locked, in this frame or in
  /// any of the chosen frames.
  bool _targetLayerLocked() {
    final layerId = widget.layerId;
    if (layerId == null) return false;
    final ps = context.read<ProjectService>();
    final bulk = widget.bulkFrameIndices;
    final frames = bulk != null && bulk.length > 1 ? bulk : {widget.frameIndex};
    return frames.any(
      (frame) => _filterLayer(ps, frame, layerId)?.isLocked == true,
    );
  }

  /// Whether the layer the filter changes in this frame keeps its opacity.
  bool _targetLayerOpacityLocked() {
    final layerId = widget.layerId;
    if (layerId == null) return false;
    return _filterLayer(
          context.read<ProjectService>(),
          widget.frameIndex,
          layerId,
        )?.opacityLocked ==
        true;
  }

  /// The filter being edited cannot be applied to the current target: the
  /// selection itself only takes [filterAppliesToSelection].
  bool _currentFilterNotForTarget(FilterDef? current) =>
      widget.targetIsSelection &&
      current != null &&
      !filterAppliesToSelection(current.kind);

  void _showNotForSelectionNotice() {
    if (!mounted) return;
    _showFilterSnackBar(
      context,
      SnackBar(
        content: Text(AppLocalizations.of(context)!.filterNotForSelection),
      ),
    );
  }

  void _showLockedFilterNotice() {
    if (!mounted) return;
    showLayerLockedNotice(context);
  }

  Future<void> _applyFilter() async {
    final layerId = widget.layerId;
    final filter = context.read<FilterService>().currentFilter;
    if (layerId == null || filter == null || _applying) return;
    final l10n = AppLocalizations.of(context)!;
    if (widget.targetIsSelection && !filterAppliesToSelection(filter.kind)) {
      _showNotForSelectionNotice();
      return;
    }
    final feature = _premiumFeatureFor(filter);
    if (feature != null &&
        !context.read<PremiumService>().isFeatureAvailable(feature)) {
      showPremiumBanner(context, feature: feature);
      return;
    }
    final ps = context.read<ProjectService>();
    final bulk = widget.bulkFrameIndices;
    if (_targetLayerLocked()) {
      _showLockedFilterNotice();
      return;
    }
    setState(() => _applying = true);
    try {
      final tm = ps.tileManagerOf(widget.projectId);
      if (bulk != null && bulk.length > 1) {
        await _applyBulk(ps, tm, layerId, filter, bulk);
      } else {
        await _applyToFrame(ps, tm, layerId, filter, widget.frameIndex);
        if (mounted) {
          context.read<CustomAutomationService>().recordStep(
            surface: CustomAutomationSurface.canvas,
            command: 'canvas.filterApply',
            label: filter.name,
            args: {'filter': filter.toJson()},
            recordedFrame: widget.frameIndex,
          );
        }
      }
      if (mounted) {
        // Keep the panel open and return to its catalog. Clear the temporary
        // canvas overlay and reload the now-committed pixels before another
        // filter can be chosen, so the next preview stacks on the result.
        _clearPendingPreview();
        context.read<FilterService>()
          ..keepFilterEdits()
          ..clearCurrentFilter();
        setState(() => _collapsed = false);
        // 知らせはプレビューの読み直しを待たずに出す。読み直しは画像の
        // 処理を伴い、遅い端末では適用できたことが分かるまで間が空く。
        _showFilterSnackBar(
          context,
          SnackBar(content: Text(l10n.filterApplied)),
        );
        await _loadPreviewBase();
      }
    } on _FilterLayerLocked {
      _showLockedFilterNotice();
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Future<String?> _applyToFrame(
    ProjectService ps,
    TileManager tm,
    String layerId,
    FilterDef filter,
    int frameIndex, {
    String? generatedLayerId,
  }) async {
    final source = _filterLayer(ps, frameIndex, layerId);
    if (source == null) return null;
    if (source.isLocked) throw const _FilterLayerLocked();
    final l10n =
        filter.kind == FilterKind.outline ||
            filter.kind == FilterKind.inkPool ||
            filter.kind == FilterKind.autoLineart
        ? AppLocalizations.of(context)!
        : null;
    final key = ps.tileKeyFor(
      widget.projectId,
      widget.sceneId,
      frameIndex,
      layerId,
    );
    final mask = widget.selectionMask;
    final selection = _canvasSelectionCoverage(tm);
    if (mask != null && selection == null) return null;
    final image = await tm.compositeLayerToImage(key);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (byteData == null) return null;
    final data = byteData.buffer.asUint8List();

    Uint8List result;
    // Auto line art on this frame draws the lines the preview shows.
    final lineart =
        filter.kind == FilterKind.autoLineart && frameIndex == widget.frameIndex
        ? await _autoLineartForApply(
            filter,
            data,
            tm.canvasWidth,
            tm.canvasHeight,
          )
        : null;
    if (lineart != null) {
      result = lineart;
    } else if (_isPrism(filter)) {
      result = await compute(applyPrismFilterInIsolate, (
        data,
        tm.canvasWidth,
        tm.canvasHeight,
        filter.prismBlurPx,
        filter.prismDirectionDegrees,
      ));
    } else {
      Uint8List? maskData;
      final lensMask = widget.lensMask;
      if (filter.kind == FilterKind.lensDistortion && lensMask != null) {
        // The lens area painted on the canvas (started from the selection
        // layer or the canvas selection).
        final coverage = lensMask.coverage;
        maskData = coverage == null || coverage.length != data.length ~/ 4
            ? null
            : coverageAsRgbaMask(coverage);
      } else if (filterUsesSelectionMask(filter.kind)) {
        final selectionLayer = ps
            .layersOf(widget.projectId, widget.sceneId, frameIndex)
            .where((l) => l.type == model.LayerType.selection)
            .firstOrNull;
        if (selectionLayer != null) {
          final maskImage = await tm.compositeLayerToImage(
            ps.tileKeyFor(
              widget.projectId,
              widget.sceneId,
              frameIndex,
              selectionLayer.id,
            ),
          );
          final maskByteData = await maskImage.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          maskImage.dispose();
          maskData = maskByteData?.buffer.asUint8List();
        }
        if (maskData == null && selection != null) {
          maskData = coverageAsRgbaMask(selection);
        }
      }
      if (filter.kind == FilterKind.backgroundBlend) {
        final layers = ps.layersOf(
          widget.projectId,
          widget.sceneId,
          frameIndex,
        );
        final otherImage = await LayerCompositor.composite(
          tm,
          layers,
          (layer) => ps.tileKeyFor(
            widget.projectId,
            widget.sceneId,
            frameIndex,
            layer.id,
          ),
          tm.canvasWidth,
          tm.canvasHeight,
          keyframeOf: ps
              .frameKeyframes(widget.projectId, widget.sceneId, frameIndex)
              .keyframeOf,
          groupKeyframeOf: ps
              .frameKeyframes(widget.projectId, widget.sceneId, frameIndex)
              .groupKeyframeOf,
          transformOf: ps
              .frameKeyframes(widget.projectId, widget.sceneId, frameIndex)
              .transformOf,
          meshOf: ps
              .frameKeyframes(widget.projectId, widget.sceneId, frameIndex)
              .meshOf,
          shouldRender: (layer, _) => layer.id != layerId,
        );
        final otherData = await otherImage.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        otherImage.dispose();
        maskData = otherData?.buffer.asUint8List();
      }
      result = await compute(applyDrawFilterForFrameInIsolate, (
        data,
        tm.canvasWidth,
        tm.canvasHeight,
        filter,
        maskData,
        frameIndex,
      ));
    }

    // A canvas selection keeps the filter inside it: a new layer is empty
    // outside it, a layer changed in place keeps its pixels there. When the
    // selection itself is the target, the filter reshapes the selection: the
    // result replaces the layer whole, since keeping it inside the old
    // selection would clip exactly that change (a blur could not feather
    // outwards, a warp could not move the edge).
    if (selection != null && !widget.targetIsSelection) {
      result = filterGeneratesLayer(filter.kind)
          ? clearOutsideSelection(result, selection)
          : restrictToSelection(data, result, selection);
    }

    if (!mounted || !identical(mask, widget.selectionMask)) return null;
    final layer = _filterLayer(ps, frameIndex, layerId);
    if (layer == null) return null;
    if (layer.isLocked) throw const _FilterLayerLocked();
    if (!_isPrism(filter) && filter.kind == FilterKind.outline) {
      return _applyGeneratedLayer(
        ps,
        tm,
        layerId,
        frameIndex,
        result,
        generatedLayerId,
        l10n!.filterOutlineLayerNameSuffix,
        FilterKind.outline,
      );
    }
    if (!_isPrism(filter) && filter.kind == FilterKind.inkPool) {
      return _applyGeneratedLayer(
        ps,
        tm,
        layerId,
        frameIndex,
        result,
        generatedLayerId,
        l10n!.filterInkPoolLayerNameSuffix,
        FilterKind.inkPool,
      );
    }
    if (!_isPrism(filter) && filter.kind == FilterKind.autoLineart) {
      return _applyGeneratedLayer(
        ps,
        tm,
        layerId,
        frameIndex,
        result,
        generatedLayerId,
        l10n!.filterAutoLineartLayerNameSuffix,
        FilterKind.autoLineart,
      );
    }

    final applied = ps.replaceLayerPixels(
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: frameIndex,
      layerId: layerId,
      pixels: result,
      selection: mask,
      updatedLayer: selection == null && _isPrism(filter)
          ? layer.copyWith(blendMode: model.LayerBlendMode.linearDodge)
          : null,
      honorLayerLocks: true,
    );
    if (!applied && _filterLayer(ps, frameIndex, layerId)?.isLocked == true) {
      throw const _FilterLayerLocked();
    }
    return null;
  }

  Future<String> _applyGeneratedLayer(
    ProjectService ps,
    TileManager tm,
    String sourceLayerId,
    int frameIndex,
    Uint8List pixels,
    String? generatedLayerId,
    String Function(String) nameBuilder,
    FilterKind kind,
  ) async {
    final sourceLayer = ps
        .layersOf(widget.projectId, widget.sceneId, frameIndex)
        .where((l) => l.id == sourceLayerId)
        .firstOrNull;
    final sourceName = sourceLayer?.name ?? 'Layer';
    final before = ps.layersOf(widget.projectId, widget.sceneId, frameIndex);
    final sourceIndex = before.indexWhere((layer) => layer.id == sourceLayerId);
    final insertIndex = generatedLayerInsertIndex(kind, sourceIndex);
    final created = ps.addLayer(
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: frameIndex,
      type: model.LayerType.normal,
      name: nameBuilder(sourceName),
      id: generatedLayerId,
      insertIndex: insertIndex,
    );
    final key = ps.tileKeyFor(
      widget.projectId,
      widget.sceneId,
      frameIndex,
      created.id,
    );
    tm.replaceLayerPixels(key, pixels);
    ps.updateLayer(
      projectId: widget.projectId,
      sceneId: widget.sceneId,
      frameIndex: frameIndex,
      recordUndo: false,
      layer: sourceLayer == null
          ? created
          : generatedLayerFitted(created, sourceLayer, before, insertIndex),
    );
    return created.id;
  }

  Future<void> _applyBulk(
    ProjectService ps,
    TileManager tm,
    String layerId,
    FilterDef filter,
    Set<int> frames,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final sorted = frames.toList()..sort();
    double progress = 0;
    void Function(void Function())? setDialogState;
    if (!mounted) return;

    unawaited(
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) {
            setDialogState = setState;
            return ProgressDialog(
              title: l10n.filterApplyingTitle,
              progress: progress,
              subtitle: l10n.filterApplyingSubtitle(
                filterDisplayName(l10n, filter),
                sorted.length,
              ),
            );
          },
        ),
      ),
    );
    await Future.delayed(const Duration(milliseconds: 16));

    String? generatedLayerId;
    try {
      // One Undo takes the filter off every frame it was applied to.
      await ps.runWithGroupedUndo(
        description: 'Filter on ${sorted.length} frames',
        operation: () async {
          for (var i = 0; i < sorted.length; i++) {
            final created = await _applyToFrame(
              ps,
              tm,
              layerId,
              filter,
              sorted[i],
              generatedLayerId: generatedLayerId,
            );
            generatedLayerId ??= created;
            progress = (i + 1) / sorted.length;
            setDialogState?.call(() {});
          }
        },
      );
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
  }
}

class _FilterLayerLocked implements Exception {
  const _FilterLayerLocked();
}

/// フィルターの一覧の検索欄。開いたらすぐ打てるようにフォーカスを入れる
/// （PCのドックでは画面が先にフォーカスを持っているので`autofocus`では
/// 入らない。ブラシ・トーン・スタンプの検索欄と同じ）。Escで欄を出る。
class _FilterSearchField extends StatefulWidget {
  const _FilterSearchField({
    required this.hint,
    required this.onChanged,
    required this.onClose,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  @override
  State<_FilterSearchField> createState() => _FilterSearchFieldState();
}

class _FilterSearchFieldState extends State<_FilterSearchField> {
  final _focusNode = FocusNode();
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
    },
    child: TextField(
      key: const ValueKey('filter-search-input'),
      controller: _controller,
      focusNode: _focusNode,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _focusNode.unfocus(),
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search, size: 16),
        suffixIcon: IconButton(
          key: const ValueKey('filter-search-clear'),
          icon: const Icon(Icons.close, size: 18),
          tooltip: AppLocalizations.of(context)!.filterSearchClear,
          onPressed: _clear,
        ),
      ),
      style: const TextStyle(fontSize: 12),
      onChanged: widget.onChanged,
    ),
  );
}

class _ToneCurveEditor extends StatefulWidget {
  final List<Offset> points;
  final Uint8List? sourceRgba;
  final int histogramChannel;
  final ValueChanged<List<Offset>> onChanged;

  /// Called with the point being dragged, in curve coordinates, or null
  /// when the drag ends.
  final ValueChanged<Offset?>? onSelectedPoint;

  const _ToneCurveEditor({
    super.key,
    required this.points,
    required this.sourceRgba,
    required this.histogramChannel,
    required this.onChanged,
    this.onSelectedPoint,
  });

  @override
  State<_ToneCurveEditor> createState() => _ToneCurveEditorState();
}

class _ToneCurveEditorState extends State<_ToneCurveEditor> {
  int? _dragIndex;

  List<Offset> get _points {
    final p =
        widget.points
            .map((e) => Offset(e.dx.clamp(0.0, 1.0), e.dy.clamp(0.0, 1.0)))
            .toList()
          ..sort((a, b) => a.dx.compareTo(b.dx));
    return p.length >= 2 ? p : const [Offset(0, 0), Offset(1, 1)];
  }

  int _nearest(List<Offset> points, Offset normalized, {double max = .07}) {
    var best = -1;
    var distance = max;
    for (var i = 0; i < points.length; i++) {
      final d = (points[i] - normalized).distance;
      if (d < distance) {
        best = i;
        distance = d;
      }
    }
    return best;
  }

  Offset _normalize(Offset local, Size size) => Offset(
    (local.dx / size.width).clamp(0.0, 1.0),
    (1 - local.dy / size.height).clamp(0.0, 1.0),
  );

  void _emit(List<Offset> points) {
    points.sort((a, b) => a.dx.compareTo(b.dx));
    widget.onChanged(points);
  }

  @override
  Widget build(BuildContext context) {
    final points = _points;
    return AspectRatio(
      aspectRatio: 1.65,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          // A grabbed point takes the drag from the scrolling controls
          // around the editor, in any direction.
          return RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              GrabPanGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    GrabPanGestureRecognizer
                  >(GrabPanGestureRecognizer.new, (recognizer) {
                    recognizer.dragStartBehavior = DragStartBehavior.down;
                    recognizer.grabs = (local) =>
                        _nearest(points, _normalize(local, size), max: .10) >=
                        0;
                    recognizer.onStart = (details) {
                      final n = _normalize(details.localPosition, size);
                      _dragIndex = _nearest(_points, n, max: .10);
                      final i = _dragIndex;
                      widget.onSelectedPoint?.call(
                        i == null || i < 0 || i >= _points.length
                            ? null
                            : _points[i],
                      );
                    };
                    recognizer.onUpdate = (details) {
                      final i = _dragIndex;
                      if (i == null || i < 0) return;
                      final next = [..._points];
                      if (i >= next.length) return;
                      var n = _normalize(details.localPosition, size);
                      if (i == 0) n = Offset(0, n.dy);
                      if (i == next.length - 1) n = Offset(1, n.dy);
                      if (i > 0 && i < next.length - 1) {
                        n = Offset(
                          n.dx.clamp(
                            next[i - 1].dx + .001,
                            next[i + 1].dx - .001,
                          ),
                          n.dy,
                        );
                      }
                      next[i] = n;
                      widget.onSelectedPoint?.call(n);
                      _emit(next);
                    };
                    recognizer.onEnd = (_) {
                      _dragIndex = null;
                      widget.onSelectedPoint?.call(null);
                    };
                    recognizer.onCancel = () {
                      _dragIndex = null;
                      widget.onSelectedPoint?.call(null);
                    };
                  }),
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final n = _normalize(details.localPosition, size);
                if (_nearest(points, n) >= 0) return;
                _emit([...points, n]);
              },
              onLongPressStart: (details) {
                final n = _normalize(details.localPosition, size);
                final i = _nearest(points, n);
                if (i <= 0 || i >= points.length - 1) return;
                final next = [...points]..removeAt(i);
                _emit(next);
              },
              child: CustomPaint(
                painter: _ToneCurvePainter(
                  points: points,
                  sourceRgba: widget.sourceRgba,
                  histogramChannel: widget.histogramChannel,
                  color: AccentTextTheme.of(context),
                  gridColor: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ToneCurvePainter extends CustomPainter {
  final List<Offset> points;
  final Uint8List? sourceRgba;
  final int histogramChannel;
  final Color color;
  final Color gridColor;

  const _ToneCurvePainter({
    required this.points,
    required this.sourceRgba,
    required this.histogramChannel,
    required this.color,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final x = size.width * i / 4;
      final y = size.height * i / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final rgba = sourceRgba;
    if (rgba != null && rgba.length >= 4) {
      final bins = List<int>.filled(64, 0);
      var peak = 1;
      for (var i = 0; i + 3 < rgba.length; i += 4) {
        final a = rgba[i + 3];
        if (a == 0) continue;
        // The curve works on the straight colour, so the histogram counts it.
        final r = straightChannel(rgba[i], a);
        final g = straightChannel(rgba[i + 1], a);
        final b2 = straightChannel(rgba[i + 2], a);
        final value = switch (histogramChannel) {
          1 => r,
          2 => g,
          3 => b2,
          _ => ((r * 77 + g * 150 + b2 * 29) >> 8),
        };
        final b = (value * 63 ~/ 255).clamp(0, 63);
        bins[b]++;
        if (bins[b] > peak) peak = bins[b];
      }
      final hp = Paint()
        ..color = gridColor.withValues(alpha: .35)
        ..style = PaintingStyle.fill;
      final path = Path()..moveTo(0, size.height);
      for (var i = 0; i < bins.length; i++) {
        path.lineTo(
          size.width * i / (bins.length - 1),
          size.height * (1 - bins[i] / peak),
        );
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, hp);
    }

    Offset toCanvas(Offset p) =>
        Offset(p.dx * size.width, (1 - p.dy) * size.height);
    // The same smooth curve the filter applies, sampled every 2 px.
    final tone = ToneCurve(points);
    final steps = math.max(2, size.width ~/ 2);
    final curve = Path()..moveTo(0, toCanvas(Offset(0, tone.valueAt(0))).dy);
    for (var i = 1; i <= steps; i++) {
      final x = i / steps;
      final p = toCanvas(Offset(x, tone.valueAt(x)));
      curve.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      curve,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final pointPaint = Paint()..color = color;
    for (final p in points) {
      canvas.drawCircle(toCanvas(p), 5, pointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ToneCurvePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.sourceRgba != sourceRgba ||
      oldDelegate.histogramChannel != histogramChannel ||
      oldDelegate.color != color ||
      oldDelegate.gridColor != gridColor;
}
