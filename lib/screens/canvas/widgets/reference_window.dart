import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/font_fallback.dart';
import '../../../l10n/app_localizations.dart';
import '../../../services/theme_service.dart';
import '../../../utils/app_error_reporter.dart';
import '../../../widgets/docked_panel_scope.dart';
import '../../../widgets/drag_handle_bar.dart';
import '../../../widgets/fit_or_hide_title.dart';
import '../../../widgets/icon_notice.dart';
import '../../../widgets/resize_corner_glyph.dart';

/// Owns the image for the canvas session. Dock moves and folds may rebuild the
/// view while the picker is still open.
class ReferenceImageController extends ChangeNotifier {
  Uint8List? _bytes;
  bool _loading = false;
  bool _loadFailed = false;
  bool _disposed = false;

  Future<void> pickImage() async {
    if (_loading || _disposed) return;
    _loading = true;
    _loadFailed = false;
    notifyListeners();
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (result == null || result.files.isEmpty || _disposed) return;
      final picked = result.files.first;
      var bytes = picked.bytes;
      if (bytes == null && picked.path != null) {
        bytes = await File(picked.path!).readAsBytes();
      }
      if (bytes == null || bytes.isEmpty) {
        _loadFailed = true;
        return;
      }
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
        if (!_disposed) _bytes = bytes;
      } finally {
        codec.dispose();
      }
    } catch (error, stack) {
      _loadFailed = true;
      AppErrorReporter.record(error, stack);
    } finally {
      _loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The desktop dock hosts the image area directly. The phone layout supplies
/// its own floating frame, with the same header as the focus window.
class ReferenceWindow extends StatefulWidget {
  const ReferenceWindow({
    super.key,
    required this.controller,
    required this.onClose,
  });

  final ReferenceImageController controller;
  final VoidCallback onClose;

  @override
  State<ReferenceWindow> createState() => _ReferenceWindowState();
}

class _ReferenceWindowState extends State<ReferenceWindow> {
  static const double _headerHeight = 48;

  Offset _position = const Offset(16, 72);
  Size _size = const Size(220, 240);

  /// Where a resize drag started, and the bottom-right corner it keeps.
  Offset? _resizeStartPointer;
  Size? _resizeStartSize;
  Offset? _resizeCorner;

  void _endResize() {
    _resizeStartPointer = null;
    _resizeStartSize = null;
    _resizeCorner = null;
  }

  @override
  Widget build(BuildContext context) {
    final docked = DockedPanelScope.of(context);
    final l10n = AppLocalizations.of(context)!;
    final theme = context.watch<ThemeService>().current;
    final scheme = Theme.of(context).colorScheme;
    final controller = widget.controller;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final bytes = controller._bytes;
        Widget? errorNotice() => controller._loadFailed
            ? Padding(
                padding: const EdgeInsets.all(6),
                child: IconNotice.caution(
                  l10n.thumbnailImageLoadFailed,
                  fontSize: 12,
                  liveRegion: true,
                ),
              )
            : null;
        final content = ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: SizedBox.expand(
            child: controller._loading
                ? const Center(child: CircularProgressIndicator())
                : bytes == null
                ? Center(
                    child: TextButton.icon(
                      onPressed: controller.pickImage,
                      icon: const Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 18,
                      ),
                      label: Text(
                        l10n.referenceWindowSelectImageButton,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  )
                : InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 6,
                    child: SizedBox.expand(
                      child: Image.memory(
                        bytes,
                        key: const ValueKey('referenceImage'),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
          ),
        );

        if (docked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (bytes != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: l10n.referenceWindowSelectImageButton,
                    visualDensity: VisualDensity.compact,
                    onPressed: controller._loading
                        ? null
                        : controller.pickImage,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                  ),
                ),
              ?errorNotice(),
              Expanded(child: content),
            ],
          );
        }

        // The same header as the focus window and the floating preview:
        // resize at the left end (drag left or up to grow; the bottom-right
        // corner stays), the title over the drag handle in the middle (drag
        // it to move the window), then choose an image and close.
        final controlWidth = _size.width < 240
            ? 36.0
            : _size.width < 300
            ? 42.0
            : 48.0;
        Widget headerButton({
          Key? key,
          required String tooltip,
          required IconData icon,
          required VoidCallback? onPressed,
        }) => SizedBox(
          width: controlWidth,
          height: _headerHeight,
          child: IconButton(
            key: key,
            tooltip: tooltip,
            constraints: BoxConstraints.tightFor(
              width: controlWidth,
              height: _headerHeight,
            ),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            icon: Icon(icon, size: 18, color: theme.menuTextColor),
            onPressed: onPressed,
          ),
        );
        final header = ColoredBox(
          color: theme.menuBgColor,
          child: SizedBox(
            height: _headerHeight,
            child: Row(
              children: [
                SizedBox(
                  width: controlWidth,
                  height: _headerHeight,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.resizeUpLeft,
                    child: GestureDetector(
                      key: const ValueKey('referenceWindowResize'),
                      behavior: HitTestBehavior.opaque,
                      dragStartBehavior: DragStartBehavior.down,
                      onPanStart: (d) {
                        _resizeStartPointer = d.globalPosition;
                        _resizeStartSize = _size;
                        _resizeCorner =
                            _position + _size.bottomRight(Offset.zero);
                      },
                      onPanUpdate: (d) {
                        final start = _resizeStartPointer;
                        final startSize = _resizeStartSize;
                        final corner = _resizeCorner;
                        if (start == null ||
                            startSize == null ||
                            corner == null) {
                          return;
                        }
                        final moved = d.globalPosition - start;
                        setState(() {
                          _size = Size(
                            (startSize.width - moved.dx).clamp(160.0, 520.0),
                            (startSize.height - moved.dy).clamp(140.0, 520.0),
                          );
                          _position = corner - _size.bottomRight(Offset.zero);
                        });
                      },
                      onPanEnd: (_) => _endResize(),
                      onPanCancel: _endResize,
                      child: Center(
                        child: ResizeCornerGlyph(
                          color: theme.menuTextColor.withValues(alpha: 0.62),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: GestureDetector(
                      key: const ValueKey('referenceWindowMove'),
                      behavior: HitTestBehavior.opaque,
                      onPanUpdate: (d) => setState(() => _position += d.delta),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // A title that does not fit is not shown.
                          DefaultTextStyle.merge(
                            textAlign: TextAlign.center,
                            style: localizedHeadingStyle(
                              context,
                              TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.menuTextColor,
                              ),
                            ),
                            child: FitOrHideTitle(l10n.referenceWindowTitle),
                          ),
                          const SizedBox(height: 2),
                          const Center(
                            child: SizedBox(
                              width: DragHandleBar.barWidth,
                              height: 6,
                              child: DragHandleBar(gap: 1),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                headerButton(
                  tooltip: l10n.referenceWindowSelectImageButton,
                  icon: Icons.add_photo_alternate_outlined,
                  onPressed: controller._loading ? null : controller.pickImage,
                ),
                headerButton(
                  key: const ValueKey('referenceWindowClose'),
                  tooltip: l10n.commonClose,
                  icon: Icons.close,
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
        );
        return Positioned(
          key: const ValueKey('referenceFloatingWindow'),
          left: _position.dx,
          top: _position.dy,
          child: Material(
            elevation: 0,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            color: theme.panelBgColor,
            child: SizedBox(
              width: _size.width,
              height: _size.height,
              child: Column(
                children: [
                  header,
                  ?errorNotice(),
                  Expanded(child: content),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
