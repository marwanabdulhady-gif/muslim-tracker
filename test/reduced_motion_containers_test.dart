import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Reduced-motion audit (flutter_accessibility_as_code + emil_design_eng):
/// an AnimatedContainer that animates selection/size/colour is motion the
/// user asked the system to remove. Collapsing its duration to zero keeps
/// the meaning — the final state still lands, instantly — and keeps the
/// haptics. The app already had the one helper for this
/// (AppMotion.perhaps); 23 of 24 AnimatedContainers were not using it, so
/// this pins every one, present and future, at the source.
void main() {
  test('every AnimatedContainer collapses under reduced motion', () {
    final offenders = <String>[];
    var seen = 0;
    for (final f
        in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var n = 0; n < lines.length; n++) {
        if (!lines[n].contains('AnimatedContainer(')) continue;
        seen++;
        // The duration argument sits on the next line in every current
        // call site; allow a small window so formatting can breathe.
        final window =
            lines.sublist(n, (n + 4).clamp(0, lines.length)).join(' ');
        final duration =
            RegExp(r'duration:\s*([^,]+)').firstMatch(window)?.group(1) ?? '';
        if (!duration.contains('AppMotion.perhaps(') &&
            !duration.contains('AppMotion.reduced(')) {
          offenders.add('${f.path}:${n + 1} duration: $duration');
        }
      }
    }
    expect(seen, greaterThanOrEqualTo(24),
        reason: 'scan must actually see the AnimatedContainers it audits');
    expect(offenders, isEmpty,
        reason: 'Wrap the duration in AppMotion.perhaps(context, …) so '
            'reduced motion collapses it to zero:\n${offenders.join('\n')}');
  });
}
