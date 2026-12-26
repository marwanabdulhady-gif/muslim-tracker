import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/woop_plan.dart';
import '../../providers/app_providers.dart';
import '../../providers/woop_provider.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';

/// One if-then / WOOP plan — big fields, plain words, one Save.
/// Designed for the grandmother test: no jargon, no charts, 48dp targets.
class WoopCard extends ConsumerStatefulWidget {
  const WoopCard({super.key});

  @override
  ConsumerState<WoopCard> createState() => _WoopCardState();
}

class _WoopCardState extends ConsumerState<WoopCard> {
  late final TextEditingController _wish;
  late final TextEditingController _obstacle;
  late final TextEditingController _then;
  late final TextEditingController _coping;
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    final p = ref.read(woopProvider);
    _wish = TextEditingController(text: p.wish);
    _obstacle = TextEditingController(text: p.obstacle);
    _then = TextEditingController(text: p.thenAction);
    _coping = TextEditingController(text: p.coping);
  }

  @override
  void dispose() {
    _wish.dispose();
    _obstacle.dispose();
    _then.dispose();
    _coping.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final lang = ref.read(localeProvider).languageCode;
    final plan = WoopPlan(
      wish: _wish.text,
      obstacle: _obstacle.text,
      thenAction: _then.text,
      coping: _coping.text,
    );
    if (!plan.isReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(lang == 'ar' ? 'اكتب الأمنية والخطوة (إذا… فسأفعل…)' : 'Write the wish and the then-action'),
        ),
      );
      return;
    }
    await ref.read(woopProvider.notifier).save(plan);
    if (!mounted) return;
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text('${AppLocalizations.of(context).get('woopSaved')} — ${plan.ifThen(lang)}'),
      ),
    );
  }

  void _fillStarter() {
    final lang = ref.read(localeProvider).languageCode;
    final s = starterForSeed(DateTime.now().day);
    setState(() {
      if (!_seeded && _wish.text.isEmpty) {
        // English starters keep the same structure with EN text when locale is en.
        if (lang == 'en') {
          _wish.text = 'hear the adhan and pray on time';
          _then.text = 'say Allahu Akbar and go pray';
        } else {
          _wish.text = s.wish;
          _then.text = s.thenAction;
        }
        _seeded = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final plan = ref.watch(woopProvider);
    final ar = lang != 'en';

    return SketchBorder(
      color: p.border,
      width: 1.4,
      seed: 12,
      fill: p.card,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ar
                  ? 'خطتي: «إذا… فسأفعل…»'
                  : 'My plan: “If… then I will…”',
              style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.get('woopSub'),
              style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.3),
            ),
            const SizedBox(height: 12),
            _Field(
              controller: _wish,
              hint: ar ? 'إذا… (محفّز: وقت / مكان / حدث)' : 'If… (time / place / event)',
              big: true,
            ),
            _Field(
              controller: _then,
              hint: ar ? 'فسأفعل… (خطوة صغيرة تبدأ فورًا)' : 'then I will… (one small step)',
              big: true,
            ),
            _Field(
              controller: _obstacle,
              hint: ar ? 'العائق المحتمل (اختياري)' : 'Likely obstacle (optional)',
            ),
            _Field(
              controller: _coping,
              hint: ar ? 'وإذا صعب… فسأفعل… (اختياري)' : 'If it’s hard… then I will… (optional)',
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: plan.isEmpty ? _fillStarter : null,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      foregroundColor: p.pen,
                      side: BorderSide(color: p.border),
                    ),
                    child: Text(ar ? 'أمثلة جاهزة' : 'Starter examples'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      backgroundColor: p.pen,
                      foregroundColor: p.card,
                    ),
                    child: Text(ar ? 'احفظ خطتي' : 'Save my plan'),
                  ),
                ),
              ],
            ),
            if (plan.isReady) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.highlighter.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.ifThen(lang),
                      style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (plan.copingLine(lang).isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        plan.copingLine(lang),
                        style: context.text.labelSmall?.copyWith(color: p.ink, height: 1.35),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final bool big;
  const _Field({required this.controller, required this.hint, this.big = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        minLines: big ? 2 : 1,
        maxLines: big ? 3 : 2,
        style: context.text.bodyMedium?.copyWith(height: 1.4),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: context.text.bodySmall?.copyWith(color: p.muted),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          filled: true,
          fillColor: p.paper,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            borderSide: BorderSide(color: p.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            borderSide: BorderSide(color: p.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            borderSide: BorderSide(color: p.pen, width: 1.8),
          ),
        ),
      ),
    );
  }
}
