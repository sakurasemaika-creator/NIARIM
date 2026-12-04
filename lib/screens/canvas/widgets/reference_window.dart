import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/theme_service.dart';
import '../../../utils/app_error_reporter.dart';
import '../../../widgets/docked_panel_scope.dart';
import '../../../widgets/floating_window_header.dart';
import '../../../widgets/icon_notice.dart';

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
  Offset _position = const Offset(16, 72);
  // Wide enough for the title beside 48px resize, image and close buttons.
  Size _size = const Size(264, 240);

  /// The size when a resize drag started, and the bottom-right corner it
  /// keeps.
  Size? _resizeStartSize;
  Offset? _resizeCorner;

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
                  FloatingWindowHeader.minWidthFor(actionCount: 1),
                  520.0,
                ),
                (startSize.height - moved.dy).clamp(140.0, 520.0),
              );
              _position = corner - _size.bottomRight(Offset.zero);
            });
          },
          actions: [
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
