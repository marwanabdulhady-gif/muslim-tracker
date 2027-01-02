import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/docs/meetings.dart';
import '../../data/docs/relatives.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/family_look.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../screens/agreed_screen.dart';
import '../../services/notification_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../companion/coach_moment.dart' show bigTitle;
import '../journal/doodle_icons.dart';
import '../ui/cards.dart';
import '../ui/motion.dart';
import '../ui/paper_button.dart';
import 'person_picture.dart';

const _c = CategoryColors.family;

/// "Friday 25 December, 5:00 PM", in the user's language.
String meetingWhen(DateTime at, String lang) => DateFormat(lang == 'ar' ? 'EEEE d MMMM، h:mm a' : 'EEEE d MMMM, h:mm a', lang).format(at);

String meetingWhat(Meeting m, AppLocalizations l10n) => m.what.isEmpty ? l10n.get('meetDefault') : m.what;

String meetingLine(Meeting m, AppLocalizations l10n) => l10n.fmt('meetWithLine', {'what': meetingWhat(m, l10n), 'who': m.who});

/// What is agreed and still to come, and a way to add to it.
class MeetingsList extends ConsumerWidget {
  const MeetingsList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final doc = ref.watch(relativesProvider);
    final next = comingUp(ref.watch(meetingsProvider), DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final m in next)
          Semantics(
            button: true,
            child: InkWell(
              onTap: () => AgreedScreen.open(context, m),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  if (doc.byId(m.person) case final who?)
                    PersonPicture(who, ink: inkOf(doc, who), size: 48, close: true)
                  else
                    const SizedBox.square(dimension: 48, child: Center(child: EmojiGlyph('🤝', size: 30))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(meetingLine(m, l10n),
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: p.ink, height: 1.3)),
                      Text(meetingWhen(m.at, lang), style: context.text.labelMedium?.copyWith(color: p.muted)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        const SizedBox(height: 4),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: PaperButton(label: '🤝 ${l10n.get('meetNew')}', color: _c, onTap: () => showMeetingSheet(context, ref)),
        ),
      ]),
    );
  }
}

/// With whom, what, when and where; then the card. True once it's agreed.
Future<bool> showMeetingSheet(BuildContext context, WidgetRef ref, {String what = ''}) async {
  final made = await showModalBottomSheet<Meeting>(context: context, isScrollControlled: true, builder: (_) => _MeetingSheet(what));
  if (made == null || !context.mounted) return made != null;
  await AgreedScreen.open(context, made);
  return true;
}

class _MeetingSheet extends ConsumerStatefulWidget {
  final String what;
  const _MeetingSheet(this.what);

  @override
  ConsumerState<_MeetingSheet> createState() => _MeetingSheetState();
}

class _MeetingSheetState extends ConsumerState<_MeetingSheet> {
  final _who = TextEditingController(), _place = TextEditingController();
  late final _what = TextEditingController(text: widget.what);
  Relative? _person;
  late DateTime _day;
  TimeOfDay _hour = const TimeOfDay(hour: 17, minute: 0);
  bool _remind = true;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day + 1);
  }

  @override
  void dispose() {
    _who.dispose();
    _what.dispose();
    _place.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final who = _person?.name ?? _who.text.trim();
    final at = DateTime(_day.year, _day.month, _day.day, _hour.hour, _hour.minute);
    final wrong = who.isEmpty ? 'meetNoWho' : (at.isAfter(DateTime.now()) ? null : 'meetPast');
    if (wrong != null) return setState(() => _wrong = wrong);
    final m = Meeting(
      id: 'g${DateTime.now().microsecondsSinceEpoch}',
      at: at,
      who: who,
      what: _what.text.trim(),
      place: _place.text.trim(),
      person: _person?.id ?? '',
      remind: _remind,
    );
    ref.read(meetingsProvider.notifier).add(m);
    if (_remind) await NotificationService.requestPermission();
    if (mounted) Navigator.pop(context, m);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final her = ref.watch(speaksToHerProvider);
    final doc = ref.watch(relativesProvider);

    Widget pick(String label, String value, VoidCallback onTap) => Expanded(
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: onTap,
              child: InputDecorator(
                decoration: InputDecoration(labelText: label),
                child: Text(value, style: context.text.titleSmall?.copyWith(color: p.ink)),
              ),
            ),
          ),
        );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.get('meetWho'), style: bigTitle(context, size: 24)),
              if (doc.living.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 96,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final r in doc.living)
                      Semantics(
                        button: true,
                        selected: _person?.id == r.id,
                        child: TapScale(
                          onTap: () => setState(() {
                            _person = _person?.id == r.id ? null : r;
                            _wrong = null;
                          }),
                          child: SizedBox(
                            width: 78,
                            child: Column(children: [
                              PersonPicture(r, ink: inkOf(doc, r), size: 58, close: true),
                              Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium?.copyWith(color: p.ink)),
                              if (_person?.id == r.id) SizedBox(width: 44, height: 7, child: CustomPaint(painter: InkLine(inkOf(doc, r), width: 4))),
                            ]),
                          ),
                        ),
                      ),
                  ]),
                ),
              ],
              if (_person == null) TextField(controller: _who, decoration: InputDecoration(labelText: l10n.get('relativeName'))),
              const SizedBox(height: 8),
              TextField(controller: _what, decoration: InputDecoration(labelText: l10n.get('meetWhat'), hintText: l10n.get('meetWhatHint'))),
              const SizedBox(height: 8),
              Row(children: [
                pick(l10n.get('meetDay'), DateFormat('EEEE d MMMM', lang).format(_day), () async {
                  final now = DateTime.now();
                  final day = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(now.year, now.month, now.day), lastDate: DateTime(now.year + 1, now.month, now.day));
                  if (day != null && mounted) setState(() => _day = day);
                }),
                const SizedBox(width: 12),
                pick(l10n.get('meetHour'), DateFormat('h:mm a', lang).format(DateTime(2026, 1, 1, _hour.hour, _hour.minute)), () async {
                  final hour = await showTimePicker(context: context, initialTime: _hour);
                  if (hour != null && mounted) setState(() => _hour = hour);
                }),
              ]),
              const SizedBox(height: 8),
              TextField(controller: _place, decoration: InputDecoration(labelText: l10n.get('meetWhere'))),
              const SizedBox(height: 6),
              CheckRow(label: l10n.get('meetRemind', her: her), color: _c, checked: _remind, onTap: () => setState(() => _remind = !_remind)),
              if (_wrong != null) Text(l10n.get(_wrong!, her: her), style: context.text.titleSmall?.copyWith(color: p.margin)),
              const SizedBox(height: 10),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _c, padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: _save,
                child: Text(l10n.get('meetSave')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
