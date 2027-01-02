import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/family/family.dart';
import '../../data/quran/quran_text.dart' show arabicDigits;
import '../../l10n/app_localizations.dart';
import '../../logic/coach_look.dart';
import '../../theme/app_palette.dart';
import '../illustrations/figures.dart' show FigureStyle;
import '../quran/halaqa_room.dart';
import '../sky/sky_strip.dart' show coachFigure;

const _read = Color(0xFF4F8F6E);

// the labels are cream paper by night too, so their ink stays the day's
const _ink = Color(0xFF2A3350), _pencil = Color(0xFF6B5F4E);

/// The khatma as a halaqa in the room: the family or the friends sitting on
/// the rug round the mushaf, each reading, with their name and part on a
/// small paper label. You sit at the front. A free place is a quiet cushion
/// that opens an invite.
class KhatmaCircle extends ConsumerWidget {
  final FamilyState state;
  final VoidCallback? onInvite;
  final int hour;
  const KhatmaCircle({super.key, required this.state, this.onInvite, this.hour = 16});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final me = state.myId;
    // in the mosque you look as you do in your own room
    final own = HalaqaSetting.of(context) == null ? null : coachFigure(ref);
    final people = [...state.members.where((m) => m.userId == me), ...state.members.where((m) => m.userId != me)];
    // an odd number of places, so nobody sits right in front of another
    var n = (people.length + 1).clamp(5, 11);
    if (n.isEven) n++;
    String num(int v) => l10n.isRtl ? arabicDigits(v) : '$v';
    final small = context.text.labelSmall?.copyWith(height: 1.1, fontSize: 10.5);
    final sitting = [
      for (final (k, m) in people.indexed)
        () {
          final parts = state.khatma.takenBy(m.userId);
          final reading = parts.where((j) => state.khatma.of(j)?.done != true).toList();
          final done = parts.length - reading.length;
          final (style, look) = m.userId == me && own != null ? (own, CoachLook(age: own == FigureStyle.kid ? CoachAge.kid : CoachAge.grown)) : figureOfAvatar(m.avatar, m.userId.hashCode + k);
          final name = m.userId == me ? l10n.get('khatmaSeatYou') : m.name;
          final what = reading.isNotEmpty
              ? Text(l10n.fmt('khatmaSeatReading', {'n': num(reading.first)}), style: small?.copyWith(color: _pencil))
              : done > 0
                  ? Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.check_rounded, size: 11, color: _read), Text(num(done), style: small?.copyWith(color: _read, fontWeight: FontWeight.w700))])
                  : Text(l10n.get('khatmaSeatNone'), style: small?.copyWith(color: _pencil));
          return HalaqaPerson(
            style: style,
            look: look,
            you: m.userId == me,
            lit: reading.isNotEmpty,
            label: _Tag(children: [
              Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: small?.copyWith(color: _ink, fontWeight: FontWeight.w700))),
              Text(' · ', style: small?.copyWith(color: _pencil)),
              what,
            ]),
          );
        }(),
    ];
    return LayoutBuilder(
      builder: (context, box) => Semantics(
        container: true,
        label: l10n.fmt('khatmaCircleLabel', {'n': people.length}),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: HalaqaRoomScene(people: sitting, places: n, hour: hour, width: math.min(box.maxWidth, 380), onEmpty: onInvite == null ? null : (_) => onInvite!(), emptyLabel: l10n.get('khatmaSeatEmpty')),
        ),
      ),
    );
  }
}

/// A small paper label: a name and what they read, on one line.
class _Tag extends StatelessWidget {
  final List<Widget> children;
  const _Tag({required this.children});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xF2FFFBF2),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0x554A3A2A)),
          boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 2, offset: Offset(0, 1))],
        ),
        // a long name or another language shrinks to fit its place on the rug
        child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: children)),
      );
}
