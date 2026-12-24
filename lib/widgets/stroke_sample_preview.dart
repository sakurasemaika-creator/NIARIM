import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/brush.dart';
import '../models/stamp.dart';
import '../models/tone.dart';
import '../services/shared_asset_card_preview.dart';

/// A wave drawn by the same raster engines used by the canvas.
/// The strip is read-only: it never changes the user's project.
class StrokeSamplePreview extends StatefulWidget {
  const StrokeSamplePreview({
    super.key,
    this.brush,
    this.tone,
    this.stamp,
    required this.color,
    this.height = 30,
  }) : assert(
         (brush != null ? 1 : 0) +
                 (tone != null ? 1 : 0) +
                 (stamp != null ? 1 : 0) ==
             1,
       );

  final Brush? brush;
  final Tone? tone;
  final Stamp? stamp;
  final Color color;
  final double height;

  @override
  State<StrokeSamplePreview> createState() => _StrokeSamplePreviewState();
}

class _StrokeSamplePreviewState extends State<StrokeSamplePreview> {
  ui.Image? _sample;
  int _revision = 0;
  // 見本ラスタの横幅。表示枠の縦横比に合わせて決める（高さは48px固定）。
  // 240px固定のままだと、横長の枠では contain で線が中央に縮んで
  // 枠だけが広がって見えた（2026-12-18所有者指摘）。
  int _rasterWidth = 240;
  bool _widthCheckScheduled = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  @override
  void didUpdateWidget(StrokeSamplePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.brush != widget.brush ||
        oldWidget.tone != widget.tone ||
        oldWidget.stamp != widget.stamp ||
        oldWidget.color != widget.color) {
      unawaited(_refresh());
    }
  }

  @override
  void dispose() {
    _revision++;
    _sample?.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final revision = ++_revision;
    try {
      final next = await SharedAssetCardPreview.render(
        brush: widget.brush,
        tone: widget.tone,
        stamp: widget.stamp,
        color: widget.color,
        width: _rasterWidth,
      );
      if (!mounted || revision != _revision) {
        next.dispose();
        return;
      }
      setState(() {
        _sample?.dispose();
        _sample = next;
      });
    } catch (_) {
      // An unreadable user texture must not break the tool list.
      if (mounted && revision == _revision) {
        setState(() {
          _sample?.dispose();
          _sample = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 見本の紙：パネルの淡い面。描く色がその面と見分けにくいとき（暗い
    // テーマで黒のペン）は、反対の明るさの面（inverseSurface）にする
    // （以前は暗いテーマで黒い線が暗い面に溶け、見本が見えなかった）。
    var paper = scheme.surfaceContainerLow;
    final ink = Color.alphaBlend(widget.color, paper);
    if (_contrast(ink, paper) < 2.5) paper = scheme.inverseSurface;
    // 枠線はレイアウトに影響させない：Containerのborderで付けると
    // 枠の分だけ高さが増え（18→20px）、幅固定では見本が2px狭くなった。
    // 見本の上に重ねて描く。
    return Semantics(
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Stack(
          children: [
            SizedBox(
              key: ValueKey(
                widget.brush?.id ?? widget.tone?.id ?? widget.stamp?.id,
              ),
              height: widget.height,
              child: ColoredBox(
                color: paper,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth.isFinite &&
                        constraints.maxWidth > 0) {
                      // 60px刻みに丸めて、ドック幅の微調整のたびに
                      // 描き直さないようにする。
                      final wanted =
                          ((48 * constraints.maxWidth / widget.height) / 60)
                              .round()
                              .clamp(4, 16) *
                          60;
                      if (wanted != _rasterWidth && !_widthCheckScheduled) {
                        _widthCheckScheduled = true;
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          _widthCheckScheduled = false;
                          if (!mounted || wanted == _rasterWidth) return;
                          _rasterWidth = wanted;
                          _refresh();
                        });
                      }
                    }
                    return _sample == null
                        ? const SizedBox.expand()
                        : RawImage(
                            image: _sample,
                            width: constraints.maxWidth.isFinite
                                ? constraints.maxWidth
                                : null,
                            height: widget.height,
                            // ラスタ自体を表示枠の縦横比で描くので、
                            // fillでも線は歪まず枠いっぱいに伸びる。
                            fit: BoxFit.fill,
                            // The 240px raster is normally shrunk into a narrow
                            // dock. Smooth resampling must preserve the diffuse
                            // edge of airbrush and blur presets instead of turning
                            // their soft halo into jagged opaque-looking pixels.
                            // Pixel-art brushes, stamps and dot-grid tones must
                            // remain crisp; soften only continuous-color samples.
                            filterQuality:
                                (widget.brush?.pixelMode ?? false) ||
                                    (widget.stamp?.pixelMode ?? false) ||
                                    (widget.tone?.name.startsWith('ピクセル') ??
                                        false)
                                ? FilterQuality.none
                                : FilterQuality.high,
                          );
                  },
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 2色の明るさの比（WCAGのコントラスト比、1〜21）。
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
