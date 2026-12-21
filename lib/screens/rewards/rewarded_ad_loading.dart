import 'dart:async';

import 'package:flutter/material.dart';

import '../../utils/app_locale.dart';
import '../../widgets/keep_together_text.dart';

/// Handle for one rewarded-ad load shown behind
/// [showRewardedAdLoading]. The load task checks [isCancelled] after any
/// await that precedes the ad itself (the server session request), passes
/// [cancelSignal] to the ad service so a load in progress ends at once,
/// and calls [dismiss] when the ad takes the screen.
class RewardedAdLoadingHandle {
  RewardedAdLoadingHandle._(this._dismiss);

  final void Function() _dismiss;
  final Completer<void> _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;

  /// Completes when the viewer taps Cancel (or presses back).
  Future<void> get cancelSignal => _cancelled.future;

  void _cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  /// Takes the loading screen away because the ad is showing. Cancelling
  /// is no longer possible after this.
  void dismiss() => _dismiss();
}

/// Runs [task] (server session request, then the ad load) behind a
/// full-screen "loading the ad" screen with a Cancel button, so a slow
/// load never looks like a frozen button. Returns the task's result, or
/// null when the viewer cancelled; the task itself is told through the
/// handle and must not show the ad after a cancel. Errors from the task
/// are rethrown after the loading screen is taken away.
Future<T?> showRewardedAdLoading<T>(
  BuildContext context,
  Future<T> Function(RewardedAdLoadingHandle handle) task,
) async {
  BuildContext? dialogContext;
  var dialogOpen = false;
  void closeDialog() {
    if (!dialogOpen) return;
    dialogOpen = false;
    final target = dialogContext;
    if (target != null && target.mounted) {
      // PopScope(canPop: false) only guards the viewer's back button;
      // Navigator.pop() is refused by it too, which left this screen up
      // forever (the spinner never settled and the ad flow hung behind
      // it). Remove the route directly: taking the loading screen away
      // is the app's own decision, not a viewer dismissal.
      final route = ModalRoute.of(target);
      if (route != null) {
        Navigator.of(target).removeRoute(route);
      } else {
        Navigator.of(target).pop();
      }
    }
  }

  late final RewardedAdLoadingHandle handle;
  handle = RewardedAdLoadingHandle._(closeDialog);
  dialogOpen = true;
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (dialogCtx) {
        dialogContext = dialogCtx;
        return _RewardedAdLoadingScreen(
          onCancel: () {
            handle._cancel();
            closeDialog();
          },
        );
      },
    ).whenComplete(() => dialogOpen = false),
  );
  // The dialog route must exist before a fast task can dismiss it.
  await Future<void>.delayed(Duration.zero);
  try {
    final result = await Future.any<T?>([
      task(handle),
      handle.cancelSignal.then<T?>((_) => null),
    ]);
    closeDialog();
    return handle.isCancelled ? null : result;
  } catch (_) {
    closeDialog();
    if (handle.isCancelled) return null;
    rethrow;
  }
}

class _RewardedAdLoadingScreen extends StatelessWidget {
  const _RewardedAdLoadingScreen({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = appLocalizationsOf(context);
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onCancel();
      },
      child: Dialog.fullscreen(
        backgroundColor: theme.colorScheme.surface,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                    const SizedBox(height: 28),
                    Semantics(
                      liveRegion: true,
                      child: wordsText(
                        context,
                        l10n.rewardedAdLoadingTitle,
                        key: const Key('rewardedAdLoadingTitle'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    wordsText(
                      context,
                      l10n.rewardedAdLoadingBody,
                      key: const Key('rewardedAdLoadingBody'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 32),
                    OutlinedButton(
                      key: const Key('rewardedAdLoadingCancel'),
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(180, 48),
                      ),
                      child: Text(l10n.commonCancel),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
