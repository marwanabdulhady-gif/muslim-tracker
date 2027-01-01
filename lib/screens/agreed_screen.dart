import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../data/docs/meetings.dart';
import '../data/docs/relatives.dart';
import '../l10n/app_localizations.dart';
import '../logic/family_look.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../theme/app_palette.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/family/meetings_widgets.dart';
import '../widgets/family/person_picture.dart';
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';

export '../widgets/family/meetings_widgets.dart' show meetingLine;

/// A page about one meeting: its card, in one full colour, and sending it.
class AgreedScreen extends ConsumerStatefulWidget {
  final Meeting meeting;
  const AgreedScreen(this.meeting, {super.key});

  static Future<void> open(BuildContext context, Meeting m) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AgreedScreen(m)));

  @override
  ConsumerState<AgreedScreen> createState() => _AgreedScreenState();
}

class _AgreedScreenState extends ConsumerState<AgreedScreen> {
  final _card = GlobalKey();
  bool _sending = false;

  /// The card as a picture, through the phone's own share sheet. Only what is
  /// on the card goes out, to whoever the user picks there.
  Future<void> _send(BuildContext button) async {
    final l10n = AppLocalizations.of(context), m = widget.meeting;
    final lang = ref.read(localeProvider).languageCode, her = ref.read(speaksToHerProvider);
    final box = button.findRenderObject() as RenderBox?;
    setState(() => _sending = true);
    try {
      final picture = await (_card.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3);
      final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
      picture.dispose();
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes!.buffer.asUint8List(), mimeType: 'image/png')],
        fileNameOverrides: const ['agreed.png'],
        text: l10n.fmt('agreedText', {
          'what': meetingWhat(m, l10n),
          'when': meetingWhen(m.at, lang),
          'place': m.place.isEmpty ? '' : (lang == 'ar' ? '، ${m.place}' : ', ${m.place}'),
        }),
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
    } catch (e) {
      debugPrint('Sharing the card failed: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('sendFailed', her: her))));
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette, m = widget.meeting;
    final her = ref.watch(speaksToHerProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final doc = ref.watch(relativesProvider);
    final person = doc.byId(m.person);
    final ink = Color.lerp(person == null ? peopleInks[5] : inkOf(doc, person), Colors.black, 0.18)!;
    const on = Color(0xFFFFFBF2);

    return Scaffold(
      backgroundColor: p.paper,
      body: Airy(child: PaperBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(48, 24, 28, 24),
              child: Column(children: [
                RepaintBoundary(
                  key: _card,
                  child: ColoredBox(
                    color: p.paper,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: SketchBorder(
                        color: ink,
                        fill: ink,
                        width: 2.4,
                        seed: 12,
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
                        child: SizedBox(
                          width: double.infinity,
                          child: Column(children: [
                            if (person != null)
                              PersonPicture(person, ink: inkOf(doc, person), size: 190, mood: CoachMood.thumb, moves: true)
                            else
                              const CoachPicture(CoachScene.hello, size: 190, doing: CoachMood.thumb),
                            const SizedBox(height: 14),
                            Text(l10n.get('agreed'), textAlign: TextAlign.center, style: bigTitle(context, color: on, size: 38)),
                            const SizedBox(height: 8),
                            Text(meetingWhat(m, l10n), textAlign: TextAlign.center, style: bigTitle(context, color: on, size: 22)),
                            const SizedBox(height: 4),
                            Text(meetingWhen(m.at, lang), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: on)),
                            if (m.place.isNotEmpty)
                              Text(m.place, textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: on)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // for the user, not on the card: they know who they are
                Text(l10n.fmt('agreedWith', {'who': m.who}), style: context.text.titleSmall?.copyWith(color: p.muted, fontSize: 16)),
                const SizedBox(height: 14),
                Builder(builder: (b) => InkButton(label: l10n.get('agreedSend', her: her), loading: _sending, onPressed: () => _send(b))),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  TextButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(l10n.get('agreedOk'))),
                  TextButton(
                    onPressed: () {
                      ref.read(meetingsProvider.notifier).remove(m.id);
                      Navigator.of(context).maybePop();
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(l10n.get('agreedDrop')),
                        persist: false,
                        action: SnackBarAction(label: l10n.get('undo'), onPressed: () => _notifier.add(m)),
                      ));
                    },
                    child: Text(l10n.get('delete'), style: TextStyle(color: p.margin)),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      )),
    );
  }

  late final MeetingsNotifier _notifier = ref.read(meetingsProvider.notifier);

  @override
  void initState() {
    super.initState();
    _notifier; // still needed to undo, once this page is gone
  }
}
