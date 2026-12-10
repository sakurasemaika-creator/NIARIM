import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../services/autosave_service.dart';
import '../services/project_service.dart';
import '../utils/save_failure.dart';

/// 背景の保存（作品ファイルの自動書き込み・自動保存）の失敗を、どの画面に
/// いても知らせる。以前は失敗を握り潰していたので、容量不足などで保存
/// できていないことに気づけなかった。
///
/// 編集のたびに保存が走るため、失敗が続いても知らせは[_quiet]の間は
/// 繰り返さない（直近の失敗の通し番号で、同じ失敗は一度だけ）。
class SaveFailureNotice extends StatefulWidget {
  const SaveFailureNotice({super.key, required this.child});

  final Widget child;

  @override
  State<SaveFailureNotice> createState() => _SaveFailureNoticeState();
}

class _SaveFailureNoticeState extends State<SaveFailureNotice> {
  static const _quiet = Duration(minutes: 1);

  ProjectService? _projects;
  AutosaveService? _autosaves;
  int _shownProjectSerial = 0;
  int _shownAutosaveSerial = 0;
  DateTime? _lastShownAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final projects = context.read<ProjectService?>();
    if (!identical(projects, _projects)) {
      _projects?.removeListener(_check);
      _projects = projects;
      // 組み込む前からの失敗は知らせない（起動直後に古い失敗を出さない）。
      _shownProjectSerial = projects?.lastSaveFailure?.serial ?? 0;
      _projects?.addListener(_check);
    }
    final autosaves = context.read<AutosaveService?>();
    if (!identical(autosaves, _autosaves)) {
      _autosaves?.removeListener(_check);
      _autosaves = autosaves;
      _shownAutosaveSerial = autosaves?.lastSaveFailure?.serial ?? 0;
      _autosaves?.addListener(_check);
    }
  }

  @override
  void dispose() {
    _projects?.removeListener(_check);
    _autosaves?.removeListener(_check);
    super.dispose();
  }

  void _check() {
    final projectFailure = _projects?.lastSaveFailure;
    final autosaveFailure = _autosaves?.lastSaveFailure;
    SaveFailure? fresh;
    if (projectFailure != null &&
        projectFailure.serial != _shownProjectSerial) {
      _shownProjectSerial = projectFailure.serial;
      fresh = projectFailure;
    }
    if (autosaveFailure != null &&
        autosaveFailure.serial != _shownAutosaveSerial) {
      _shownAutosaveSerial = autosaveFailure.serial;
      fresh ??= autosaveFailure;
    }
    if (fresh == null || !mounted) return;
    final now = DateTime.now();
    if (_lastShownAt != null && now.difference(_lastShownAt!) < _quiet) {
      return;
    }
    _lastShownAt = now;
    final failure = fresh;
    // 保存の失敗は描画の途中で知らされることもあるので、次のフレームで出す。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          key: const ValueKey('saveFailureNotice'),
          content: Text(
            failure.isNoSpace
                ? l10n.projectSaveFailedNoSpace
                : l10n.projectSaveFailedNotice,
          ),
          persist: false,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
