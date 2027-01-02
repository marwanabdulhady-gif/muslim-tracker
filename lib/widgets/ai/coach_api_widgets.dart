import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../services/coach_api.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/paper_button.dart';
import 'ai_widgets.dart' show coachColor;

/// The company, or the address the user typed.
String apiName(ApiSetup s) => s.kind == ApiKind.custom ? Uri.tryParse(s.address)?.host ?? s.address : s.kind.label;

/// Where the user adds, tries, changes or removes their own AI key.
Future<void> showCoachApi(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.palette.paper,
      builder: (_) => const CoachApiSheet(),
    );

/// One line on top of the models: add a key, or what the key is doing.
class ApiRow extends ConsumerWidget {
  const ApiRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(userRoleProvider) == UserRole.child) return const SizedBox.shrink();
    return const Padding(padding: EdgeInsets.only(bottom: 18), child: _ApiSummary());
  }
}

class _ApiSummary extends ConsumerWidget {
  final bool titled;
  const _ApiSummary({this.titled = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final s = ref.watch(apiSetupProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (titled) ...[
        InkText('🔑 ${l10n.get('apTitle')}', style: context.text.titleLarge?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
      ],
      InkText(s == null ? l10n.get('apPitch') : l10n.fmt(s.on ? 'apWorking' : 'apPaused', {'w': apiName(s)}),
          style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.45)),
      const SizedBox(height: 8),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: PaperButton(color: coachColor, label: l10n.get(s == null ? 'apAdd' : 'apManage'), onTap: () => showCoachApi(context)),
      ),
    ]);
  }
}

/// The same in Settings.
class ApiSettingsCard extends ConsumerWidget {
  const ApiSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(userRoleProvider) == UserRole.child) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: SectionCard(
        index: 2,
        title: AppLocalizations.of(context).get('apTitle'),
        emoji: '🔑',
        color: coachColor,
        child: const _ApiSummary(titled: false),
      ),
    );
  }
}

class CoachApiSheet extends ConsumerStatefulWidget {
  const CoachApiSheet({super.key});

  @override
  ConsumerState<CoachApiSheet> createState() => _CoachApiSheetState();
}

class _CoachApiSheetState extends ConsumerState<CoachApiSheet> {
  final _key = TextEditingController(), _address = TextEditingController(), _model = TextEditingController();
  ApiKind _kind = ApiKind.gemini;
  bool _personal = false;
  bool _busy = false;
  String? _error, _good;
  List<ApiModel>? _models; // to choose from, once asked for

  @override
  void dispose() {
    _key.dispose();
    _address.dispose();
    _model.dispose();
    super.dispose();
  }

  String _why(Object e) => AppLocalizations.of(context).get('apErr_${e is ApiProblem ? e.code : 'server'}');

  /// A tiny question with a tool, the way the coach will ask.
  Future<void> _try(ApiSetup s) async {
    await ref.read(coachApiProvider).talk(s, system: 'Answer with the single word: ok', chat: [
      {'role': 'user', 'content': 'hi'},
    ], tools: const [
      ApiTool('read_days', 'Reads the journal. Not needed for a greeting.', {'type': 'object', 'properties': {}}),
    ]).next();
  }

  Future<void> _work(Future<void> Function() job) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = _good = null;
    });
    try {
      await job();
    } catch (e) {
      if (mounted) setState(() => _error = _why(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Tries the key, picks a model that answers, and only then saves.
  Future<void> _save() => _work(() async {
        final l10n = AppLocalizations.of(context);
        final key = cleanKey(_key.text);
        final address = _kind == ApiKind.custom ? cleanAddress(_address.text) : '';
        if (key.isEmpty) return setState(() => _error = l10n.get('apNoKey'));
        if (address == null) return setState(() => _error = l10n.get('apBadAddress'));
        final typed = _kind == ApiKind.custom ? _model.text.trim() : '';
        final s = ApiSetup(kind: _kind, key: key, address: address, personal: _personal);
        final names = typed.isNotEmpty ? [typed] : CoachApi.bestFor(_kind, await ref.read(coachApiProvider).models(s));
        Object why = const ApiProblem('no_model');
        for (final m in names) {
          try {
            await _try(s.copyWith(model: m));
            final kept = await ref.read(apiSetupProvider.notifier).set(s.copyWith(model: m));
            if (!mounted) return;
            _key.clear();
            setState(() => kept ? _good = l10n.get('apSaved') : _error = l10n.get('apNotSaved'));
            return;
          } on ApiProblem catch (e) {
            why = e;
            // another model won't help with these
            if (const ['bad_key', 'no_money', 'offline'].contains(e.code)) break;
          }
        }
        throw why;
      });

  Future<void> _paste() async {
    final t = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (t != null && mounted) setState(() => _key.text = cleanKey(t));
  }

  Widget _switch(String title, String note, bool value, ValueChanged<bool> onChanged) {
    final p = context.palette;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
          InkText(note, style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.35)),
        ]),
      ),
      Switch(value: value, activeThumbColor: coachColor, onChanged: _busy ? null : onChanged),
    ]);
  }

  InputDecoration _box(String hint, {Widget? end}) => InputDecoration(
        hintText: hint,
        isDense: true,
        filled: true,
        fillColor: context.palette.card,
        suffixIcon: end,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
      );

  Widget _field(TextEditingController c, String hint, {bool secret = false, Widget? end}) => TextField(
        controller: c,
        obscureText: secret,
        autocorrect: false,
        enableSuggestions: false,
        textDirection: TextDirection.ltr,
        decoration: _box(hint, end: end),
      );

  Widget _step(int n, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text('$n. $text', style: context.text.bodyLarge?.copyWith(color: context.palette.ink, height: 1.4)),
      );

  List<Widget> _new(AppLocalizations l10n) {
    final p = context.palette;
    final custom = _kind == ApiKind.custom;
    return [
      Text(l10n.get('apPitch'), style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.45)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final k in ApiKind.values)
          ChoiceChip(
            label: InkText(k == ApiKind.custom ? l10n.get('apOther') : k.label),
            selected: _kind == k,
            selectedColor: coachColor.withValues(alpha: 0.18),
            onSelected: _busy ? null : (_) => setState(() => _kind = k),
          ),
      ]),
      const SizedBox(height: 8),
      SketchBorder(
        color: p.border,
        seed: 71,
        fill: p.card,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: InkText(l10n.get('apNote_${_kind.name}'), style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.45)),
      ),
      const SizedBox(height: 14),
      if (custom) ...[
        _field(_address, 'https://example.com/v1'),
        const SizedBox(height: 8),
        _field(_model, l10n.get('apModelHint')),
        const SizedBox(height: 8),
      ] else ...[
        _step(1, l10n.get('apStep1')),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: PaperButton(
              color: coachColor,
              label: l10n.fmt('apOpenPage', {'w': _kind.label}),
              onTap: () => launchUrl(Uri.parse(_kind.keyPage), mode: LaunchMode.externalApplication)),
        ),
        const SizedBox(height: 12),
        _step(2, l10n.get('apStep2')),
        _step(3, l10n.get('apStep3')),
      ],
      _field(_key, l10n.get('apKeyHint'),
          secret: true, end: IconButton(tooltip: l10n.get('apPaste'), onPressed: _paste, icon: const Doodle(Icons.content_paste, size: 20, color: coachColor))),
      const SizedBox(height: 14),
      _switch(l10n.get('apPersonal'), l10n.get('apPersonalNote'), _personal, (v) => setState(() => _personal = v)),
      const SizedBox(height: 10),
      InkText('🔒 ${l10n.fmt('apConsent', {'w': custom ? l10n.get('apThisSite') : _kind.label})}',
          style: context.text.bodySmall?.copyWith(color: p.ink, height: 1.45)),
      const SizedBox(height: 12),
      _status(l10n),
      if (!_busy)
        Align(alignment: AlignmentDirectional.centerStart, child: PaperButton(color: coachColor, label: l10n.get('apTrySave'), onTap: _save)),
    ];
  }

  Widget _status(AppLocalizations l10n) {
    final p = context.palette;
    if (_busy) {
      return Row(children: [
        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: coachColor)),
        const SizedBox(width: 10),
        Expanded(child: Text(l10n.get('apTrying'), style: context.text.bodyMedium?.copyWith(color: p.ink))),
      ]);
    }
    final text = _error ?? _good;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkText(text, style: context.text.bodyLarge?.copyWith(color: _error != null ? p.margin : coachColor, fontWeight: FontWeight.w700, height: 1.4)),
    );
  }

  List<Widget> _saved(AppLocalizations l10n, ApiSetup s) {
    final p = context.palette;
    final n = ref.read(apiSetupProvider.notifier);
    Future<void> change(ApiSetup next) async {
      if (!await n.set(next) && mounted) setState(() => _error = l10n.get('apNotSaved'));
    }

    return [
      _switch(l10n.get('apUse'), l10n.fmt(s.on ? 'apWorking' : 'apPaused', {'w': apiName(s)}), s.on, (v) => change(s.copyWith(on: v))),
      const SizedBox(height: 14),
      _switch(l10n.get('apPersonal'), l10n.get('apPersonalNote'), s.personal, (v) => change(s.copyWith(personal: v))),
      const SizedBox(height: 14),
      Text(l10n.fmt('apModel', {'m': s.model}), style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      _status(l10n),
      if (!_busy)
        Wrap(spacing: 8, runSpacing: 8, children: [
          PaperButton(
              color: coachColor,
              label: l10n.get('apTry'),
              onTap: () => _work(() async {
                    await _try(s);
                    if (mounted) setState(() => _good = l10n.get('apWorks'));
                  })),
          PaperButton(
              color: coachColor,
              label: l10n.get('apModels'),
              onTap: () => _work(() async {
                    final found = await ref.read(coachApiProvider).models(s);
                    if (mounted) setState(() => _models = found);
                  })),
          PaperButton(
              color: p.margin,
              label: l10n.get('apRemove'),
              onTap: () async {
                if (await n.set(null)) {
                  if (mounted) setState(() => _error = _good = _models = null);
                } else if (mounted) {
                  setState(() => _error = l10n.get('apNotSaved'));
                }
              }),
        ]),
      if (_models case final models?) ...[
        const SizedBox(height: 10),
        for (final m in models.take(60))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Doodle(m.id == s.model ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 20, color: coachColor),
            title: Text(m.name, textDirection: TextDirection.ltr, style: context.text.bodyMedium?.copyWith(color: p.ink)),
            onTap: () => _work(() async {
              await _try(s.copyWith(model: m.id));
              await change(s.copyWith(model: m.id));
              if (mounted) setState(() => _good = l10n.get('apWorks'));
            }),
          ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final s = ref.watch(apiSetupProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          InkText('🔑 ${l10n.get('apTitle')}', style: context.text.titleLarge?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          ...(s == null ? _new(l10n) : _saved(l10n, s)),
        ]),
      ),
    );
  }
}
