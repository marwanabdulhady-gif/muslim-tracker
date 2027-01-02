import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../factories/section_factory.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../logic/coach_look.dart';
import '../../logic/customs.dart';
import '../../logic/dialect_profile.dart';
import '../../logic/feast.dart';
import '../../logic/garden.dart' show GardenGlimpse;
import '../../logic/day_score.dart' show fardPrayers;
import '../../logic/prayer_schedule.dart';
import '../../logic/seasonal_resolver.dart' show SeasonalEvent;
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/garden_provider.dart';
import '../../screens/section_screen.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../ai/ai_widgets.dart' show moodForToday;
import '../garden/window_route.dart';
import '../illustrations/base.dart';
import '../illustrations/coach.dart';
import '../illustrations/coach_pose.dart' show coachLoop;
import '../illustrations/figures.dart' show FigureStyle;
import '../illustrations/flipbook.dart';
import '../illustrations/room.dart';
import '../illustrations/sheep.dart' show sheepWidth;
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import '../journal/sketch.dart';
import '../room/heritage_room.dart';
import '../sky/page_scene.dart' show CoachWhole, RoomStill;
import '../ui/motion.dart';
import '../ui/paper_button.dart';
import 'day_line_view.dart';
import 'overview.dart';

/// A corner of the room and the section of the day it stands for.
enum RoomCorner {
  prayer('prayer', 2.6, 7.2, CoachMood.pray, Rect.fromLTRB(20, 130, 140, 290)),
  reading('quran', 2.45, 4.45, CoachMood.read, Rect.fromLTRB(90, 60, 165, 235)),
  work('tasks', 3.0, 2.9, CoachMood.write, Rect.fromLTRB(170, 40, 262, 210), stands: true),
  water('water', 6.0, 2.9, CoachMood.water, Rect.fromLTRB(240, 80, 304, 235), stands: true),
  fitness('fitness', 7.5, 7.5, CoachMood.run, Rect.fromLTRB(110, 245, 250, 325), stands: true),
  rest('mood', 8.7, 1.5, CoachMood.tea, Rect.fromLTRB(290, 110, 356, 270), up: 0.9);

  final String section;
  final double x, y, up; // where the coach goes, and how high the seat is
  final CoachMood doing;
  final bool stands;
  final Rect hit;
  const RoomCorner(this.section, this.x, this.y, this.doing, this.hit, {this.up = 0, this.stands = false});

  Offset get spot => roomAt(x, y, up);

  /// What the coach does here now. Nobody drinks while the fast is on, and on
  /// rest days it all goes gently.
  CoachMood moodIn(Ambience around) => switch (this) {
        prayer when around.resting => CoachMood.dua,
        reading when around.resting => CoachMood.listen,
        fitness when around.resting => CoachMood.stretch,
        water when around.fasting => CoachMood.pour,
        rest when around.fasting => CoachMood.sleepy,
        _ => doing,
      };
}

/// Where the coach was last sent; null in the middle of the room.
final roomCornerProvider = StateProvider<RoomCorner?>((ref) => null);

/// The day as a room: each corner is a part of it, and the coach walks to the
/// one that's tapped. What hasn't got a corner is listed underneath.
class CoachRoom extends ConsumerWidget {
  final List<SectionDef> sections;
  const CoachRoom({super.key, required this.sections});

  static const _restOrder = [RoomCorner.rest, RoomCorner.water, RoomCorner.work, RoomCorner.fitness, RoomCorner.reading, RoomCorner.prayer];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final byId = {for (final s in sections) s.id: s};
    final around = ref.watch(ambienceProvider), resting = around.resting;
    final corners = [for (final c in resting ? _restOrder : RoomCorner.values) if (byId.containsKey(c.section)) c];
    var chosen = ref.watch(roomCornerProvider);
    if (!corners.contains(chosen)) chosen = null; // its habit was put away
    if (resting && corners.contains(RoomCorner.rest)) chosen ??= RoomCorner.rest;
    final def = byId[chosen?.section];
    void go(RoomCorner c) {
      HapticFeedback.selectionClick();
      ref.read(roomCornerProvider.notifier).state = c;
    }

    final data = ref.watch(dailyEntryProvider);
    final now = currentTime(ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: _Room(
            corner: chosen,
            corners: corners,
            onTap: go,
            around: around,
            now: now,
            lanterns: [for (final k in fardPrayers) data.prayerStatus[k]?.fard == true],
            water: data.waterIntake,
            work: byId['tasks']?.progress ?? 0,
            reading: byId['quran']?.progress ?? 0,
            garden: ref.watch(gardenGlimpseProvider),
            style: ref.watch(userRoleProvider) == UserRole.adultFemale ? FigureStyle.woman : FigureStyle.man,
            look: ref.watch(coachLookProvider),
            idle: around.eid && !resting ? CoachMood.gift : moodForToday(ref),
          ),
        ),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 24, 0, AppSpace.page, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedSize(
                duration: AppMotion.medium,
                curve: AppMotion.emphasized,
                alignment: Alignment.topCenter,
                child: def == null
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          feastLine(around.feast, AppLocalizations.of(context)) ?? AppLocalizations.of(context).get('roomHint', her: ref.watch(speaksToHerProvider)),
                          textAlign: TextAlign.center,
                          style: context.text.bodyMedium?.copyWith(color: p.muted),
                        ),
                      )
                    : Padding(padding: const EdgeInsets.only(bottom: 14), child: _Note(def: def, quiet: resting && chosen == RoomCorner.prayer)),
              ),
              LayoutBuilder(
                builder: (context, box) => Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: [
                    for (final c in corners)
                      SizedBox(
                        width: (box.maxWidth - 16) / 3,
                        child: _Tile(def: byId[c.section]!, chosen: c == chosen, seed: c.index, quiet: resting && (c == RoomCorner.prayer || c == RoomCorner.reading), onTap: () => go(c)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SectionDoors(sections: [for (final s in sections) if (!corners.any((c) => c.section == s.id)) s]),
      ],
    );
  }
}

/// The season in one line, in the words of the coach's people; null on
/// ordinary days.
String? feastLine(Feast f, AppLocalizations l) {
  final ar = l.locale.languageCode == 'ar', who = f.customs ?? Customs.of(Dialect.egyptian);
  if (f.sharing || (f.sheep != null && f.left == 0)) return ar ? who.wish : l.get('feastEid');
  if (f.sheep != null) {
    if (!ar) return l.fmt(f.left == 1 ? 'feastSheepOne' : 'feastSheep', {'n': '${f.left}'});
    return '${who.adha} ${switch (f.left) { 1 => 'بكرة', 2 => 'بعد يومين', <= 10 => 'بعد ${f.left} أيام', _ => 'بعد ${f.left} يوم' }}. الخروف يكبر كل يوم.';
  }
  if (f.event == SeasonalEvent.eidFitr) return ar ? '${who.wish}. على السفرة ${who.sweetName}.' : l.get('feastEid');
  if (f.ramadan) return ar ? 'اليوم ${f.day} من رمضان. كل يوم ينوّر فانوس.' : l.fmt('feastRamadan', {'n': '${f.day}'});
  return null;
}

/// What the day holds in the chosen corner, and the way into it.
class _Note extends ConsumerWidget {
  final SectionDef def;
  final bool quiet; // says something kind instead of the count
  const _Note({required this.def, this.quiet = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return SketchBorder(
      color: def.color,
      width: 1.8,
      seed: 31,
      fill: Color.alphaBlend(def.color.withValues(alpha: 0.1), p.card),
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(def.title, style: context.text.titleLarge?.copyWith(color: p.ink, height: 1.2)),
            const SizedBox(height: 2),
            InkText(quiet ? AppLocalizations.of(context).get('roomRestPrayer') : def.summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.3)),
          ]),
        ),
        const SizedBox(width: 10),
        Builder(
          builder: (context) => PaperButton(
            label: AppLocalizations.of(context).get('roomOpen', her: ref.watch(speaksToHerProvider)),
            color: def.color,
            filled: true,
            onTap: () {
              final box = context.findRenderObject() as RenderBox?;
              Navigator.of(context).push(ZoomRoute(
                origin: box == null ? Rect.zero : box.localToGlobal(Offset.zero) & box.size,
                builder: (_) => SectionScreen(initialId: def.id),
              ));
            },
          ),
        ),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  final SectionDef def;
  final bool chosen, quiet; // quiet: no count to live up to
  final int seed;
  final VoidCallback onTap;
  const _Tile({required this.def, required this.chosen, this.quiet = false, required this.seed, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette, done = (def.progress ?? 0) >= 1;
    return Semantics(
      button: true,
      selected: chosen,
      label: quiet ? def.title : '${def.title}: ${def.summary}',
      excludeSemantics: true,
      child: TapScale(
        onTap: onTap,
        child: SketchBorder(
          color: chosen ? def.color : p.border,
          width: chosen ? 2.4 : 1.4,
          seed: seed + 40,
          fill: chosen ? Color.alphaBlend(def.color.withValues(alpha: 0.18), p.card) : p.card,
          padding: const EdgeInsets.fromLTRB(6, 9, 6, 8),
          child: Column(children: [
            SketchRing(
              progress: quiet ? 0 : (def.progress ?? 0).clamp(0.0, 1.0),
              size: 58,
              stroke: 3,
              color: def.color,
              track: p.border.withValues(alpha: 0.5),
              seed: seed + 11,
              child: def.painter != null
                  ? Illustration(painter: def.painter!, color: def.color, size: 42, done: done, period: const Duration(seconds: 5))
                  : EmojiGlyph(def.emoji ?? '📝', size: 30),
            ),
            const SizedBox(height: 5),
            FittedBox(fit: BoxFit.scaleDown, child: Text(def.title, maxLines: 1, style: context.text.labelLarge?.copyWith(color: p.ink))),
          ]),
        ),
      ),
    );
  }
}

class _Room extends StatefulWidget {
  final RoomCorner? corner;
  final List<RoomCorner> corners;
  final ValueChanged<RoomCorner> onTap;
  final Ambience around;
  final DateTime now;
  final List<bool> lanterns;
  final int water;
  final double work, reading;
  final GardenGlimpse? garden;
  final FigureStyle style;
  final CoachLook look;
  final CoachMood idle;
  const _Room({
    required this.corner,
    required this.corners,
    required this.onTap,
    required this.around,
    required this.now,
    required this.lanterns,
    required this.water,
    required this.work,
    required this.reading,
    required this.garden,
    required this.style,
    required this.look,
    required this.idle,
  });

  @override
  State<_Room> createState() => _RoomState();
}

class _RoomState extends State<_Room> with SingleTickerProviderStateMixin, FlipbookState {
  static final _middle = roomAt(5.1, 4.9);
  static const _coach = 112.0, _feet = 0.95; // its size, and where its feet are in it

  late Offset _from = _spot(widget.corner), _to = _from;
  late final _walk = AnimationController(vsync: this, value: 1)..addStatusListener((s) => setState(() {}));

  static Offset _spot(RoomCorner? c) => c?.spot ?? _middle;
  Offset get _at => Offset.lerp(_from, _to, Curves.easeInOut.transform(_walk.value))!;

  @override
  void didUpdateWidget(_Room old) {
    super.didUpdateWidget(old);
    if (old.corner == widget.corner) return;
    _from = _at;
    _greeted = false;
    _to = _spot(widget.corner);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _walk.value = 1;
      return;
    }
    // a steady pace, wherever it goes
    _walk.duration = Duration(milliseconds: (500 + (_to - _from).distance * 8).round());
    _walk.forward(from: 0);
  }

  @override
  void dispose() {
    _greeting?.cancel();
    _walk.dispose();
    super.dispose();
  }

  int? _petted; // the page the cat was stroked on
  int? _loved; // and the sheep
  bool _greeted = false;
  Timer? _greeting;
  static const _purr = 30; // pages

  final _floor = GlobalKey();

  void _tapped(Offset at) {
    // a room of the atlases has its own cat and its own window: what the
    // journal's room draws at those places isn't in the picture
    final picture = widget.around.picture != null;
    if (!picture && Rect.fromCenter(center: roomCat + const Offset(0, -5), width: 46, height: 32).contains(at)) {
      HapticFeedback.lightImpact();
      setState(() => _petted = page.value);
      return;
    }
    if (widget.around.feast.sheep case final double g when Rect.fromCenter(center: roomSheep + Offset(0, -14 - g * 8), width: math.max(44, sheepWidth(g)), height: 34 + g * 20).contains(at)) {
      HapticFeedback.lightImpact();
      setState(() => _loved = page.value);
      return;
    }
    if (Rect.fromLTWH(_at.dx - 24, _at.dy - 98, 48, 96).contains(at) && !_walk.isAnimating) {
      HapticFeedback.lightImpact();
      setState(() => _greeted = true);
      _greeting?.cancel();
      _greeting = Timer(coachLoop * 0.7, () => setState(() => _greeted = false));
      return;
    }
    if (!picture && widget.garden != null && roomWindow.contains(at)) {
      HapticFeedback.selectionClick();
      openGardenThrough(_floor.currentContext!, roomGlass);
      return;
    }
    // corners overlap a little; the nearest one is meant
    final near = [for (final c in widget.corners) if (c.hit.contains(at)) c]..sort((a, b) => (a.hit.center - at).distance.compareTo((b.hit.center - at).distance));
    if (near.isNotEmpty) widget.onTap(near.first);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final walking = _walk.isAnimating;
    final mood = walking ? CoachMood.walk : _greeted ? (widget.around.resting ? CoachMood.flower : CoachMood.wave) : widget.corner?.moodIn(widget.around) ?? widget.idle;
    // whoever stands nearer is drawn last
    final behind = _to.dy > roomSheep.dy;
    final sheep = widget.around.feast.sheep == null
        ? const SizedBox.shrink()
        : Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: FlipPaint(
                  page: page,
                  painter: () {
                    final p = _loved == null ? null : (page.value - _loved!) / _purr;
                    return roomSheepPainter(widget.around, still ? 12 : page.value, loved: p == null || p > 1 ? null : p);
                  },
                ),
              ),
            ),
          );
    return ExcludeSemantics(
      child: LayoutBuilder(builder: (context, box) => FittedBox(
        child: SizedBox.fromSize(
          size: roomSize,
          child: GestureDetector(
            key: _floor,
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _tapped(d.localPosition),
            child: Stack(clipBehavior: Clip.none, children: [
              // the room of one of the heritage atlases, when it was picked,
              // stands in for the drawn one; its own lamps and cat are painted in
              if (widget.around.picture case final room?)
                Positioned.fill(
                  child: HeritageRoomView(room: room, around: widget.around, scale: (box.maxWidth / roomSize.width).clamp(0.5, 1.5) * MediaQuery.devicePixelRatioOf(context)),
                )
              else ...[
                Positioned.fill(
                  child: RoomStill(
                    // as sharp as the screen, whatever the room is scaled to
                    scale: (box.maxWidth / roomSize.width).clamp(0.5, 1.5) * MediaQuery.devicePixelRatioOf(context),
                    painter: RoomPainter(
                      around: widget.around,
                      hour: widget.now.hour,
                      minute: widget.now.minute,
                      water: widget.water,
                      work: widget.work,
                      reading: widget.reading,
                      garden: widget.garden,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: RepaintBoundary(
                    child: FlipPaint(
                      page: page,
                      painter: () => RoomLifePainter(sheep: false, petted: _petted == null || page.value - _petted! > _purr ? null : (page.value - _petted!) / _purr, around: widget.around, lanterns: widget.lanterns, frame: still ? 12 : page.value),
                    ),
                  ),
                ),
              ],
              if (behind) sheep,
              AnimatedBuilder(
                animation: _walk,
                builder: (context, child) => Positioned(left: _at.dx - _coach / 2, top: _at.dy - _coach * _feet, child: child!),
                child: IgnorePointer(
                  child: CoachWhole(
                    style: widget.style,
                    look: widget.look,
                    mood: mood,
                    size: _coach,
                    sits: walking || widget.corner == null || mood == CoachMood.pray ? null : !widget.corner!.stands,
                    room: true,
                  ),
                ),
              ),
              if (!behind) sheep,
            ]),
          ),
        ),
      )),
    );
  }
}
