import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/theme/app_palette.dart';
import 'package:muslim_leader/widgets/journal/decor.dart';

/// Is the UI one system? These tests are the answer, kept honest.
///
/// They came out of an audit of every screen from onboarding to settings,
/// which found the app quietly holding two or three answers to the same
/// question in several places — and, in three of them, answers that made text
/// disappear after dark. The findings are written up on [AppInk] and
/// [NoteInk]; this file is what stops them coming back.
void main() {
  // ---------------------------------------------------------------- helpers

  /// WCAG contrast, via the app's own helper — and separately checked
  /// against the two values everyone knows, so if that helper ever drifts the
  /// tests below are not all quietly agreeing with a broken ruler.
  double ratio(Color a, Color b) => AppInk.contrastRatio(a, b);

  Color blend(Color fg, Color bg) => Color.alphaBlend(fg, bg);

  /// The five palettes the app actually builds, light and dark, man, woman
  /// and child, with the tape colours the bottom tabs are made of.
  const palettes = <String, (Color, List<Color>)>{
    'man light': (Color(0xFFFFFDF7), [Color(0xCC9ED2C6), Color(0xCCF2C78B), Color(0xCCB9C7E8)]),
    'man dark': (Color(0xFF26231D), [Color(0x995E9C8F), Color(0x99B08D55), Color(0x99707FA8)]),
    'woman light': (Color(0xFFFFFBF8), [Color(0xCCF4B6C8), Color(0xCCD7C3EC), Color(0xCCF6D59B)]),
    'woman dark': (Color(0xFF281F23), [Color(0x99A86A80), Color(0x998C79A8), Color(0x99B0925B)]),
    'child': (Color(0xFFFFFFFF), [Color(0xCCFF8FAB), Color(0xCC7FD1FF), Color(0xCCB4F08A)]),
  };

  group('the bottom navigation can be read, in every palette', () {
    test('each tab label clears WCAG AA on its own blended surface', () {
      // The three tabs are how you get anywhere in the app. Their background
      // is a washi tape blended over the card colour; their label used to be a
      // fixed near-black, which in the two dark palettes landed on a dark tape
      // at 1.74:1. These are the fifteen surfaces that actually occur.
      for (final entry in palettes.entries) {
        final card = entry.value.$1;
        final tapes = entry.value.$2;
        for (var i = 0; i < tapes.length; i++) {
          final surface = blend(tapes[i], card);
          final ink = AppInk.on(surface);
          final r = ratio(surface, ink);
          expect(r, greaterThanOrEqualTo(4.5),
              reason: '${entry.key} tab $i: label ink $ink on $surface is only ${r.toStringAsFixed(2)}:1');
        }
      }
    });

    test('the contrast helper itself agrees with the arithmetic', () {
      // Black on white is 21:1 by definition; if this drifts, every number the
      // rest of this file prints is a lie.
      expect(ratio(const Color(0xFF000000), const Color(0xFFFFFFFF)), closeTo(21, 0.01));
      expect(ratio(const Color(0xFFFFFFFF), const Color(0xFFFFFFFF)), closeTo(1, 0.01));
    });

    test('the ink flips at the right place', () {
      expect(AppInk.on(const Color(0xFFFFFFFF)), AppInk.dark);
      expect(AppInk.on(const Color(0xFF000000)), AppInk.light);
      expect(AppInk.on(const Color(0xFF26231D)), AppInk.light, reason: 'a dark card needs light ink');
      expect(AppInk.on(const Color(0xFFFBF6EA)), AppInk.dark, reason: 'cream paper needs dark ink');
    });
  });

  group('words written on a paper note can be read, day and night', () {
    /// Every paper a [StickyNote] is actually given somewhere in the app.
    const papers = <String, Color>{
      'default yellow': Color(0xFFFFE98A),
      'coach cream': Color(0xFFF4EBDD),
      'light green': Color(0xFFDDF3E4),
      'mint': Color(0xFFBFE8D6),
      'pink': Color(0xFFFFCFD8),
      'pale blue': Color(0xFFE5F3FF),
      'lilac': Color(0xFFEDE4FF),
      'plan yellow': Color(0xFFFFF4C2),
      'friday light': Color(0xFFE4F0E9),
      'friday dark': Color(0xFF22322C),
      'coach note dark': Color(0xFF2A2622),
    };

    test('body ink clears AA on every paper the app uses', () {
      for (final e in papers.entries) {
        final surface = NoteInk.surfaceOf(e.value);
        final ink = NoteInk.forPaper(surface);
        final r = ratio(surface, ink);
        expect(r, greaterThanOrEqualTo(4.5),
            reason: '${e.key}: $ink on $surface is ${r.toStringAsFixed(2)}:1');
      }
    });

    test('the quieter second line clears AA too', () {
      // Small print is exactly where a designer is tempted to let contrast go.
      for (final e in papers.entries) {
        final surface = NoteInk.surfaceOf(e.value);
        final muted = NoteInk.mutedForPaper(surface);
        final r = ratio(surface, muted);
        expect(r, greaterThanOrEqualTo(4.5),
            reason: '${e.key} muted: $muted on $surface is ${r.toStringAsFixed(2)}:1');
      }
    });

    test('a dark paper is left dark, not washed toward tan', () {
      // The note painter used to lerp every note 32% toward tan. Light paper
      // should look like faded scrapbook paper; dark paper was being dragged to
      // #62675A, a muddy green belonging to neither theme.
      expect(NoteInk.surfaceOf(const Color(0xFF22322C)), const Color(0xFF22322C));
      expect(NoteInk.surfaceOf(const Color(0xFF2A2622)), const Color(0xFF2A2622));
      expect(NoteInk.surfaceOf(const Color(0xFFFFE98A)), isNot(const Color(0xFFFFE98A)),
          reason: 'light paper still gets its faded wash');
    });

    test('a yellow note keeps dark ink even though the page has gone dark', () {
      // The whole bug in one line. The ambient theme says "dark"; the note is
      // still a yellow square of paper, so its words must still be dark.
      expect(NoteInk.forPaper(NoteInk.surfaceOf(const Color(0xFFFFE98A))), NoteInk.onPaper);
      expect(NoteInk.isDarkPaper(const Color(0xFFFFE98A)), isFalse);
      expect(NoteInk.isDarkPaper(const Color(0xFF2A2622)), isTrue);
    });
  });

  // ------------------------------------------------------------ source guards

  List<File> dartFiles() => Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .where((f) => !f.path.contains('/illustrations/'))
      .where((f) => !f.path.contains('/theme/'))
      .toList();

  test('no paper note colours its words from the page palette', () {
    // This is the regression that blanked the coach's daily message: a
    // StickyNote whose child says `color: p.ink`. `p.ink` is dark by day and
    // cream at night, and the paper underneath stays pale in both.
    final offenders = <String>[];
    final paletteInk = RegExp(r'\bp\.(ink|muted|pen)\b');
    for (final f in dartFiles()) {
      final src = f.readAsStringSync();
      for (final m in RegExp(r'\bStickyNote\s*\(').allMatches(src)) {
        // Walk forward from the call to its matching close paren.
        var depth = 0, i = src.indexOf('(', m.start);
        final start = i;
        for (; i < src.length; i++) {
          if (src[i] == '(') depth++;
          if (src[i] == ')') {
            depth--;
            if (depth == 0) break;
          }
        }
        final body = src.substring(start, i.clamp(0, src.length));
        // Only look at what is inside `child:` — the paper argument itself is
        // allowed to be computed from the theme.
        final childAt = body.indexOf('child:');
        if (childAt < 0) continue;
        final inside = body.substring(childAt);
        for (final hit in paletteInk.allMatches(inside)) {
          final line = src.substring(0, start + childAt + hit.start).split('\n').length;
          offenders.add('${f.path}:$line uses ${hit.group(0)} inside a StickyNote');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'A paper note must take its ink from its own paper — '
            'NoteInk.forPaper(...) — not from the page palette:\n${offenders.join('\n')}');
  });

  test('no padding is written left/right in an app that reads right to left', () {
    // Arabic is the first language here. `fromLTRB(12, 10, 8, 10)` puts the
    // twelve on the physical left whichever way the page reads, so every row
    // that leads with an emoji had its padding on the wrong side in Arabic.
    final offenders = <String>[];
    final ltrb = RegExp(r'EdgeInsets\.fromLTRB\(([^)]*)\)');
    for (final f in dartFiles()) {
      final lines = f.readAsStringSync().split('\n');
      for (var n = 0; n < lines.length; n++) {
        final line = lines[n];
        if (line.trimLeft().startsWith('//')) continue;
        final m = ltrb.firstMatch(line);
        if (m != null) {
          final parts = m.group(1)!.split(',').map((p) => p.trim()).toList();
          if (parts.length == 4 && parts[0] != parts[2]) {
            offenders.add('${f.path}:${n + 1} $line');
          }
        }
        // `only(left: 16, right: 16)` is symmetrical and reads the same in
        // both directions, so it is fine. Only an *asymmetric* left/right is a
        // bug in an app whose first language is Arabic.
        final lr = RegExp(r'EdgeInsets\.only\(([^)]*)\)').firstMatch(line);
        if (lr != null) {
          final body = lr.group(1)!;
          final l = RegExp(r'\bleft\s*:\s*([^,)]+)').firstMatch(body);
          final r = RegExp(r'\bright\s*:\s*([^,)]+)').firstMatch(body);
          if (l != null && r != null && l.group(1)!.trim() != r.group(1)!.trim()) {
            offenders.add('${f.path}:${n + 1} $line');
          } else if ((l != null) != (r != null)) {
            offenders.add('${f.path}:${n + 1} $line');
          }
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'Use EdgeInsetsDirectional.fromSTEB / .only(start:, end:):\n${offenders.join('\n')}');
  });

  test('every surface corner radius comes from the scale', () {
    // Eighteen different radii were in use, and AppRadius — the class that is
    // supposed to answer this — was referenced twice. Anything up to 7 is a
    // hand-drawn detail (a dot, a strip of tape) and is left alone; anything
    // larger is a surface and must be named.
    const allowed = {8, 10, 14, 20, 24, 28};
    final offenders = <String>[];
    final re = RegExp(r'Radius\.circular\(([0-9]+(?:\.[0-9]+)?)\)');
    for (final f in dartFiles()) {
      // Bezier geometry (the doodle pen, its icons and emoji glyphs — split
      // out of doodle_icons.dart 2026-12-25) and ripple.
      if (f.path.contains('doodle_icons') ||
          f.path.endsWith('emoji_glyph.dart') ||
          f.path.endsWith('doodle_pen.dart') ||
          f.path.endsWith('motion.dart')) continue;
      final lines = f.readAsStringSync().split('\n');
      for (var n = 0; n < lines.length; n++) {
        final line = lines[n];
        if (line.trimLeft().startsWith('//')) continue;
        for (final m in re.allMatches(line)) {
          final v = double.parse(m.group(1)!);
          if (v <= 7) continue;
          if (!allowed.contains(v.toInt()) || v != v.toInt().toDouble()) {
            offenders.add('${f.path}:${n + 1} radius $v — $line');
          }
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'Use AppRadius.xs/sm/md/lg/pill/xl:\n${offenders.join('\n')}');
  });

  test('written content starts at one place, not six', () {
    // The red margin rule is drawn at x = 34 on ruled paper, and everything
    // written on a page is supposed to start just past it. The app was picking
    // that offset by hand at every call site and picking differently: 36, 40,
    // 42, 46, and 48 and 56 in the onboarding. Six numbers for one decision,
    // so nothing on a page shared a left edge with anything else.
    final offenders = <String>[];
    final handRolled = RegExp(r'AppSpace\.page \+ (20|24|26|30|10)\b');
    for (final f in dartFiles()) {
      final lines = f.readAsStringSync().split('\n');
      for (var n = 0; n < lines.length; n++) {
        if (lines[n].trimLeft().startsWith('//')) continue;
        if (handRolled.hasMatch(lines[n])) offenders.add('${f.path}:${n + 1} ${lines[n].trim()}');
      }
    }
    expect(offenders, isEmpty,
        reason: 'Use AppSpace.gutter / gutterTight / gutterEnd:\n${offenders.join('\n')}');
  });

  test('one heading, one squiggle width', () {
    // The squiggle under a page title was 140 wide on onboarding step one, 110
    // on step two, 100 on step three, and 120 on the two tabs that have one.
    //
    // Scoped to the heading pattern specifically — a margin-coloured squiggle of
    // heading width — because the squiggle is also used legitimately as a small
    // coloured accent under an overview tile and on the printed A4 page, which
    // has a typographic scale of its own.
    final offenders = <String>[];
    final headingSquiggle = RegExp(r'Squiggle\([^)]*p\.margin[^)]*width:\s*(1[0-9][0-9]|[89][0-9])');
    for (final f in dartFiles()) {
      if (f.path.endsWith('decor.dart')) continue; // where PageHeading draws it
      final lines = f.readAsStringSync().split('\n');
      for (var n = 0; n < lines.length; n++) {
        if (lines[n].trimLeft().startsWith('//')) continue;
        if (headingSquiggle.hasMatch(lines[n])) offenders.add('${f.path}:${n + 1} ${lines[n].trim()}');
      }
    }
    expect(offenders, isEmpty,
        reason: 'Use PageHeading, which owns the title, the squiggle and the subtitle gap:\n${offenders.join('\n')}');
  });

  test('the app draws its icons with one hand, not two', () {
    // The journal's icons are hand-drawn: wobbly strokes, round ends, a little
    // overshoot. `Doodle` falls back to a plain Material `Icon` when it has no
    // glyph — silently, with no warning and no visible seam in the code. So
    // the app asked for twenty-six different icons and got twenty-two in the
    // journal's pen and four in crisp geometric Material, side by side. Two of
    // those four were icons that already had a glyph, asked for under a
    // different Material name.
    final doodleSource = File('lib/widgets/journal/doodle_icons.dart').readAsStringSync();
    final glyphs = RegExp(r'Icons\.(\w+)\s*:').allMatches(doodleSource).map((m) => m.group(1)!).toSet();

    final rawIcons = <String>[];
    final missingGlyphs = <String>[];
    final rawIcon = RegExp(r'(?<![A-Za-z])Icon\((?:const )?Icons\.(\w+)');
    final doodleUse = RegExp(r'Doodle\((?:const )?Icons\.(\w+)');
    for (final f in dartFiles()) {
      if (f.path.endsWith('doodle_icons.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var n = 0; n < lines.length; n++) {
        final line = lines[n];
        if (line.trimLeft().startsWith('//')) continue;
        final r = rawIcon.firstMatch(line);
        if (r != null) rawIcons.add('${f.path}:${n + 1} Icon(Icons.${r.group(1)}) — use Doodle');
        for (final m in doodleUse.allMatches(line)) {
          if (!glyphs.contains(m.group(1))) {
            missingGlyphs.add('${f.path}:${n + 1} Doodle(Icons.${m.group(1)}) has no hand-drawn glyph, '
                'so it silently renders a plain Material icon');
          }
        }
      }
    }
    expect(rawIcons, isEmpty, reason: rawIcons.join('\n'));
    expect(missingGlyphs, isEmpty, reason: missingGlyphs.join('\n'));
  });

  test('every icon-only button can say what it does', () {
    // In Flutter an IconButton's tooltip *is* its screen-reader label. Without
    // one the button is silent when read aloud and shows nothing when held —
    // which matters here more than most apps, because the brief for this one is
    // that a grandmother should be able to use it.
    //
    // Eight of them had none. One had `tooltip: '↪'` — a picture of an arrow,
    // read aloud as "rightwards arrow with hook" or as nothing.
    final offenders = <String>[];
    for (final f in dartFiles()) {
      if (f.path.endsWith('doodle_icons.dart')) continue;
      final src = f.readAsStringSync();
      final lines = src.split('\n');
      for (var n = 0; n < lines.length; n++) {
        if (!RegExp(r'\bIconButton\s*\(').hasMatch(lines[n])) continue;
        // Look at this line and the next few, which is where the arguments are.
        final window = lines.sublist(n, (n + 6).clamp(0, lines.length)).join(' ');
        if (!window.contains('tooltip:')) offenders.add('${f.path}:${n + 1} ${lines[n].trim()}');
      }
    }
    expect(offenders, isEmpty,
        reason: 'An IconButton without a tooltip has no accessible name:\n${offenders.join('\n')}');
  });

  test('nothing moves forever when less motion has been asked for', () {
    // WCAG 2.2.2: nothing may move by itself for more than five seconds with no
    // way to stop it. The coach's floating note cites that rule in a comment
    // and obeys it — and in the same app the home screen's score ring rocked
    // back and forth forever once the day was complete, the next-prayer doodle
    // bobbed forever, the unread-cheers badge pulsed forever, the coach's
    // "thinking" line faded in and out forever, and the water surface rippled
    // forever. The app knew the rule and applied it in five places out of ten.
    //
    // This is a file-level check rather than a line-level one on purpose. Three
    // of the repeating animations in the app are guarded *away from the
    // `repeat()` itself* — the next-prayer doodle returns early from a Builder,
    // and the Islamic pattern and the water glass keep their controller running
    // and neutralise its value on the way into the painter. All three are
    // correct. A guard that demanded the check on the same line would have
    // failed them, and the honest fix is to state what is actually being
    // checked: a file that starts something repeating must know about reduced
    // motion somewhere.
    final offenders = <String>[];
    for (final f in dartFiles()) {
      final src = f.readAsStringSync();
      if (src.contains('AppMotion.reduced(')) continue;
      final lines = src.split('\n');
      for (var n = 0; n < lines.length; n++) {
        final line = lines[n];
        if (line.trimLeft().startsWith('//')) continue;
        if (line.contains('repeat(')) offenders.add('${f.path}:${n + 1} ${line.trim()}');
      }
    }
    expect(offenders, isEmpty,
        reason: 'A repeating animation must respect AppMotion.reduced(context) somewhere in its file:\n${offenders.join('\n')}');
  });

  test('the reduced-motion answer is read in exactly one way', () {
    // Five different spellings of the same question were in use. They now all
    // go through AppMotion.reduced, so the app cannot hold two opinions.
    final offenders = <String>[];
    for (final f in dartFiles()) {
      if (f.path.endsWith('app_tokens.dart')) continue;
      if (f.path.endsWith('offscreen.dart')) continue; // constructs the data, does not read it
      final lines = f.readAsLinesSync();
      for (var n = 0; n < lines.length; n++) {
        final line = lines[n];
        if (line.trimLeft().startsWith('//')) continue;
        if (line.contains('disableAnimations')) offenders.add('${f.path}:${n + 1} ${line.trim()}');
      }
    }
    expect(offenders, isEmpty,
        reason: 'Use AppMotion.reduced(context):\n${offenders.join('\n')}');
  });

  test('the spinner inside a button is one widget, not three sizes', () {
    final offenders = <String>[];
    final handRolled = RegExp(r'CircularProgressIndicator\(strokeWidth: 2');
    for (final f in dartFiles()) {
      if (f.path.endsWith('motion.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var n = 0; n < lines.length; n++) {
        if (handRolled.hasMatch(lines[n])) offenders.add('${f.path}:${n + 1} ${lines[n].trim()}');
      }
    }
    expect(offenders, isEmpty, reason: 'Use ButtonSpinner:\n${offenders.join('\n')}');
  });

  test('the slur never appears in any shipped text', () {
    // Standing instruction: «مبنقولش نجسه خالص، دي كلمة عيب في العرف» — not
    // even to deny it. `l10n_keys_test.dart` already scans the whole
    // translation table; this scans everything else that could put words in
    // front of her, so a hardcoded string in a widget cannot slip past.
    //
    // Two things are deliberately exempt. `cycle_care.dart` is the blocklist
    // itself — it has to contain the words in order to forbid them. And
    // comments are prose about the rule, not text she will ever read.
    const banned = ['نجسة', 'نجس', 'نجاسة', 'impure', 'unclean'];
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('cycle_care.dart')) continue; // the blocklist itself
      final lines = f.readAsLinesSync();
      for (var n = 0; n < lines.length; n++) {
        final line = lines[n];
        if (line.trimLeft().startsWith('//') || line.trimLeft().startsWith('///')) continue;
        for (final w in banned) {
          if (line.toLowerCase().contains(w.toLowerCase())) {
            offenders.add('${f.path}:${n + 1} contains «$w» — $line');
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('page-turn and slow durations come from AppMotion, not by hand', () {
    // Roadmap P3: ~50 hand-written durations over ~20 values — one pulse
    // written five ways. The values that now have names (page 520, slow
    // 650) may not creep back in as literals outside the token file.
    final offenders = <String>[];
    final raw = RegExp(r'Duration\(milliseconds: (520|650)\)');
    for (final f in dartFiles()) {
      if (f.path.endsWith('app_tokens.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var n = 0; n < lines.length; n++) {
        if (raw.hasMatch(lines[n])) offenders.add('${f.path}:${n + 1} ${lines[n].trim()}');
      }
    }
    expect(offenders, isEmpty, reason: 'Use AppMotion.page / AppMotion.slow:\n${offenders.join('\n')}');
  });
}
