import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/digital_wellbeing.dart';
import '../../providers/wellbeing_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';

/// Records how long the app itself was open — only while opted in.
///
/// Mounted once around the whole app. A session span is folded into the log
/// when the app leaves the foreground (paused/hidden/detached) or this
/// widget is disposed; [WellbeingNotifier.recordSpan] no-ops when the
/// feature is off, so nothing is measured for anyone who never opted in.
class WellbeingSessionRecorder extends ConsumerStatefulWidget {
  final Widget child;
  const WellbeingSessionRecorder({super.key, required this.child});

  @override
  ConsumerState<WellbeingSessionRecorder> createState() => _WellbeingSessionRecorderState();
}

class _WellbeingSessionRecorderState extends ConsumerState<WellbeingSessionRecorder> with WidgetsBindingObserver {
  DateTime? _sessionStart;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionStart = DateTime.now();
  }

  void _finishSession() {
    final start = _sessionStart;
    _sessionStart = null;
    if (start != null) ref.read(wellbeingProvider.notifier).recordSpan(start, DateTime.now());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _sessionStart ??= DateTime.now();
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _finishSession();
      case AppLifecycleState.inactive:
        break; // a permission dialog or call banner is not leaving
    }
  }

  @override
  void dispose() {
    _finishSession();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// «وقتي في كرّاستي» — a gentle sentence, never a chart or a score.
///
/// Adult-only, following the zakat/export/seasonal pattern in Settings: the
/// summary voice in `digital_wellbeing.dart` speaks to an adult woman, and a
/// child's notebook should never carry usage accounting at all.
class WellbeingCard extends ConsumerWidget {
  const WellbeingCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final state = ref.watch(wellbeingProvider);
    final ar = Localizations.localeOf(context).languageCode == 'ar';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l10n.get('wellbeingSwitch'),
                  style: context.text.titleMedium?.copyWith(color: p.ink)),
            ),
            Switch(
              value: state.enabled,
              activeThumbColor: p.accent,
              onChanged: (on) => ref.read(wellbeingProvider.notifier).setEnabled(on),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        if (state.enabled) ...[
          Text(wellbeingLine(state.summary(DateTime.now()), ar: ar),
              style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.5)),
          const SizedBox(height: AppSpace.xs),
          Text(wellbeingBreakOffer(ar: ar),
              style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),
          const SizedBox(height: AppSpace.sm),
        ],
        Text(l10n.get('wellbeingNote'),
            style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),
        if (!state.log.isEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => ref.read(wellbeingProvider.notifier).clearData(),
              icon: const Doodle(Icons.delete_outline_rounded, size: 18),
              label: Text(l10n.get('wellbeingClear')),
              style: TextButton.styleFrom(
                foregroundColor: p.margin,
                minimumSize: const Size(48, 48),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
