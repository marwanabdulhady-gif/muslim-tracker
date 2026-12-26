import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/bank_sms.dart' show normalizeDigits;
import 'package:flutter/services.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/sketch.dart';
import 'motion.dart';
import '../journal/doodle_icons.dart';

/// After a delete, say what went and offer it back. One shape everywhere:
/// a stray tap in a sheet or menu should never silently eat a record the
/// user typed (expense, relative, book, custom niyyah). Capture the
/// messenger before popping the sheet that did the deleting.
void showUndoSnackBar(
  ScaffoldMessengerState? messenger,
  AppLocalizations l10n,
  String label,
  VoidCallback onUndo,
) {
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text('${l10n.get('itemRemoved')}: $label'),
    action: SnackBarAction(label: l10n.get('undo'), onPressed: onUndo),
  ));
}

/// "Write a new line" field: text on a ruled line with a pen "+" button.
class AddItemField extends StatefulWidget {
  final String hint;
  final Color color;
  final ValueChanged<String> onSubmitted;

  const AddItemField({super.key, required this.hint, required this.color, required this.onSubmitted});

  @override
  State<AddItemField> createState() => _AddItemFieldState();
}

class _AddItemFieldState extends State<AddItemField> {
  final _controller = TextEditingController();

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.selectionClick();
    widget.onSubmitted(text);
    _controller.clear();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Text('✎ ', style: TextStyle(color: widget.color, fontSize: 18)),
        Expanded(
          // The hint is the field's only name; once text is typed a hint
          // disappears, so give the field a real semantics label too.
          child: Semantics(
            label: widget.hint,
            textField: true,
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _submit(),
              style: context.text.titleMedium,
              decoration: InputDecoration(hintText: widget.hint),
            ),
          ),
        ),
        const SizedBox(width: 8),
        TapScale(
          onTap: _submit,
          semanticLabel: l10n.get('addNew'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: SketchBorder(
              color: widget.color,
              seed: 12,
              fill: widget.color.withValues(alpha: 0.12),
              padding: const EdgeInsets.all(6),
              child: Doodle(Icons.add_rounded, color: widget.color, size: 22),
            ),
          ),
        ),
      ],
    );
  }
}

/// Bullet-journal to-do line: pen box (✕ when done), handwritten text that
/// gets a pen strike-through, swipe or ✕ to remove. Removal offers Undo
/// when the caller can restore the line ([onUndo]) — a stray swipe while
/// scrolling should not silently eat a task.
class TodoTile extends StatelessWidget {
  final String label;
  final bool done;
  final Color color;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback? onUndo; // restore after delete
  final VoidCallback? onMove; // "move to tomorrow"
  final bool carried; // rolled over from yesterday

  const TodoTile({
    super.key,
    required this.label,
    required this.done,
    required this.color,
    required this.onToggle,
    required this.onDelete,
    this.onUndo,
    this.onMove,
    this.carried = false,
  });

  void _delete(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    onDelete();
    if (onUndo != null && messenger != null) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(
        content: Text('${l10n.get('taskRemoved')}: $label'),
        action: SnackBarAction(label: l10n.get('undo'), onPressed: onUndo!),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    Widget deleteBg(AlignmentDirectional a) => Container(
          alignment: a,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Doodle(Icons.delete_outline_rounded, color: p.margin),
        );
    return Dismissible(
      key: ValueKey('todo_$label'),
      onDismissed: (_) => _delete(context),
      background: deleteBg(AlignmentDirectional.centerStart),
      secondaryBackground: deleteBg(AlignmentDirectional.centerEnd),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.ruled))),
        child: Row(
          children: [
            Expanded(
              child: TapScale(
                onTap: onToggle,
                scale: 0.98,
                semanticLabel: label,
                semanticSelected: done,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      SketchCheckbox(
                        checked: done,
                        color: color,
                        boxColor: p.ink.withValues(alpha: 0.7),
                        size: 24,
                        cross: true,
                        seed: label.length,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: StrikeThrough(
                            on: done,
                            color: p.ink.withValues(alpha: 0.7),
                            child: AnimatedDefaultTextStyle(
                              duration: AppMotion.medium,
                              style: context.text.titleMedium!.copyWith(color: done ? p.muted : p.ink),
                              child: Text(label),
                            ),
                          ),
                        ),
                      ),
                      if (carried)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text('↪', style: TextStyle(color: p.margin, fontWeight: FontWeight.w900)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (onMove != null)
              IconButton(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                // This tooltip used to be the single character '↪' — a
                // picture of an arrow, read aloud as "rightwards arrow with
                // hook" or as nothing at all. A word, please.
                tooltip: l10n.get('moveUp'),
                icon: Doodle(Icons.redo_rounded, size: 18, color: p.muted),
                onPressed: onMove,
              ),
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: l10n.get('delete'),
              icon: Doodle(Icons.close_rounded, size: 18, color: p.muted),
              onPressed: () => _delete(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paper bottom sheet with hand-drawn boxes to pick from (Juz / Surah).
Future<T?> showPickerSheet<T>({
  required BuildContext context,
  required String title,
  required List<T> items,
  required String Function(T) labelOf,
  T? selected,
  int columns = 5,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final p = context.palette;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(title, style: context.text.headlineSmall),
              ),
              Flexible(
                child: GridView.count(
                  shrinkWrap: true,
                  crossAxisCount: columns,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: columns >= 5 ? 1.1 : 2.6,
                  children: items.map((item) {
                    final isSel = item == selected;
                    return TapScale(
                      onTap: () => Navigator.pop(context, item),
                      semanticLabel: labelOf(item),
                      semanticSelected: isSel,
                      child: SketchBorder(
                        color: isSel ? p.pen : p.border,
                        width: isSel ? 2.2 : 1.3,
                        seed: labelOf(item).length,
                        fill: isSel ? p.highlighter : null,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              labelOf(item),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleSmall?.copyWith(color: isSel ? p.pen : p.ink),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// "Label: value ▾" written on a line; opens a picker.
class PickerField extends StatelessWidget {
  final String label;
  final String? value;
  final IconData icon;
  final VoidCallback onTap;

  const PickerField({super.key, required this.label, required this.value, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final has = value != null && value!.isNotEmpty;
    return TapScale(
      onTap: onTap,
      scale: 0.98,
      semanticLabel: has ? '$label: $value' : label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.ruled, width: 1.4))),
        child: Row(
          children: [
            Doodle(icon, size: 18, color: p.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.text.labelSmall?.copyWith(color: p.muted)),
                  Text(
                    has ? value! : '……',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleMedium?.copyWith(color: has ? p.pen : p.muted),
                  ),
                ],
              ),
            ),
            Doodle(Icons.expand_more_rounded, size: 20, color: p.muted),
          ],
        ),
      ),
    );
  }
}

/// − value + with pen-drawn boxes (named to avoid clashing with Material Stepper).
///
/// [quickAdds] renders +N chips under the stepper (the fitness/salawat
/// pattern): a ±1-only stepper makes logging 21 Quran pages cost 21 taps
/// and 8,000 manual steps cost 8,000. Chips clamp at [max] and disable
/// there, so a double-tap can never overshoot the cap.
///
/// [editable] makes the value itself typeable in place (same text, same
/// spot — no new surface): quick-adds still cannot reach an exact value
/// like 8,432 steps or 443 sleep minutes without dozens of ±1 taps
/// (flow-cost audit 2026-12-26: 77 taps → tap value, type, Done).
/// Typing commits on Done or on focus loss (tapping Save directly must
/// not eat the typed number), clamps to [min]–[max], accepts
/// Eastern-Arabic digits, and an empty/invalid entry reverts.
class NumberStepper extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final Color color;
  final ValueChanged<int> onChanged;
  final String? unit;
  final List<int> quickAdds;
  final bool editable;

  const NumberStepper({
    super.key,
    required this.value,
    required this.color,
    required this.onChanged,
    this.min = 0,
    this.max = 999,
    this.unit,
    this.quickAdds = const [],
    this.editable = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget btn(IconData i, bool enabled, int next, int seed, String name) => TapScale(
          onTap: enabled ? () => onChanged(next) : null,
          semanticLabel: name,
          child: AnimatedOpacity(
            opacity: enabled ? 1 : 0.35,
            duration: AppMotion.fast,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: SketchBorder(
                color: color,
                seed: seed,
                padding: const EdgeInsets.all(6),
                child: Doodle(i, color: color, size: 20),
              ),
            ),
          ),
        );

    final stepper = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(Icons.remove_rounded, value > min, value - 1, 31, l10n.get('decrease')),
        SizedBox(
          width: 58,
          child: Column(
            children: [
              if (editable)
                _StepperValueField(
                  value: value,
                  min: min,
                  max: max,
                  color: color,
                  unit: unit,
                  onChanged: onChanged,
                )
              else
              Semantics(
                label: unit == null ? '$value' : '$value $unit',
                liveRegion: true,
                child: ExcludeSemantics(
                  child: AnimatedSwitcher(
                    duration: AppMotion.fast,
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: Text(
                      '$value',
                      key: ValueKey(value),
                      style: context.text.headlineMedium?.copyWith(color: color, height: 1),
                    ),
                  ),
                ),
              ),
              if (unit != null) Text(unit!, style: context.text.labelSmall?.copyWith(color: context.palette.muted)),
            ],
          ),
        ),
        btn(Icons.add_rounded, value < max, value + 1, 32, l10n.get('increase')),
      ],
    );
    if (quickAdds.isEmpty) return stepper;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        stepper,
        const SizedBox(height: 2),
        Wrap(
          spacing: 6,
          children: [
            for (final add in quickAdds)
              TapScale(
                key: ValueKey('stepper-quick-$add'),
                minTarget: 48,
                semanticLabel: unit == null ? '+$add' : '+$add $unit',
                onTap: value < max ? () => onChanged((value + add).clamp(min, max)) : null,
                // Recovery for an accidental +N: long-press subtracts the
                // same N (the salawat long-press precedent), clamped at min —
                // otherwise undoing +1000 would cost 1,000 minus taps.
                onLongPress: value > min ? () => onChanged((value - add).clamp(min, max)) : null,
                child: AnimatedOpacity(
                  opacity: value < max ? 1 : 0.35,
                  duration: AppMotion.fast,
                  child: SketchBorder(
                    color: color,
                    seed: add,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Text('+$add', style: context.text.titleSmall?.copyWith(color: color)),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// The typeable value inside an editable [NumberStepper]: the same number
/// in the same place, but tapping it opens the numeric keyboard with the
/// value selected, so typing replaces it. Commit is clamped and happens
/// on Done *and* on focus loss — tapping the sheet's Save with a typed
/// number still focused must save that number, not the old one. Empty or
/// invalid text reverts to the current value instead of zeroing it.
class _StepperValueField extends StatefulWidget {
  final int value;
  final int min;
  final int max;
  final Color color;
  final String? unit;
  final ValueChanged<int> onChanged;

  const _StepperValueField({
    required this.value,
    required this.min,
    required this.max,
    required this.color,
    required this.unit,
    required this.onChanged,
  });

  @override
  State<_StepperValueField> createState() => _StepperValueFieldState();
}

class _StepperValueFieldState extends State<_StepperValueField> {
  late final TextEditingController _controller =
      TextEditingController(text: '${widget.value}');
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (_focus.hasFocus) {
      // Select all: the next keystroke replaces the value instead of
      // appending to it (8432 typed over 8000 must not become 80008432).
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    } else {
      _commit();
    }
  }

  void _commit() {
    final raw = normalizeDigits(_controller.text)
        .replaceAll(',', '')
        .replaceAll('٬', '')
        .replaceAll(' ', '')
        .trim();
    final parsed = int.tryParse(raw);
    if (parsed == null) {
      _controller.text = '${widget.value}';
      return;
    }
    final clamped = parsed.clamp(widget.min, widget.max);
    _controller.text = '$clamped';
    if (clamped != widget.value) widget.onChanged(clamped);
  }

  @override
  void didUpdateWidget(_StepperValueField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // +/- and quick-add taps move the value from outside; mirror it unless
    // the user is mid-typing in this field.
    if (!_focus.hasFocus && _controller.text != '${widget.value}') {
      _controller.text = '${widget.value}';
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      textField: true,
      label: widget.unit == null ? '${widget.value}' : '${widget.value} ${widget.unit}',
      child: TextField(
        key: const ValueKey('stepper-value-input'),
        controller: _controller,
        focusNode: _focus,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        textAlign: TextAlign.center,
        maxLines: 1,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹,٬ ]')),
        ],
        style: context.text.headlineMedium?.copyWith(color: widget.color, height: 1),
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
        onSubmitted: (_) => _focus.unfocus(),
        // Tapping Save (or anywhere else) does not unfocus by itself, so
        // commit explicitly on tap-outside — before the Save handler
        // reads the sheet's local values.
        onTapOutside: (_) {
          _commit();
          _focus.unfocus();
        },
      ),
    );
  }
}
