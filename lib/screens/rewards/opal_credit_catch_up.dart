import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/opal_gifts.dart';
import '../../services/community_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/opal_credit_journal.dart';
import '../../utils/app_locale.dart';
import 'opal_earned_dialog.dart';

/// Announces Opals that reached the wallet without an answer the app could
/// show at once (a rewarded ad Google confirmed after its screen was left, a
/// claim whose answer was lost, a claim made on another device). The reasons
/// come from the coin history; [OpalCreditJournal] makes sure no entry is
/// announced twice on this device.
///
/// It looks at the history when the Opals screen opens, when the wallet may
/// have changed ([opalWalletRevision]), when the journal asks for another
/// look, when the app comes back to the front, and when the screen is in
/// front again after a dialog or page covered it while there was something
/// to announce.
class OpalCreditCatchUp extends StatefulWidget {
  const OpalCreditCatchUp({super.key, required this.child});

  final Widget child;

  @override
  State<OpalCreditCatchUp> createState() => _OpalCreditCatchUpState();
}

class _OpalCreditCatchUpState extends State<OpalCreditCatchUp>
    with WidgetsBindingObserver {
  final _journal = OpalCreditJournal.instance;
  GoogleAuthService? _auth;
  String? _account;
  bool _scheduled = false;
  bool _looking = false;
  bool _again = false;

  /// Something to announce waited for this screen to be in front.
  bool _waitingForFront = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    opalWalletRevision.addListener(_schedule);
    _journal.lookAgain.addListener(_schedule);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.read<GoogleAuthService>();
    if (!identical(auth, _auth)) {
      _auth?.removeListener(_onAccountChanged);
      _auth = auth..addListener(_onAccountChanged);
      _account = auth.account?.id;
      _schedule();
    }
    // Depends on whether the screen is in front, so this runs again when a
    // dialog or page above it is closed.
    final inFront = ModalRoute.isCurrentOf(context) ?? true;
    if (inFront && _waitingForFront) {
      _waitingForFront = false;
      _schedule();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    opalWalletRevision.removeListener(_schedule);
    _journal.lookAgain.removeListener(_schedule);
    _auth?.removeListener(_onAccountChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _schedule();
  }

  void _onAccountChanged() {
    final id = _auth?.account?.id;
    if (id == _account) return;
    _account = id;
    _waitingForFront = false;
    _schedule();
  }

  /// Several reasons to look in the same moment make one look.
  void _schedule() {
    if (!mounted || _scheduled) return;
    _scheduled = true;
    scheduleMicrotask(() {
      _scheduled = false;
      if (mounted) unawaited(_look());
    });
  }

  bool _inFront() => mounted && (ModalRoute.isCurrentOf(context) ?? true);

  Future<void> _look() async {
    if (_looking) {
      _again = true;
      return;
    }
    final account = _auth?.account?.id;
    final api = context.read<CommunityService>().api;
    if (account == null || api == null) return;
    _looking = true;
    try {
      final credits = await _journal.catchUp(
        accountId: account,
        fetch: ({String? cursor, int limit = OpalCreditJournal.pageSize}) =>
            api.myCoinHistory(cursor: cursor, limit: limit),
        canAnnounce: () {
          final ok =
              _inFront() &&
              _auth?.account?.id == account &&
              identical(context.read<CommunityService>().api, api);
          if (!ok && mounted && _auth?.account?.id == account) {
            _waitingForFront = true;
          }
          return ok;
        },
      );
      if (credits.isEmpty || !mounted) return;
      final l10n = appLocalizationsOf(context);
      unawaited(
        showOpalEarnedDialog(
          context,
          owner: account,
          credits: [
            for (final credit in credits)
              OpalCredit(
                reason: OpalCreditReasons.fromHistory(l10n, credit),
                coins: credit.coins,
              ),
          ],
        ),
      );
    } finally {
      _looking = false;
      if (_again) {
        _again = false;
        _schedule();
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
