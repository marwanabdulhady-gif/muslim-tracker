import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../providers/door_provider.dart';
import '../screens/clubs_screen.dart' show PaperArt;
import '../widgets/family/door_parts.dart';
import 'offscreen.dart';

/// The link on a gathering's paper, kept on the phone that hung it. It opens a
/// door that someone still has to open, and dies with the paper.
abstract class PaperLink {
  static const key = 'haraPapers', _lasts = Duration(days: 29); // a day before the server lets it go
  static Map get _all => Hive.box('settings').get(key, defaultValue: const {}) as Map;

  static String? of(String circle) {
    final v = _all[circle];
    if (v is! List || v.length != 2) return null;
    return DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(v[1] as int)) < _lasts ? v[0] as String : null;
  }

  static Future<void> keep(String circle, String code) => Hive.box('settings').put(key, {..._all, circle: [code, DateTime.now().millisecondsSinceEpoch]});
  static Future<void> drop(String circle) => Hive.box('settings').put(key, {..._all}..remove(circle));
}

/// One A4 page to hang in the library or the mosque, where they allow it.
class GatheringPoster extends StatelessWidget {
  final DoorWords w;
  final HaraCircle circle;
  final String link;
  const GatheringPoster({super.key, required this.w, required this.circle, required this.link});

  static const size = Size(595, 842);

  @override
  Widget build(BuildContext context) {
    final g = circle.about, title = TextStyle(fontFamily: w.l10n.isRtl ? 'Aref Ruqaa' : 'Caveat', fontWeight: FontWeight.w700, color: slipInk, height: 1.3);
    final body = TextStyle(fontFamily: w.l10n.isRtl ? 'Marhey' : 'Patrick Hand', color: slipSoft, height: 1.5);
    return Directionality(
      textDirection: w.l10n.isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: Padding(
          padding: const EdgeInsets.all(34),
          child: CustomPaint(
            painter: const PaperSheet(Color(0xFFFFFAEC)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(36, 30, 36, 26),
              child: Column(children: [
                PaperArt(g.what, size: 108),
                const SizedBox(height: 6),
                SizedBox(height: 74, child: FittedBox(fit: BoxFit.scaleDown, child: Text(circle.group.name, style: title.copyWith(fontSize: 52)))),
                if (g.about.isNotEmpty) Text(g.about, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: body.copyWith(fontSize: 19)),
                const SizedBox(height: 10),
                Text(w.when(g), textAlign: TextAlign.center, style: body.copyWith(fontSize: 24, color: slipInk, fontWeight: FontWeight.w700)),
                Text(g.place, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: body.copyWith(fontSize: 22)),
                const Spacer(),
                InkQr(link, size: 236),
                const SizedBox(height: 14),
                Text(w('paperRead'), style: title.copyWith(fontSize: 34)),
                const Spacer(),
                Text(w('paperPublic'), textAlign: TextAlign.center, style: body.copyWith(fontSize: 16)),
                Text(w('doorSign'), style: title.copyWith(fontSize: 24, color: slipGreen)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> printGathering(BuildContext context, DoorWords w, HaraCircle circle, String link) async {
  final png = await renderWidgetToPng(GatheringPoster(w: w, circle: circle, link: link), size: GatheringPoster.size);
  final doc = pw.Document(title: circle.group.name);
  final image = pw.MemoryImage(png);
  doc.addPage(pw.Page(pageFormat: PdfPageFormat.a4, margin: pw.EdgeInsets.zero, build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain))));
  await Printing.layoutPdf(name: circle.group.name, onLayout: (_) => doc.save());
}
