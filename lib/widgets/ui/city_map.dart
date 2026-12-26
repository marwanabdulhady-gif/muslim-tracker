import 'package:flutter/material.dart';
import '../journal/doodle_icons.dart';
import '../../theme/app_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/cities.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/dialect_profile.dart';
import '../../providers/app_providers.dart';
import '../../providers/preferences_provider.dart';
import '../../services/location_service.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';

/// Lightweight interactive map — no heavy map plugin (keeps the APK small).
/// A hand-drawn pin board of the cities we support, plus a GPS button.
/// Tapping a pin selects the city → prayer method + المرشد dialect follow.
class CityMap extends ConsumerWidget {
  final double height;
  const CityMap({super.key, this.height = 260});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final current = ref.watch(cityProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final dialect = DialectProfile.fromCity(current);

    // MENA + Maghreb bounding box so Casablanca/Algiers/Tunis pins sit on the board.
    const latMin = 15.0, latMax = 40.0, lngMin = -13.5, lngMax = 62.0;
    Offset posOf(City c) {
      final x = (c.lng - lngMin) / (lngMax - lngMin);
      final y = 1 - (c.lat - latMin) / (latMax - latMin);
      return Offset(x.clamp(0.02, 0.98).toDouble(), y.clamp(0.02, 0.98).toDouble());
    }

    return SketchBorder(
      color: p.border,
      width: 1.4,
      seed: 7,
      fill: p.paper,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, box) {
            final size = Size(box.maxWidth, box.maxHeight);
            return Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _BoardPainter(p))),
                for (final c in cities)
                  Positioned(
                    left: posOf(c).dx * size.width - 14,
                    top: posOf(c).dy * size.height - 14,
                    child: _Pin(
                      city: c,
                      selected: c.id == current.id,
                      lang: lang,
                      onTap: () => ref.read(cityProvider.notifier).set(c),
                    ),
                  ),
                PositionedDirectional(
                  start: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: p.highlighter,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: p.pen.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      lang == 'ar'
                          ? '${current.name('ar')} · لهجة ${dialect.label('ar')}'
                          : '${current.name('en')} · ${dialect.label('en')} dialect',
                      style: context.text.labelMedium?.copyWith(color: p.ink),
                    ),
                  ),
                ),
                PositionedDirectional(
                  end: 10,
                  bottom: 10,
                  child: _GpsButton(lang: lang),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  final City city;
  final bool selected;
  final String lang;
  final VoidCallback onTap;
  const _Pin({required this.city, required this.selected, required this.lang, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = selected ? p.pen : p.muted;
    return Tooltip(
      message: city.name(lang),
      child: Semantics(
        button: true,
        selected: selected,
        label: city.name(lang),
        onTap: onTap,
        child: ExcludeSemantics(
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
          width: 28,
          height: 28,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (selected)
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.highlighter.withValues(alpha: 0.9),
                  ),
                ),
              Doodle(Icons.place, size: selected ? 22 : 16, color: color),
            ],
            ),
          ),
          ),
        ),
      ),
    );
  }
}

class _GpsButton extends ConsumerWidget {
  final String lang;
  const _GpsButton({required this.lang});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return Tooltip(
      message: lang == 'ar' ? 'استخدم موقعي' : 'Use my location',
      child: Semantics(
        button: true,
        label: AppLocalizations.of(context).get('useMyLocation'),
        child: Material(
        color: p.card,
        shape: CircleBorder(side: BorderSide(color: p.pen.withValues(alpha: 0.5))),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () async {
            final r = await LocationService.currentCity();
            if (r.city != null) {
              ref.read(cityProvider.notifier).set(r.city!);
            } else if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(lang == 'ar'
                    ? (r.error == LocationError.denied ? 'لم يتم السماح بالوصول للموقع' : 'تعذّر تحديد موقعك')
                    : (r.error == LocationError.denied ? 'Location permission was not granted' : "Couldn't get your location")),
              ));
            }
          },
          // Was 8 + 18 + 8 = 34dp across. This is the button that answers
          // «أنا فين؟» during the first run, on a phone held in one hand, by
          // somebody who may not have steady hands. It is now a full 48.
          child: SizedBox.square(
            dimension: AppSpace.touch,
            child: Center(child: Doodle(Icons.my_location, size: 20, color: p.pen)),
          ),
        ),
        ),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  final AppPalette p;
  _BoardPainter(this.p);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = p.paper);

    final land = Paint()
      ..color = p.card
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(size.width * 0.15, size.height * 0.25)
      ..quadraticBezierTo(size.width * 0.35, size.height * 0.05, size.width * 0.55, size.height * 0.2)
      ..quadraticBezierTo(size.width * 0.8, size.height * 0.3, size.width * 0.9, size.height * 0.55)
      ..quadraticBezierTo(size.width * 0.7, size.height * 0.85, size.width * 0.4, size.height * 0.8)
      ..quadraticBezierTo(size.width * 0.15, size.height * 0.65, size.width * 0.15, size.height * 0.25)
      ..close();
    canvas.drawPath(path, land);

    final grid = Paint()
      ..color = p.border.withValues(alpha: 0.5)
      ..strokeWidth = 0.6;
    for (var i = 1; i < 6; i++) {
      canvas.drawLine(Offset(size.width * i / 6, 0), Offset(size.width * i / 6, size.height), grid);
      canvas.drawLine(Offset(0, size.height * i / 6), Offset(size.width, size.height * i / 6), grid);
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => old.p != p;
}
