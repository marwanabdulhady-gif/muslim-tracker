import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../l10n/app_localizations.dart';
import '../logic/kid_age.dart' show simpleLookProvider;
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../services/start_times.dart';
import '../theme/app_palette.dart';
import '../widgets/journal/cover.dart' show InkButton;
import '../widgets/room/pop_up.dart' show CoverFace;
import '../widgets/sky/page_air.dart' show Airy;

/// The shut notebook, up from the first moment while the rest of the app is
/// read behind it. The room has the same cover over it, and turns it: nothing
/// changes on the screen when one takes the other's place.
///
/// Reads the settings box only; nothing else is open yet.
class OpeningScreen extends ConsumerStatefulWidget {
  /// Starts reading everything else; called again when the user tries again.
  final Future<void> Function() load;
  final WidgetBuilder home;
  const OpeningScreen({super.key, required this.load, required this.home});

  @override
  ConsumerState<OpeningScreen> createState() => _OpeningScreenState();
}

class _OpeningScreenState extends ConsumerState<OpeningScreen> {
  bool _ready = false, _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    if (_covered) WidgetsBinding.instance.addPostFrameCallback((_) => OpeningCover.shown());
  }

  Future<void> _load() async {
    try {
      await widget.load();
      if (mounted) setState(() => _ready = true);
    } catch (e, s) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s, library: 'opening'));
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Whether what opens next has the cover over it: not a child's home, the
  /// simple one, or the sign-in of someone new, which start from clean paper.
  bool get _covered =>
      Hive.box('settings').get('onboarded', defaultValue: false) == true && ref.read(userRoleProvider) != UserRole.child && !ref.read(simpleLookProvider);

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.home(context);
    if (_failed) {
      return Scaffold(
        body: Center(
          child: InkButton(
            label: AppLocalizations.of(context).get('backupRetry'),
            onPressed: () {
              setState(() => _failed = false);
              unawaited(_load());
            },
          ),
        ),
      );
    }
    // the cover with the window's light on it, as on the home's own
    return Scaffold(body: _covered ? Airy(child: CoverFace(ref.watch(companionPrefsProvider).name)) : ColoredBox(color: context.palette.paper, child: const SizedBox.expand()));
  }
}

/// How long the cover has been up, so it isn't held again once the room is there.
abstract class OpeningCover {
  /// Long enough to see whose notebook it is.
  static const _least = Duration(milliseconds: 250);
  static Stopwatch? _up;

  static void shown() {
    _up ??= Stopwatch()..start();
    StartTimes.mark('cover');
  }

  /// How much longer the cover stays shut.
  static Duration get left {
    final up = _up?.elapsed ?? Duration.zero;
    return up >= _least ? Duration.zero : _least - up;
  }

  @visibleForTesting
  static void forget() => _up = null;
}
