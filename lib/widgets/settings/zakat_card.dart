import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/zakat.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';

/// «زكاتي كام؟» — a small zakat al-mal calculator.
///
/// Surveyed from the open-source Islamic companion repos (IQRA,
/// DeenIslam — MIT): a zakat calculator is standard there and was
/// missing here. Original code, on-device only, nothing saved: the
/// numbers she types never leave this card. Adults only (the settings
/// screen hides it from a child profile), and the note under the result
/// repeats that a calculator is not a fatwa.
class ZakatCard extends StatefulWidget {
  const ZakatCard({super.key});

  @override
  State<ZakatCard> createState() => _ZakatCardState();
}

class _ZakatCardState extends State<ZakatCard> {
  final _cash = TextEditingController();
  final _gold = TextEditingController();
  final _goods = TextEditingController();
  final _debts = TextEditingController();
  final _gram = TextEditingController();
  bool _goldNisab = true;

  @override
  void dispose() {
    for (final c in [_cash, _gold, _goods, _debts, _gram]) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '')) ?? 0;

  Widget _field(String label, TextEditingController c) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: p.card,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final wealth = Zakat.zakatable(
      cash: _num(_cash),
      goldValue: _num(_gold),
      tradeGoods: _num(_goods),
      debts: _num(_debts),
    );
    final nisab = Zakat.nisabValue(gramPrice: _num(_gram), gold: _goldNisab);
    final due = Zakat.due(wealth: wealth, nisab: nisab);
    String fmt(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(l10n.get('zakatCash'), _cash),
        _field(l10n.get('zakatGold'), _gold),
        _field(l10n.get('zakatGoods'), _goods),
        _field(l10n.get('zakatDebts'), _debts),
        Row(
          children: [
            for (final gold in [true, false])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(l10n.get(gold ? 'zakatNisabGold' : 'zakatNisabSilver')),
                  selected: _goldNisab == gold,
                  selectedColor: p.highlighter,
                  onSelected: (_) => setState(() => _goldNisab = gold),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _field(l10n.get('zakatGramPrice'), _gram),
        SketchBorder(
          color: p.pen,
          width: 1.6,
          seed: 97,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Text(
            nisab <= 0
                ? l10n.get('zakatNeedPrice')
                : wealth < nisab
                    ? l10n.fmt('zakatBelow', {'nisab': fmt(nisab)})
                    : l10n.fmt('zakatDue', {'amount': fmt(due), 'nisab': fmt(nisab)}),
            style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.45),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.get('zakatNote'),
          style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4),
        ),
      ],
    );
  }
}
