import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/screen_time.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/screen_time_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/motion.dart';

/// Digital-wellbeing card: today's screen time on this phone, the biggest
/// apps, and a daily limit. Data comes only from Android UsageStats after
/// the user grants usage access; everything stays on the device.
class ScreenTimeCard extends ConsumerStatefulWidget {
  final int index;
  const ScreenTimeCard({super.key, this.index = 14});

  @override
  ConsumerState<ScreenTimeCard> createState() => _ScreenTimeCardState();
}

class _ScreenTimeCardState extends ConsumerState<ScreenTimeCard> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(usageStatsProvider.notifier).refresh());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from Android's usage-access switch: re-read immediately.
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(ref.read(usageStatsProvider.notifier).refresh());
    }
  }

  Future<void> _toggle(bool enabled) async {
    final prefs = ref.read(screenTimePrefsProvider);
    ref.read(screenTimePrefsProvider.notifier).set(prefs.copyWith(enabled: enabled));
    final snap = await ref.read(usageStatsProvider.notifier).refresh();
    if (enabled && snap.status == ScreenTimeStatus.denied && mounted) {
      await ref.read(usageStatsProvider.notifier).openSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final arabic = l10n.locale.languageCode == 'ar';
    final prefs = ref.watch(screenTimePrefsProvider);
    final snap = ref.watch(usageStatsProvider);
    String fmt(Duration d) => formatScreenDuration(d, arabic: arabic);
    final limit = Duration(minutes: prefs.limitMinutes);
    final over = snap != null && snap.isOverLimit(prefs.limitMinutes);

    return SectionCard(
      index: widget.index,
      title: l10n.get('screenTimeTitle'),
      subtitle: l10n.get('screenTimeSub'),
      illustration: AnimatedEmoji('📱', motion: EmojiMotion.wiggle, size: 40, active: prefs.enabled),
      color: CategoryColors.knowledge,
      paper: PaperKind.dots,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CheckRow(
            emoji: '📱',
            color: CategoryColors.knowledge,
            label: l10n.get('screenTimeToggle'),
            checked: prefs.enabled,
            onTap: () => _toggle(!prefs.enabled),
          ),
          const SizedBox(height: 10),
          if (!prefs.enabled)
            Text(l10n.get('screenTimeOff'), style: context.text.bodyMedium?.copyWith(color: p.muted))
          else if (snap == null)
            Row(children: [
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Expanded(child: Text(l10n.get('screenTimeReading'), style: context.text.bodyMedium?.copyWith(color: p.muted))),
            ])
          else if (snap.status == ScreenTimeStatus.denied) ...[
            Text(l10n.get('screenTimeDenied'), style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.4)),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () => ref.read(usageStatsProvider.notifier).openSettings(),
              child: Text(l10n.get('screenTimeAllow')),
            ),
          ] else if (snap.status == ScreenTimeStatus.unsupported)
            Text(l10n.get('screenTimeUnsupported'), style: context.text.bodyMedium?.copyWith(color: p.muted))
          else if (snap.status != ScreenTimeStatus.ready) ...[
            Text(l10n.get('screenTimeUnavailable'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => ref.read(usageStatsProvider.notifier).refresh(),
                child: Text(l10n.get('screenTimeRefresh')),
              ),
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(fmt(snap.total), style: context.text.displaySmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '${l10n.get('screenTimeToday')} · ${l10n.fmt('screenTimeLimit', {'t': fmt(limit)})}',
                    style: context.text.titleMedium?.copyWith(color: p.muted, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              over ? l10n.get('screenTimeMuch') : l10n.get('screenTimeOk'),
              style: context.text.titleMedium?.copyWith(
                color: over ? p.margin : p.pen,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
            if (snap.apps.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(l10n.get('screenTimeTopToday'), style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              for (final app in snap.apps.take(3))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Expanded(child: Text(app.displayName, style: context.text.bodyLarge?.copyWith(color: p.ink))),
                    Text(fmt(app.foreground), style: context.text.bodyLarge?.copyWith(color: p.muted, fontWeight: FontWeight.w700)),
                  ]),
                ),
            ],
          ],
          if (prefs.enabled) ...[
            const SizedBox(height: 14),
            Text(l10n.get('screenTimeLimitLabel'), style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in const [120, 240, 360])
                  TapScale(
                    onTap: () {
                      final cur = ref.read(screenTimePrefsProvider);
                      ref.read(screenTimePrefsProvider.notifier).set(cur.copyWith(limitMinutes: minutes));
                    },
                    child: SketchBorder(
                      color: CategoryColors.knowledge,
                      seed: minutes,
                      fill: prefs.limitMinutes == minutes
                          ? CategoryColors.knowledge.withValues(alpha: 0.18)
                          : p.card,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      child: Text(fmt(Duration(minutes: minutes)),
                          style: context.text.labelLarge?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => ref.read(usageStatsProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(l10n.get('screenTimeRefresh')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
