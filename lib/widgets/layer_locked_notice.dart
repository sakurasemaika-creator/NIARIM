import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'app_toast_messenger.dart';
import 'keep_together_text.dart';

class _LayerLockedNoticeKey extends UniqueKey {}

/// Says that the layer is locked, each time a locked layer is drawn on or
/// filtered. The previous one of these notices is withdrawn first (shown or
/// waiting), but another feature's notice (an "Undo" and the like) is left
/// alone.
///
/// With [material] it says instead that a timeline material's layer is
/// edited in the timeline, and with [text] that a text placed with the text
/// tool is edited with the text tool. With [opacity] it says that the
/// layer's opacity is locked, so Transparency from Brightness (which only
/// changes opacity) cannot be used.
void showLayerLockedNotice(
  BuildContext context, {
  bool material = false,
  bool text = false,
  bool opacity = false,
}) {
  final messenger = ScaffoldMessenger.of(context);
  if (messenger is AppToastMessengerState) {
    messenger.withdrawSnackBars(
      (snackBar) => snackBar.key is _LayerLockedNoticeKey,
    );
  }
  messenger.showSnackBar(
    SnackBar(
      key: _LayerLockedNoticeKey(),
      // Korean words are kept together (Flutter breaks Hangul anywhere).
      content: messageText(
        material
            ? AppLocalizations.of(context)!.canvasMaterialLayerNotice
            : text
            ? AppLocalizations.of(context)!.canvasTextLayerNotice
            : opacity
            ? AppLocalizations.of(
                context,
              )!.layerPanelBrightnessToAlphaOpacityLocked
            : AppLocalizations.of(context)!.canvasLayerLockedNotice,
      ),
      duration: const Duration(seconds: 3),
    ),
  );
}
