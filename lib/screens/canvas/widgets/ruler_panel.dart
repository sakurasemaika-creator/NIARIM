import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/ruler.dart';
import '../../../widgets/docked_panel_scope.dart';
import '../../../widgets/keep_together_text.dart';
import '../../../widgets/list_ink_clip.dart';
import 'panel_close_bar.dart';
import '../../../config/font_fallback.dart';
import '../../../config/accent_text_theme.dart';
import '../../../utils/composition_guide_labels.dart';
import '../../../utils/composition_guide_geometry.dart';

class RulerPanel extends StatelessWidget {
  final Ruler? activeRuler;
  final ValueChanged<Ruler?> onRulerChanged;
  final VoidCallback onClose;
  final int canvasWidth;
  final int canvasHeight;

  const RulerPanel({
    super.key,
    required this.activeRuler,
    required this.onRulerChanged,
    required this.onClose,
    required this.canvasWidth,
    required this.canvasHeight,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final docked = DockedPanelScope.of(context);
    final actionExtent = dockedControlExtent(context);
    // 文字を大きくしたときは幅も広げる（200pxのままでは文字2倍で
    // 「One-Point Pe / rspectiv / e」と語の途中で折れた）。広げ方は
    // [PanelSurface]がほかの浮かぶパネルと同じ決まりで行う。
    const width = 200.0;
    // 下地・角は他の浮かぶパネル（ペン・オニオンスキン・早替えツール）と
    // 同じカード（以前はこのパネルだけ灰色の面・角8で、別の部品に見えた）。
    return PanelSurface(
      width: width,
      // On a short screen (or with large text) the list scrolls instead of
      // running off the bottom.
      maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PanelHeaderRow(
            onClose: onClose,
            title: wordsText(
              context,
              l10n.rulerPanelTitle,
              style: localizedHeadingStyle(
                context,
                const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
            actions: [
              if (activeRuler != null)
                TextButton(
                  onPressed: () => onRulerChanged(null),
                  // 上下の余白が0なので、行の外へ出る字（「Supprimer」の
                  // p等）が面の縁にかかる。テーマのラベルの余白の仕組みで
                  // 既定になる面の切り抜きをしない。
                  clipBehavior: Clip.none,
                  // 押せる所は48×48（以前は字11pxの約36×20pxで、押し損ねや
                  // 押し間違いで確かめずに定規が消えた）。
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                    padding: EdgeInsets.symmetric(horizontal: docked ? 6 : 8),
                    minimumSize: Size(actionExtent, actionExtent),
                    tapTargetSize: docked
                        ? MaterialTapTargetSize.shrinkWrap
                        : MaterialTapTargetSize.padded,
                  ),
                  child: Text(
                    l10n.commonDelete,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          if (activeRuler != null && !activeRuler!.type.isCompositionGuide) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.rulerSnap,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  Switch(
                    key: const ValueKey('ruler-snap-switch'),
                    value: activeRuler!.snapEnabled,
                    onChanged: (value) => onRulerChanged(
                      activeRuler!.copyWith(snapEnabled: value),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (activeRuler?.type.isCompositionGuide == true) ...[
            const Divider(height: 1),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
                  child: Row(
                    children: [
                      const Spacer(),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 36,
                        ),
                        icon: const Icon(Icons.rotate_90_degrees_cw, size: 17),
                        tooltip: compositionGuideRotateTooltip(l10n),
                        onPressed: () => onRulerChanged(
                          activeRuler!.copyWith(
                            rotation: activeRuler!.rotation + math.pi / 2,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 36,
                        ),
                        icon: const Icon(Icons.flip, size: 17),
                        tooltip: compositionGuideFlipTooltip(l10n),
                        onPressed: () => onRulerChanged(
                          activeRuler!.copyWith(
                            settings: activeRuler!.settings.copyWith(
                              flipHorizontal:
                                  !activeRuler!.settings.flipHorizontal,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 12,
                    end: 12,
                    bottom: 7,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      compositionGuideTransformHint(l10n, activeRuler!.type),
                      style: TextStyle(
                        fontSize: 10,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const Divider(height: 1),
          // 選んだ行の背景を一覧の外（上のスイッチ・見出し）へはみ出させない
          // （末尾のclipListInk）。
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _rulerTile(
                    context,
                    RulerType.line,
                    Icons.straighten,
                    l10n.rulerTypeLine,
                  ),
                  _rulerTile(
                    context,
                    RulerType.ellipse,
                    Icons.circle_outlined,
                    l10n.rulerTypeEllipse,
                  ),
                  _rulerTile(
                    context,
                    RulerType.radial,
                    Icons.hub_outlined,
                    l10n.rulerTypeRadial,
                  ),
                  _rulerTile(
                    context,
                    RulerType.parallel,
                    Icons.drag_handle,
                    l10n.rulerTypeParallel,
                  ),
                  _rulerTile(
                    context,
                    RulerType.concentricEllipse,
                    Icons.donut_large_outlined,
                    l10n.rulerTypeConcentric,
                  ),
                  _rulerTile(
                    context,
                    RulerType.curve,
                    Icons.gesture,
                    l10n.rulerTypeCurve,
                  ),
                  const Divider(height: 1),
                  _rulerTile(
                    context,
                    RulerType.mirror,
                    Icons.flip,
                    l10n.rulerTypeMirror,
                  ),
                  _rulerTile(
                    context,
                    RulerType.radialMirror,
                    Icons.brightness_7_outlined,
                    l10n.rulerTypeRadialMirror,
                  ),
                  _rulerTile(
                    context,
                    RulerType.rotationalSymmetry,
                    Icons.rotate_right,
                    l10n.rulerTypeRotational,
                  ),
                  const Divider(height: 1),
                  _rulerTile(
                    context,
                    RulerType.onePointPerspective,
                    Icons.filter_center_focus,
                    l10n.rulerTypeOnePoint,
                  ),
                  _rulerTile(
                    context,
                    RulerType.twoPointPerspective,
                    Icons.compare_arrows,
                    l10n.rulerTypeTwoPoint,
                  ),
                  _rulerTile(
                    context,
                    RulerType.threePointPerspective,
                    Icons.grid_3x3,
                    l10n.rulerTypeThreePoint,
                  ),
                  _rulerTile(
                    context,
                    RulerType.fisheyePerspective,
                    Icons.language,
                    l10n.rulerTypeFisheye,
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 12,
                      top: 6,
                      bottom: 2,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        compositionGuideSectionTitle(l10n),
                        style: localizedHeadingStyle(
                          context,
                          TextStyle(
                            fontSize: 11,
                            color: Theme.of(context).colorScheme.secondary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  _rulerTile(
                    context,
                    RulerType.goldenSpiral,
                    Icons.auto_awesome,
                    compositionGuideName(l10n, RulerType.goldenSpiral),
                  ),
                  _rulerTile(
                    context,
                    RulerType.phiGrid,
                    Icons.grid_on,
                    compositionGuideName(l10n, RulerType.phiGrid),
                  ),
                  _rulerTile(
                    context,
                    RulerType.goldenTriangles,
                    Icons.change_history,
                    compositionGuideName(l10n, RulerType.goldenTriangles),
                  ),
                  _rulerTile(
                    context,
                    RulerType.ruleOfThirds,
                    Icons.grid_3x3,
                    compositionGuideName(l10n, RulerType.ruleOfThirds),
                  ),
                  _rulerTile(
                    context,
                    RulerType.diagonalMethod,
                    Icons.call_split,
                    compositionGuideName(l10n, RulerType.diagonalMethod),
                  ),
                  _rulerTile(
                    context,
                    RulerType.dynamicSymmetry,
                    Icons.architecture,
                    compositionGuideName(l10n, RulerType.dynamicSymmetry),
                  ),
                  if (activeRuler?.type == RulerType.radial ||
                      activeRuler?.type == RulerType.radialMirror ||
                      activeRuler?.type == RulerType.rotationalSymmetry) ...[
                    const Divider(height: 1),
                    _divisionsRow(context),
                  ],
                ],
              ),
            ).clipListInk(),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _divisionsRow(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final r = activeRuler!;
    final maxDivisions = r.type == RulerType.radial ? 360 : 16;
    final divisions =
        r.settings.divisions ?? (r.type == RulerType.radial ? 12 : 6);
    void update(int newDivisions) {
      final clamped = newDivisions.clamp(2, maxDivisions);
      onRulerChanged(
        r.copyWith(settings: r.settings.copyWith(divisions: clamped)),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.rulerDivisions,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          // 押せる所は40×40（以前は印の大きさ16pxだけで、押し損ねた）。
          IconButton(
            icon: const Icon(Icons.remove, size: 16),
            tooltip: l10n.commonDecrease,
            onPressed: divisions > 2 ? () => update(divisions - 1) : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 40, height: 40),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$divisions',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add, size: 16),
            tooltip: l10n.commonIncrease,
            onPressed: divisions < maxDivisions
                ? () => update(divisions + 1)
                : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 40, height: 40),
          ),
        ],
      ),
    );
  }

  Widget _rulerTile(
    BuildContext context,
    RulerType type,
    IconData icon,
    String label,
  ) {
    final isActive = activeRuler?.type == type;
    final primary = Theme.of(context).colorScheme.primary;
    final accentText = AccentTextTheme.of(context);
    return ListTile(
      dense: true,
      leading: Icon(icon, size: 18, color: isActive ? accentText : null),
      title: Text(
        label,
        style: localizedHeadingStyle(
          context,
          TextStyle(fontSize: 12, color: isActive ? accentText : null),
        ),
      ),
      selected: isActive,
      selectedTileColor: primary.withValues(alpha: 0.1),
      onTap: () {
        if (isActive) {
          onRulerChanged(null);
        } else {
          // Snap is a user mode, not a ruler-type default. Carry it across type
          // changes so line -> perspective etc. never silently turns snapping on.
          final previousSnap = activeRuler?.type.isCompositionGuide == true
              ? true
              : activeRuler?.snapEnabled ?? true;
          onRulerChanged(_defaultRuler(type, snapEnabled: previousSnap));
        }
        onClose();
      },
    );
  }

  Ruler _defaultRuler(RulerType type, {required bool snapEnabled}) {
    final sx = canvasWidth / 1920.0;
    final sy = canvasHeight / 1080.0;
    final center = Offset(canvasWidth / 2, canvasHeight / 2);
    Ruler make(RulerSettings settings) {
      final guideSize = type.isCompositionGuide
          ? compositionGuideInitialSize(
              type,
              canvasWidth.toDouble(),
              canvasHeight.toDouble(),
            )
          : null;
      return Ruler(
        type: type,
        position: center,
        snapEnabled: type.isCompositionGuide ? false : snapEnabled,
        settings: guideSize == null
            ? settings
            : settings.copyWith(
                guideWidth: guideSize.width,
                guideHeight: guideSize.height,
              ),
      );
    }

    return switch (type) {
      RulerType.line => make(const RulerSettings()),
      RulerType.ellipse => make(
        RulerSettings(radiusX: 200 * sx, radiusY: 120 * sy),
      ),
      RulerType.radial => make(const RulerSettings(divisions: 12)),
      RulerType.mirror => Ruler(
        type: type,
        position: center,
        rotation: math.pi / 2,
        snapEnabled: snapEnabled,
        settings: const RulerSettings(),
      ),
      RulerType.radialMirror ||
      RulerType.rotationalSymmetry => make(const RulerSettings(divisions: 6)),
      RulerType.parallel => make(const RulerSettings()),
      RulerType.concentricEllipse => make(
        RulerSettings(radiusX: 200 * sx, radiusY: 200 * sx),
      ),
      RulerType.curve => make(
        RulerSettings(
          curvePoints: [
            center + Offset(-320 * sx, 120 * sy),
            center + Offset(-110 * sx, -140 * sy),
            center + Offset(120 * sx, -140 * sy),
            center + Offset(320 * sx, 120 * sy),
          ],
        ),
      ),
      RulerType.onePointPerspective => make(
        RulerSettings(vanishingPoint1: center),
      ),
      RulerType.twoPointPerspective => make(
        RulerSettings(
          vanishingPoint1: Offset(200 * sx, 540 * sy),
          vanishingPoint2: Offset(1720 * sx, 540 * sy),
        ),
      ),
      RulerType.threePointPerspective => make(
        RulerSettings(
          vanishingPoint1: Offset(200 * sx, 540 * sy),
          vanishingPoint2: Offset(1720 * sx, 540 * sy),
          vanishingPoint3: Offset(960 * sx, 100 * sy),
        ),
      ),
      // The lens fills most of the canvas's shorter side.
      RulerType.fisheyePerspective => make(
        RulerSettings(radiusX: math.min(canvasWidth, canvasHeight) * 0.45),
      ),
      RulerType.goldenSpiral ||
      RulerType.phiGrid ||
      RulerType.goldenTriangles ||
      RulerType.ruleOfThirds ||
      RulerType.diagonalMethod ||
      RulerType.dynamicSymmetry => make(const RulerSettings()),
      _ => make(const RulerSettings()),
    };
  }
}
