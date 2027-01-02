import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../screens/dashboard_screen.dart' show overviewModeProvider;
import '../../screens/room_home.dart' show dayListProvider, roomPageProvider;
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../journal/doodle_icons.dart';
import '../ui/crayon.dart';
import '../ui/motion.dart';
import '../journal/paper.dart';
import 'notebook.dart';

/// The ways to look at the day.
enum DayLook {
  book(Icons.menu_book_rounded, 'lookBook', Color(0xFFE9A93C)),
  room(Icons.chair_rounded, 'lookRoom', Color(0xFFD98A86)),
  line(Icons.timeline_rounded, 'viewLine', Color(0xFF6BAA8A)),
  cards(Icons.grid_view_rounded, 'viewCards', Color(0xFF5B9FCB)),
  full(Icons.view_agenda_outlined, 'lookFull', Color(0xFF9A8FCB));

  final IconData icon;
  final String label;
  final Color patch;
  const DayLook(this.icon, this.label, this.patch);
}

/// All the ways to look at the day, each drawn with its name under it, in the
/// same place on every one of them. [now] is the one that's open; null on
/// the first room, kept for whoever had chosen it. A child's room is their
/// own, without the notebook.
class DayLooks extends ConsumerWidget {
  final DayLook? now;

  /// After a look is chosen, as when they are shown on a slip of their own.
  final VoidCallback? onPicked;
  const DayLooks({super.key, required this.now, this.onPicked});

  static void go(WidgetRef ref, DayLook to) {
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.page);
    if (to == DayLook.book || to == DayLook.room) {
      ref.read(roomPageProvider.notifier).state = to.name;
      ref.read(dayListProvider.notifier).state = false;
      return;
    }
    ref.read(overviewModeProvider.notifier).state = to.name;
    Hive.box('settings').put('overviewMode', to.name);
    ref.read(dayListProvider.notifier).state = true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), rtl = Directionality.of(context) == TextDirection.rtl;
    final looks = ref.watch(userRoleProvider) == UserRole.child ? const [DayLook.room, DayLook.cards, DayLook.full] : DayLook.values;
    return Row(children: [
      for (final look in looks)
        Expanded(
          child: Semantics(
            button: true,
            selected: look == now,
            label: l10n.get(look.label),
            excludeSemantics: true,
            child: TapScale(
              onTap: look == now ? null : () {
                onPicked?.call();
                go(ref, look);
              },
              child: CustomPaint(
                painter: look == now ? SwashPainter(look.patch.withValues(alpha: 0.42), seed: look.index + 3, rtl: rtl) : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Doodle(look.icon, size: 20, color: look == now ? context.myInk : Color.lerp(look.patch, context.myInk, 0.45)!),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(l10n.get(look.label), style: context.text.labelLarge?.copyWith(color: context.myInk, height: 1.3, fontWeight: look == now ? FontWeight.w800 : FontWeight.w600)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// The ways to look at the day on a slip of paper, from the one small sign
/// on the day's page; the page itself stays quiet.
Future<void> showDayLooks(BuildContext context, {DayLook now = DayLook.book}) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheet) {
        final l10n = AppLocalizations.of(sheet), p = sheet.palette;
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          child: PaperBackground(
            margin: false,
            spacing: 30,
            child: SafeArea(
              top: false,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: Container(margin: const EdgeInsets.only(top: 10), width: 44, height: 4, decoration: BoxDecoration(color: p.muted.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(2)))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 10),
                  child: Text(l10n.get('dayLooksTitle'), style: sheet.text.headlineSmall?.copyWith(color: p.ink)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 22),
                  child: DayLooks(now: now, onPicked: () => Navigator.of(sheet).pop()),
                ),
              ]),
            ),
          ),
        );
      },
    );
