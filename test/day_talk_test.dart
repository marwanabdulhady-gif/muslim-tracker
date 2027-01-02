import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/day_talk.dart';

void main() {
  final ar = AppLocalizations(const Locale('ar')), en = AppLocalizations(const Locale('en'));

  test('what is clear is written down, with the mood', () {
    final h = hear('صليت العصر وشربت كوبايتين مية وتعبان شوية', ar);
    expect(h.sure.prayers.map((p) => p.prayer), ['asr']);
    expect(h.sure.water, 2);
    expect(h.mood, '😔');
    expect(h.asks, isEmpty);
    expect(h.sure.done, isEmpty);
  });

  test('a missing amount is asked for, not guessed', () {
    for (final (said, kind) in [('قريت شوية قرآن', 'quran'), ('شربت ميه', 'water'), ('اتمشيت مع صاحبي', 'sport'), ('رحت الجيم', 'sport')]) {
      final h = hear(said, ar);
      expect(h.asks.map((a) => a.kind), [kind], reason: said);
      expect(h.sure.hasFacts, isFalse, reason: said);
      expect(h.sure.done, isEmpty, reason: said);
    }
    expect(answered(const TalkAsk('quran'), 2).quranPages, 2);
    expect(answered(const TalkAsk('quran'), -1).isEmpty, isTrue);
  });

  test('a prayer that was heard wrong is asked about, and a yes writes it', () {
    final h = hear('صليت الفقر', ar);
    expect(h.sure.prayers, isEmpty);
    expect(h.asks.single.kind, 'sure');
    expect(answered(h.asks.single, 1).prayers.single.prayer, 'fajr');
    expect(answered(h.asks.single, 0).isEmpty, isTrue);
  });

  test('not prayed is never ticked, and nothing said is lost', () {
    expect(hear('ما صليتش العصر', ar).sure.prayers, isEmpty);
    expect(hear('ما صليتش العصر', ar).sure.missed, ['asr']);
    expect(hear('قهوة', ar).sure.note, 'قهوة');
    expect(hear('النهارده افتكرت جدي', ar).sure.isEmpty, isFalse);
  });

  test('moods, and what they are not', () {
    expect(hear('مش مبسوط خالص', ar).mood, '😔');
    expect(hear('مش زعلان', ar).mood, isNull);
    expect(hear('أنا فرحانة أوي', ar).mood, '😄');
    expect(hear('I am tired', en).mood, '😔');
    expect(hear('قريت صفحتين كويس', ar).mood, isNull);
  });

  test('a question is for the coach, and is not written in the day', () {
    final h = hear('ازاي أنتظم في الصلاة؟', ar);
    expect(h.question, isTrue);
    expect(h.sure.isEmpty, isTrue);
    expect(hear('صليت العصر، ينفع كده؟', ar).question, isFalse);
  });

  test('words of danger get care, and nothing is logged', () {
    for (final said in ['مش عايز أعيش', 'عايزة أموت', 'بفكر في الانتحار', 'I want to die']) {
      final h = hear(said, ar);
      expect(h.grave, isTrue, reason: said);
      expect(h.sure.isEmpty, isTrue);
    }
    expect(hear('مش عايز أعيش في المدينة دي', ar).grave, isTrue, reason: 'better one time too many');
  });

  test('the words that were understood are the ones coloured in', () {
    const said = 'صليت العصر وشربت كوبايتين مية وتعبان';
    final marks = understood(said, logged: true);
    expect([for (final m in marks) (said.substring(m.from, m.to), m.about)], [('العصر', 'prayer'), ('كوبايتين مية', 'water'), ('وتعبان', 'mood')]);
  });

  test('every question has its words, in both languages', () {
    for (final l in [ar, en]) {
      for (final kind in ['quran', 'water', 'sport', 'sure']) {
        final ask = TalkAsk(kind, 'x');
        expect(askText(ask, l), isNot(contains('talk')));
        for (final p in ask.picks) {
          expect(pickText(ask, p, l), isNot(contains('talk')), reason: '$kind $p');
        }
      }
    }
  });
}
