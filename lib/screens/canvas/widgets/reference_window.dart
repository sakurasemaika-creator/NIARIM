import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/theme_service.dart';
import '../../../utils/app_error_reporter.dart';
import '../../../utils/bounded_image_decode.dart';
import '../../../widgets/docked_panel_scope.dart';
import '../../../widgets/floating_window_header.dart';
import '../../../widgets/icon_notice.dart';

const int _maxReferenceFileBytes = 32 * 1024 * 1024;

/// Owns the image for the canvas session. Dock moves and folds may rebuild the
/// view while the picker is still open.
class ReferenceImageController extends ChangeNotifier {
  Uint8List? _bytes;
  bool _loading = false;
  bool _loadFailed = false;
  bool _disposed = false;

  /// 読み込みの回数。同じ画像をもう一度選んでも増えるので、見た目の
  /// 拡大・移動を新しい画像へ引き継がないための目印になる（同じ
  /// Uint8List の使い回しでは identical では見分けられない）。
  int _loadGeneration = 0;
  int get loadGeneration => _loadGeneration;

  Future<void> pickImage() async {
    if (_loading || _disposed) return;
    _loading = true;
    _loadFailed = false;
    notifyListeners();
    try {
      // No withData: the picker must not load a huge file into memory
      // before its size can be checked. The bytes are kept for display,
      // so they are capped tighter than a one-off import (the shared
      // asset card payload cap is the same 32 MiB).
      final result = await FilePicker.platform.pickFiles(type: FileType.image);
      if (result == null || result.files.isEmpty || _disposed) return;
      final picked = result.files.first;
      var bytes = picked.bytes;
      if (bytes == null && picked.path != null) {
        if (await File(picked.path!).length() > _maxReferenceFileBytes) {
          _loadFailed = true;
          return;
        }
        bytes = await File(picked.path!).readAsBytes();
      }
      if (bytes == null ||
          bytes.isEmpty ||
          bytes.length > _maxReferenceFileBytes) {
        _loadFailed = true;
        return;
      }
      // Validate at the reference bound: a dimension-bomb image is
      // scaled down for this check and for display (cacheWidth
      // below), never decoded at full size.
      final image = await decodeBoundedImage(
        bytes,
        ImageDecodeLimits.reference,
      );
      image.dispose();
      if (!_disposed) {
        _bytes = bytes;
        _loadGeneration++;
      }
    } catch (error, stack) {
      _loadFailed = true;
      AppErrorReporter.record(error, stack);
    } finally {
      _loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// 画像を外して空の状態に戻す。
  void clearImage() {
    if (_disposed || _bytes == null) return;
    _bytes = null;
    _loadFailed = false;
    notifyListeners();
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
  Offset _position = const Offset(16, 72);
  // Wide enough for the title beside 48px resize, three actions and close.
  Size _size = const Size(288, 240);

  /// The size when a resize drag started, and the bottom-right corner it
  /// keeps.
  Size? _resizeStartSize;
  Offset? _resizeCorner;

  /// The pan/zoom of the shown image. Kept here (not on the controller) so
  /// the header buttons can reset it.
  final _viewController = TransformationController();

  /// The image the view was last reset for, as the controller's load
  /// generation. A new image must not inherit the previous image's
  /// pan/zoom (the same bytes picked again still count as new).
  int _shownGeneration = 0;

  @override
  void dispose() {
    _viewController.dispose();
    super.dispose();
  }

  void _resetView() {
    _viewController.value = Matrix4.identity();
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
        // A newly picked image starts unzoomed; the previous image's
        // pan/zoom must not carry over to it.
        final generation = controller.loadGeneration;
        if (generation != _shownGeneration) {
          _shownGeneration = generation;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _viewController.value = Matrix4.identity();
          });
        }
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
                    transformationController: _viewController,
                    minScale: 0.5,
                    maxScale: 6,
                    child: SizedBox.expand(
                      child: Image.memory(
                        bytes,
                        key: const ValueKey('referenceImage'),
                        fit: BoxFit.contain,
                        // Display decode is bounded too, not just the
                        // validation decode above.
                        cacheWidth: ImageDecodeLimits.reference.maxEdge,
                        cacheHeight: ImageDecodeLimits.reference.maxEdge,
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: l10n.referenceWindowResetView,
                      onPressed: controller._loading ? null : _resetView,
                      icon: const Icon(Icons.restart_alt_outlined),
                    ),
                    IconButton(
                      tooltip: l10n.referenceWindowClearImage,
                      onPressed: controller._loading
                          ? null
                          : controller.clearImage,
                      icon: const Icon(Icons.hide_image_outlined),
                    ),
                    IconButton(
                      tooltip: l10n.referenceWindowSelectImageButton,
                      onPressed: controller._loading
                          ? null
                          : controller.pickImage,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                    ),
                  ],
                ),
              ?errorNotice(),
              Expanded(child: content),
            ],
          );
        }

        // The same header as the focus window and the floating preview.
        final header = FloatingWindowHeader(
          title: l10n.referenceWindowTitle,
          width: _size.width,
          background: theme.menuBgColor,
          foreground: theme.menuTextColor,
          resizeKey: const ValueKey('referenceWindowResize'),
          moveKey: const ValueKey('referenceWindowMove'),
          closeKey: const ValueKey('referenceWindowClose'),
          onMove: (delta) => setState(() => _position += delta),
          onResizeStart: () {
            _resizeStartSize = _size;
            _resizeCorner = _position + _size.bottomRight(Offset.zero);
          },
          onResize: (moved) {
            final startSize = _resizeStartSize;
            final corner = _resizeCorner;
            if (startSize == null || corner == null) return;
            setState(() {
              _size = Size(
                (startSize.width - moved.dx).clamp(
                  FloatingWindowHeader.minWidthFor(
                    actionCount: bytes == null ? 1 : 3,
                  ),
                  520.0,
                ),
                (startSize.height - moved.dy).clamp(140.0, 520.0),
              );
              _position = corner - _size.bottomRight(Offset.zero);
            });
          },
          actions: [
            if (bytes != null) ...[
              FloatingWindowAction(
                icon: Icons.restart_alt_outlined,
                tooltip: l10n.referenceWindowResetView,
                onPressed: controller._loading ? null : _resetView,
              ),
              FloatingWindowAction(
                icon: Icons.hide_image_outlined,
                tooltip: l10n.referenceWindowClearImage,
                onPressed: controller._loading ? null : controller.clearImage,
              ),
            ],
            FloatingWindowAction(
              icon: Icons.add_photo_alternate_outlined,
              tooltip: l10n.referenceWindowSelectImageButton,
              onPressed: controller._loading ? null : controller.pickImage,
            ),
          ],
          closeTooltip: l10n.commonClose,
          onClose: widget.onClose,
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
