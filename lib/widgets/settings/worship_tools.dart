import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart';
import '../../logic/qibla.dart';
import '../../logic/voluntary_fast.dart';
import '../../logic/zakat.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/seasonal_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/paper_button.dart';

/// Three small answers in one card: which way, which day, and how much.
class WorshipToolsCard extends ConsumerWidget {
  final int index;
  const WorshipToolsCard({super.key, this.index = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = l10n.locale.languageCode, her = ref.watch(speaksToHerProvider);
    final city = ref.watch(cityProvider);
    final now = ref.watch(timeProvider);
    final bearing = Qibla.bearingDegrees(city.lat, city.lng);
    // Inside Makkah the way changes from street to street.
    final inMakkah = Qibla.distanceKm(city.lat, city.lng) < 25;

    // Once the sun has set, today's fast is behind.
    final today = DateTime(now.year, now.month, now.day);
    final sunset = PrayerSchedule.of(city, now).maghrib;
    final fast = nextVoluntaryFast(
      now.isBefore(sunset) ? today : DateTime(now.year, now.month, now.day + 1),
      offsetDays: ref.watch(hijriOffsetProvider),
    );
    final why = l10n.get(fast.white ? 'fastWhite' : (fast.day.weekday == DateTime.monday ? 'fastMon' : 'fastThu'));

    return SectionCard(
      index: index,
      title: l10n.get('worshipTools'),
      emoji: '🧭',
      color: CategoryColors.prayer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Line(
            mark: inMakkah ? const EmojiGlyph('🕌', size: 34) : SizedBox.square(
              dimension: 44,
              child: CustomPaint(painter: _NeedlePainter(bearing: bearing, ink: CategoryColors.prayer, ring: p.muted)),
            ),
            title: l10n.get('qibla'),
            line: inMakkah
                ? l10n.get('qiblaMakkah')
                : l10n.fmt('qiblaLine', {'deg': bearing.round(), 'way': l10n.get(Qibla.cardinalKey(bearing))}),
          ),
          const SizedBox(height: 14),
          _Line(
            mark: const EmojiGlyph('🌙', size: 34),
            title: l10n.get('fastNext'),
            line: isSameDay(fast.day, today)
                ? l10n.fmt('fastToday', {'why': why}, her: her)
                : l10n.fmt('fastOn', {'day': DateFormat('EEEE d MMMM', lang).format(fast.day), 'why': why}),
            note: l10n.get('fastNote', her: her),
          ),
          const SizedBox(height: 14),
          _Line(
            mark: const EmojiGlyph('🤲', size: 34),
            title: l10n.get('zakat'),
            trailing: PaperButton(
              label: l10n.get('zakatOpen', her: her),
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const ZakatSheet(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final Widget mark;
  final String title;
  final String? line, note;
  final Widget? trailing;
  const _Line({required this.mark, required this.title, this.line, this.note, this.trailing});

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    return Row(
      children: [
        SizedBox(width: 48, child: Center(child: mark)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.titleMedium),
              if (line != null) Text(line!, style: context.text.bodyMedium),
              if (note != null) Text(note!, style: context.text.labelMedium?.copyWith(color: muted, height: 1.4)),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// North is up, and the needle points to the Kaaba.
class _NeedlePainter extends CustomPainter {
  final double bearing;
  final Color ink, ring;
  const _NeedlePainter({required this.bearing, required this.ink, required this.ring});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2 - 2;
    final thin = Paint()
      ..color = ring
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(c, r, thin);
    canvas.drawLine(c.translate(0, -r), c.translate(0, -r + 6), thin);
    final a = bearing * math.pi / 180, tip = c + Offset(math.sin(a), -math.cos(a)) * (r * 0.8);
    canvas.drawLine(
      c,
      tip,
      Paint()
        ..color = ink
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(tip, 3.4, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_NeedlePainter old) => old.bearing != bearing || old.ink != ink || old.ring != ring;
}

/// What «تحت البلاطة» brings to the sheet, and what it says of it.
class ZakatFrom {
  final double cash, gold, gram; // the gram of 24, when its price is known
  final List<String> says;
  const ZakatFrom({required this.cash, required this.gold, this.gram = 0, this.says = const []});
}

/// The numbers stay in this sheet: nothing is saved or sent.
class ZakatSheet extends ConsumerStatefulWidget {
  final ZakatFrom? from;
  const ZakatSheet({super.key, this.from});

  @override
  ConsumerState<ZakatSheet> createState() => _ZakatSheetState();
}

class _ZakatSheetState extends ConsumerState<ZakatSheet> {
  static const _fields = ['zakatCash', 'zakatGold', 'zakatGoods', 'zakatDebts'];
  final _typed = {for (final f in _fields) f: TextEditingController()};
  final _gram = TextEditingController();
  bool _gold = true;

  @override
  void initState() {
    super.initState();
    final f = widget.from;
    if (f == null) return;
    final n = NumberFormat('0.##', 'en');
    if (f.cash > 0) _typed['zakatCash']!.text = n.format(f.cash);
    if (f.gold > 0) _typed['zakatGold']!.text = n.format(f.gold);
    if (f.gram > 0) _gram.text = n.format(f.gram);
  }

  @override
  void dispose() {
    for (final c in [..._typed.values, _gram]) {
      c.dispose();
    }
    super.dispose();
  }

  String _result(AppLocalizations l10n, bool her) {
    final [cash, gold, goods, debts] = [for (final f in _fields) typedAmount(_typed[f]!.text)];
    final gram = typedAmount(_gram.text);
    if (cash == null || gold == null || goods == null || debts == null || gram == null) {
      return l10n.get('zakatUnreadable', her: her);
    }
    final z = zakatOn(owned: cash + gold + goods, debts: debts, gramPrice: gram, gold: _gold);
    if (z == null) return l10n.get('zakatNeedPrice', her: her);
    final money = NumberFormat('#,##0.##', 'en');
    return z.due > 0
        ? l10n.fmt('zakatDue', {'amount': money.format(z.due)})
        : l10n.fmt('zakatBelow', {'nisab': money.format(z.nisab)});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final her = ref.watch(speaksToHerProvider);
    Widget field(String label, TextEditingController c) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: label),
            onChanged: (_) => setState(() {}),
          ),
        );

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.get('zakat'), style: context.text.titleLarge),
            const SizedBox(height: 12),
            if (widget.from case final from?)
              for (final (i, s) in from.says.indexed)
                Padding(
                  padding: EdgeInsets.only(bottom: i == from.says.length - 1 ? 14 : 2),
                  child: Text(s, style: context.text.bodyLarge?.copyWith(color: const Color(0xFF2C7360), height: 1.5)),
                ),
            for (final f in _fields) field(l10n.get(f, her: her), _typed[f]!),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l10n.get('zakatBy'), style: context.text.titleMedium),
                for (final gold in [true, false])
                  ChoiceChip(
                    label: Text(l10n.get(gold ? 'zakatByGold' : 'zakatBySilver')),
                    selected: _gold == gold,
                    selectedColor: p.highlighter,
                    onSelected: (_) => setState(() => _gold = gold),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            field(l10n.get(_gold ? 'zakatGramGold' : 'zakatGramSilver'), _gram),
            SketchBorder(
              color: p.pen,
              seed: 97,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Text(_result(l10n, her), style: context.text.titleMedium),
            ),
            const SizedBox(height: 8),
            Text(l10n.get('zakatNote', her: her), style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4)),
          ],
        ),
      ),
    );
  }
}
