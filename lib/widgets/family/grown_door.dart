import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/home_words.dart';
import '../../logic/companion.dart' show Say;
import '../../logic/kid_age.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../illustrations/room.dart' show FacesWallPainter;
import '../quran/halaqa.dart' show arabicOr;
import '../../l10n/app_localizations.dart';
import '../room/notebook.dart' show InkWord;
import '../ui/motion.dart';
import 'door_parts.dart' show Slip, showSlip, slipWord;

/// The grown-ups' door in a child's home. It opens by itself where nobody has
/// said the child's year, as everything did before.
Future<bool> askGrown(BuildContext context, WidgetRef ref) async {
  if (ref.read(kidAgeProvider) == null) return true;
  return await showSlip<bool>(context, (c) => GrownDoor(onOpen: () => Navigator.of(c).pop(true))) ?? false;
}

/// A small sum, or the number the parent set.
class GrownDoor extends ConsumerStatefulWidget {
  final VoidCallback onOpen;
  final VoidCallback? onBack;
  const GrownDoor({super.key, required this.onOpen, this.onBack});

  @override
  ConsumerState<GrownDoor> createState() => _GrownDoorState();
}

class _GrownDoorState extends ConsumerState<GrownDoor> {
  int _seed = DateTime.now().microsecond;
  String _typed = '';
  bool _wrong = false, _forgot = false;

  void _key(String d) {
    HapticFeedback.selectionClick();
    final code = GrownCode.on;
    final (a, b) = grownSum(_seed);
    final long = code ? 4 : '${a * b}'.length;
    setState(() {
      _typed = d == '<' ? (_typed.isEmpty ? '' : _typed.substring(0, _typed.length - 1)) : _typed + d;
      _wrong = false;
    });
    if (_typed.length < long) return;
    if (code ? GrownCode.opens(_typed) : int.parse(_typed) == a * b) return widget.onOpen();
    HapticFeedback.heavyImpact();
    setState(() {
      _typed = '';
      _wrong = true;
      _seed += 5; // another one
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode, l10n = AppLocalizations.of(context), code = GrownCode.on;
    final (a, b) = grownSum(_seed);
    String w(Say s) => s.of(lang);
    if (_forgot) {
      return Slip(head: w(doorForgot), says: w(doorForgotLine), doing: [
        slipWord(w(doorSignOut), () async {
          GrownCode.set(null);
          Navigator.of(context).popUntil((r) => r.isFirst);
          await ref.read(authServiceProvider).signOut();
        }),
        slipWord(l10n.get('back'), () => setState(() => _forgot = false), main: true),
      ]);
    }
    return Slip(
      head: w(doorAsk),
      says: _wrong ? w(doorNo) : null,
      onClose: widget.onBack,
      middle: Column(children: [
        const SizedBox(height: 4),
        Text(code ? w(doorCode) : w(doorSum).replaceAll('{a}', arabicOr(l10n, a)).replaceAll('{b}', arabicOr(l10n, b)), style: context.text.headlineSmall?.copyWith(color: const Color(0xFF2A3350))),
        DigitPad(typed: _typed, of: code ? 4 : '${a * b}'.length, hidden: code, onKey: _key),
      ]),
      doing: [if (code && ref.watch(authServiceProvider).currentUser != null) slipWord(w(doorForgot), () => setState(() => _forgot = true), small: true)],
    );
  }
}

/// Places for the digits, and the digits to touch.
class DigitPad extends StatelessWidget {
  final String typed;
  final int of;
  final bool hidden;
  final ValueChanged<String> onKey;
  const DigitPad({super.key, required this.typed, required this.of, this.hidden = false, required this.onKey});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget key(String d) => SizedBox(
          width: 62,
          height: 50,
          child: Semantics(
            button: true,
            label: d == '<' ? MaterialLocalizations.of(context).deleteButtonTooltip : arabicOr(l10n, int.parse(d)),
            excludeSemantics: true,
            child: TapScale(
              key: ValueKey('digit $d'),
              onTap: () => onKey(d),
              child: Center(child: d == '<' ? const Icon(Icons.backspace_outlined, size: 22, color: Color(0xFF8A6A4E)) : Text(arabicOr(l10n, int.parse(d)), style: context.text.headlineSmall?.copyWith(color: const Color(0xFF2A3350), fontWeight: FontWeight.w700))),
            ),
          ),
        );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [
          SizedBox(
            height: 48,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < of; i++)
                Container(
                  width: 34,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE9A93C), width: 2.4))),
                  child: Text(i >= typed.length ? '' : (hidden ? '•' : arabicOr(l10n, int.parse(typed[i]))), style: context.text.headlineSmall?.copyWith(color: const Color(0xFF2A3350), height: 1.2)),
                ),
            ]),
          ),
          const SizedBox(height: 6),
          for (final row in const ['123', '456', '789', ' 0<']) Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final d in row.split('')) d == ' ' ? const SizedBox(width: 62) : key(d)]),
        ]),
      ),
    );
  }
}

/// A page that belongs to the grown-ups, met in a child's hands.
class GrownDoorPage extends ConsumerWidget {
  final VoidCallback onOpen;
  const GrownDoorPage({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        backgroundColor: const Color(0xFFE9C38E),
        body: Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: FacesWallPainter())),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: GrownDoor(onOpen: onOpen, onBack: () => Navigator.of(context).maybePop())),
              ),
            ),
          ),
        ]),
      );
}

/// One line, written on a slip.
Future<String?> askLine(BuildContext context, {required String title, required String done, String start = '', int most = 60}) {
  final text = TextEditingController(text: start);
  return showSlip<String>(context, (c) {
    void keep() => Navigator.of(c).pop(text.text.trim());
    return Slip(
      head: title,
      middle: TextField(
        controller: text,
        autofocus: true,
        maxLength: most,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => keep(),
        style: c.text.titleLarge?.copyWith(color: const Color(0xFF2A3350)),
        decoration: const InputDecoration(counterText: '', filled: false, border: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFD9BE94), width: 2)), enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFD9BE94), width: 2)), focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFE9A93C), width: 2.4))),
      ),
      doing: [InkWord(done, on: true, color: const Color(0xFF2F6B55), patch: const Color(0xFF6BAA8A), onTap: keep)],
    );
  });
}
