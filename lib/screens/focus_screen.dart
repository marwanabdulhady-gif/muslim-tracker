import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../providers/companion_provider.dart';
import '../theme/app_palette.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/paper.dart';

const _ink = Color(0xFF4F7F95), _rest = Color(0xFF4F8F6E);

/// «همّ القلب»: fifty minutes on one thing, then ten away from the screen.
/// The time is read from the clock, so it stays right if the phone sleeps.
class FocusScreen extends ConsumerStatefulWidget {
  final String task;
  const FocusScreen({super.key, required this.task});

  static const work = Duration(minutes: 50), rest = Duration(minutes: 10);

  static Future<void> open(BuildContext context, String task) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FocusScreen(task: task)));

  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen> {
  DateTime? _from; // null: not started
  bool _resting = false;
  Timer? _tick;

  Duration get _span => _resting ? FocusScreen.rest : FocusScreen.work;
  Duration get _left {
    final f = _from;
    if (f == null) return _span;
    final l = _span - DateTime.now().difference(f);
    return l.isNegative ? Duration.zero : l;
  }

  void _start({bool rest = false}) {
    HapticFeedback.selectionClick();
    setState(() {
      _resting = rest;
      _from = DateTime.now();
    });
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_left == Duration.zero) {
        HapticFeedback.heavyImpact();
        _tick?.cancel();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider);
    final p = context.palette;
    String say(String k) => l10n.get(k, her: her);
    final left = _left, ended = _from != null && left == Duration.zero;
    final color = _resting ? _rest : _ink;
    final mm = left.inMinutes.toString().padLeft(2, '0'), ss = (left.inSeconds % 60).toString().padLeft(2, '0');

    final String title, line, button;
    VoidCallback? press;
    if (_from == null) {
      (title, line, button) = (say('focusReady'), say('focusReadyLine'), say('focusStart'));
      press = _start;
    } else if (!_resting && !ended) {
      (title, line, button) = (say('focusOn'), say('focusOnLine'), say('focusStop'));
      press = () => Navigator.of(context).pop();
    } else if (!_resting) {
      (title, line, button) = (say('focusDone'), say('focusDoneLine'), say('focusRest'));
      press = () => _start(rest: true);
    } else if (!ended) {
      (title, line, button) = (say('focusResting'), say('focusRestingLine'), say('focusStop'));
      press = () => Navigator.of(context).pop();
    } else {
      (title, line, button) = (say('focusAgain'), say('focusAgainLine'), say('focusStart'));
      press = _start;
    }

    return Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        child: SafeArea(
          child: Column(children: [
            Row(children: [const BackButton(), Expanded(child: Text(say('focusTitle'), textAlign: TextAlign.center, style: bigTitle(context, size: 24))), const SizedBox(width: 48)]),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(children: [
                    if (widget.task.trim().isNotEmpty) Text(widget.task.trim(), textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(color: p.ink)),
                    const SizedBox(height: 16),
                    SizedBox.square(
                      dimension: 250,
                      child: CustomPaint(
                        painter: _Ring(1 - left.inSeconds / _span.inSeconds, color),
                        child: Center(
                          child: _from == null
                              ? CoachPicture(CoachScene.desk, size: 150, doing: CoachMood.laptop)
                              : Text('$mm:$ss', style: bigTitle(context, size: 46, color: color)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(title, textAlign: TextAlign.center, style: bigTitle(context)),
                    const SizedBox(height: 6),
                    Text(line, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.5)),
                  ]),
                ),
              ),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(24, 8, 24, 20), child: InkButton(label: button, onPressed: press)),
          ]),
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  final double t;
  final Color color;
  const _Ring(this.t, this.color);

  @override
  void paint(Canvas canvas, Size s) {
    final r = s.shortestSide / 2 - 8, c = s.center(Offset.zero);
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 6..color = color.withValues(alpha: 0.15));
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * t.clamp(0.0, 1.0), false,
        Paint()..style = PaintingStyle.stroke..strokeWidth = 6..strokeCap = StrokeCap.round..color = color);
  }

  @override
  bool shouldRepaint(_Ring old) => old.t != t || old.color != color;
}
