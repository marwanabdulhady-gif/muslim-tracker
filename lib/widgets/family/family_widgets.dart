import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/family/family.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../illustrations/base.dart' show pingPong;
import '../illustrations/flipbook.dart';
import '../journal/decor.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/motion.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import 'khatma_together.dart';

const familyColor = Color(0xFFEA580C);
const familyAvatars = ['🧔', '👩', '👨', '🧕', '👦', '👧', '👴', '👵', '🧒', '🙂'];
const cheerEmojis = ['👏', '💪', '🤲', '❤️', '🌟', '🔥'];
const cheerMessageKeys = ['cheer1', 'cheer2', 'cheer3', 'cheer4', 'cheer5', 'cheer6'];

/// The circle of this [kind]: the family, or the friends.
StateNotifierProvider<FamilyGroupNotifier, FamilyState> circleOf(String kind) => kind == 'friends' ? friendsProvider : familyProvider;

/// The family's words, or the friends' where they differ.
String circleWord(AppLocalizations l10n, String kind, String key) {
  if (kind != 'friends') return l10n.get(key);
  final theirs = key.replaceFirst('family', 'friends');
  final w = l10n.get(theirs);
  return w == theirs ? l10n.get(key) : w;
}

class FamilyCard extends ConsumerStatefulWidget {
  final int index;
  final String kind;
  const FamilyCard({super.key, this.index = 0, this.kind = 'family'});

  @override
  ConsumerState<FamilyCard> createState() => _FamilyCardState();
}

class _FamilyCardState extends ConsumerState<FamilyCard> {
  @override
  void initState() {
    super.initState();
    // Seeing the card counts as reading your cheers.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Future.delayed(const Duration(seconds: 3), () => mounted ? ref.read(circleOf(widget.kind).notifier).markAllSeen() : null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final kind = widget.kind;
    final s = ref.watch(circleOf(kind));
    final p = context.palette;

    Widget body;
    if (s.loading) {
      body = const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
    } else if (!s.signedIn) {
      body = Text(circleWord(l10n, kind, 'familySignIn'), style: context.text.bodyLarge?.copyWith(color: p.muted));
    } else if (s.family == null) {
      body = _NoFamily(kind: kind, error: s.error);
    } else {
      body = _FamilyBody(kind: kind, state: s);
    }

    return SectionCard(
      index: widget.index,
      title: circleWord(l10n, kind, 'familyTitle'),
      emoji: kind == 'friends' ? '🤝' : '👨‍👩‍👧‍👦',
      color: familyColor,
      paper: PaperKind.dots,
      trailing: s.family == null
          ? null
          : IconButton(
              tooltip: l10n.get('refresh'),
              icon: Doodle(Icons.refresh_rounded, color: p.muted),
              onPressed: () => ref.read(circleOf(kind).notifier).load(),
            ),
      child: AnimatedSwitcher(duration: AppMotion.medium, child: KeyedSubtree(key: ValueKey(s.family?.id ?? s.loading), child: body)),
    );
  }
}

class _NoFamily extends ConsumerWidget {
  final String kind;
  final String? error;
  const _NoFamily({required this.kind, this.error});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final (i, e) in (kind == 'friends' ? ['🧔', '👨', '🧕', '👩'] : ['👨', '👩', '👧', '👦']).indexed)
              AnimatedEmoji(e, motion: EmojiMotion.bounce, size: 34, active: true)
                  .animate(delay: (120 * i).ms)
                  .fadeIn()
                  .slideY(begin: 0.4, curve: Curves.easeOutBack),
          ]),
        ),
        const SizedBox(height: 8),
        Text(circleWord(l10n, kind, 'familyPitch'), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.5)),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: familyColor, padding: const EdgeInsets.symmetric(vertical: 12)),
          icon: const Doodle(Icons.add_home_rounded),
          label: Text(circleWord(l10n, kind, 'familyCreate')),
          onPressed: () => _familySheet(context, ref, kind, join: false),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: familyColor, padding: const EdgeInsets.symmetric(vertical: 12)),
          icon: const Doodle(Icons.vpn_key_rounded),
          label: Text(l10n.get('familyJoin')),
          onPressed: () => _familySheet(context, ref, kind, join: true),
        ),
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(l10n.get('familyOffline'), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.margin)),
        ],
      ],
    );
  }
}

Future<void> _familySheet(BuildContext context, WidgetRef ref, String kind, {required bool join}) async {
  final l10n = AppLocalizations.of(context);
  final first = TextEditingController();
  final me = TextEditingController();
  var avatar = familyAvatars.first;
  String? error;
  var busy = false;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkText(join ? '🔑 ${l10n.get('familyJoin')}' : '${kind == 'friends' ? '🤝' : '🏡'} ${circleWord(l10n, kind, 'familyCreate')}', style: ctx.text.headlineSmall),
                const SizedBox(height: 8),
                TextField(
                  controller: first,
                  textCapitalization: join ? TextCapitalization.characters : TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: join ? l10n.get('familyCode') : circleWord(l10n, kind, 'familyName')),
                ),
                TextField(controller: me, decoration: InputDecoration(labelText: circleWord(l10n, kind, 'familyYourName'))),
                const SizedBox(height: 10),
                Text(l10n.get('familyAvatar'), style: ctx.text.titleSmall),
                const SizedBox(height: 4),
                Wrap(spacing: 4, children: [
                  for (final a in familyAvatars)
                    ChoiceChip(label: Text(a, style: const TextStyle(fontSize: 20)), selected: avatar == a, onSelected: (_) => setState(() => avatar = a)),
                ]),
                if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: Colors.red))),
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: familyColor, padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: busy
                      ? null
                      : () async {
                          if (first.text.trim().isEmpty || me.text.trim().isEmpty) {
                            setState(() => error = l10n.get('familyFillBoth'));
                            return;
                          }
                          setState(() => busy = true);
                          final n = ref.read(circleOf(kind).notifier);
                          final err = join
                              ? await n.join(first.text, me.text.trim(), avatar)
                              : await n.create(first.text.trim(), me.text.trim(), avatar);
                          // a code is the circle's own: a friends' code opens the friends, whichever page it was typed on
                          if (join && err == null) {
                            ref.read(familyProvider.notifier).load();
                            ref.read(friendsProvider.notifier).load();
                          }
                          if (!ctx.mounted) return;
                          if (err == null) {
                            Navigator.pop(ctx);
                            if (context.mounted) Celebration.burst(context, count: 60);
                          } else {
                            setState(() {
                              busy = false;
                              error = err.contains('not found') ? circleWord(l10n, kind, 'familyBadCode') : l10n.get('familyOffline');
                            });
                          }
                        },
                  child: busy
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(l10n.get(join ? 'familyJoinGo' : 'familyCreateGo')),
                ),
              ],
            ),
          ),
        ),
      );
    }),
  );
}

class _FamilyBody extends ConsumerWidget {
  final String kind;
  final FamilyState state;
  const _FamilyBody({required this.kind, required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final fam = state.family!;
    final me = state.myId;
    final others = state.members.where((m) => m.userId != me).toList();
    final mine = state.members.where((m) => m.userId == me).toList();
    final ordered = [...mine, ...others];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: InkText('${kind == 'friends' ? '🤝' : '🏡'} ${fam.name}', style: context.text.titleLarge?.copyWith(color: p.ink))),
            TapScale(
              onTap: () {
                Clipboard.setData(ClipboardData(text: fam.code));
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(circleWord(l10n, kind, 'familyCodeCopied').replaceAll('{code}', fam.code))));
              },
              child: SketchBorder(
                color: familyColor,
                seed: 9,
                fill: familyColor.withValues(alpha: 0.08),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Doodle(Icons.copy_rounded, size: 14, color: familyColor),
                  const SizedBox(width: 4),
                  Text('${l10n.get('familyCode')}: ${fam.code}',
                      style: context.text.labelLarge?.copyWith(color: familyColor, fontWeight: FontWeight.w800, letterSpacing: 1)),
                ]),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(others.isEmpty ? circleWord(l10n, kind, 'familyInviteHint') : l10n.get('familyTapToCheer'),
            style: context.text.labelMedium?.copyWith(color: p.muted)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < ordered.length; i++)
              _MemberTile(kind: kind, member: ordered[i], day: state.today[ordered[i].userId], isMe: ordered[i].userId == me, index: i),
          ],
        ),
        const SizedBox(height: 18),
        KhatmaTogether(kind: kind, state: state, circle: false),
        if (state.inbox.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(children: [
            Highlight(
              color: p.highlighter,
              child: InkText('💌 ${l10n.get('cheersForYou')}', style: context.text.titleMedium?.copyWith(color: p.ink)),
            ),
            if (state.unseen > 0) ...[
              const SizedBox(width: 6),
              FlipMove(
                smooth: true, // rests with the drawings
                move: (beat) {
                  final k = 1 + 0.15 * pingPong(beat % 36 / 36);
                  return Matrix4.diagonal3Values(k, k, 1);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(color: familyColor, borderRadius: BorderRadius.circular(10)),
                  child: Text('${state.unseen}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 8),
          for (var i = 0; i < state.inbox.take(5).length; i++) _CheerNote(cheer: state.inbox[i], state: state, index: i),
        ],
        const SizedBox(height: 6),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(circleWord(l10n, kind, 'familyLeave')),
                  content: Text(circleWord(l10n, kind, 'familyLeaveAsk')),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.get('cancel'))),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: Text(circleWord(l10n, kind, 'familyLeave'))),
                  ],
                ),
              );
              if (ok == true) await ref.read(circleOf(kind).notifier).leave();
            },
            child: Text(circleWord(l10n, kind, 'familyLeave'), style: context.text.labelMedium?.copyWith(color: p.muted)),
          ),
        ),
      ],
    );
  }
}

class _MemberTile extends ConsumerWidget {
  final String kind;
  final FamilyMember member;
  final MemberDay? day;
  final bool isMe;
  final int index;
  const _MemberTile({required this.kind, required this.member, required this.day, required this.isMe, required this.index});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final pct = day?.percent ?? 0;
    return Semantics(
      button: !isMe,
      label: '${member.name} $pct%',
      child: TapScale(
        onTap: isMe ? null : () => _cheerSheet(context, ref, kind, member),
        child: SizedBox(
          width: 92,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  SketchRing(
                    progress: pct / 100,
                    size: 66,
                    stroke: 3,
                    color: familyColor,
                    track: p.border.withValues(alpha: 0.4),
                    seed: index + 40,
                    child: AnimatedEmoji(member.avatar, motion: EmojiMotion.float, size: 32, active: pct >= 100),
                  ),
                  if (day?.mood != null)
                    PositionedDirectional(top: -4, end: -2, child: Text(day!.mood!, style: const TextStyle(fontSize: 18))),
                  if (!isMe)
                    PositionedDirectional(
                      bottom: -4,
                      end: -2,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(color: p.card, shape: BoxShape.circle, border: Border.all(color: familyColor)),
                        child: const InkText('👏', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(isMe ? '${member.name} (${l10n.get('you')})' : member.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: p.ink)),
              InkText(day == null ? l10n.get('familyNoLogYet') : '$pct% · 🕌 ${day!.fard}/5',
                  style: context.text.labelSmall?.copyWith(color: p.muted)),
            ],
          ),
        ),
      ).animate(delay: (80 * index).ms).fadeIn(duration: 300.ms).scaleXY(begin: 0.7, end: 1, curve: Curves.easeOutBack),
    );
  }
}

Future<void> _cheerSheet(BuildContext context, WidgetRef ref, String kind, FamilyMember to) async {
  final l10n = AppLocalizations.of(context);
  var emoji = cheerEmojis.first;
  var msgKey = cheerMessageKeys.first;
  final custom = TextEditingController();

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      final p = ctx.palette;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  AnimatedEmoji(to.avatar, size: 36, motion: EmojiMotion.bounce, active: true),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l10n.fmt('cheerTitle', {'name': to.name}), style: ctx.text.headlineSmall)),
                ]),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final e in cheerEmojis)
                      TapScale(
                        onTap: () => setState(() => emoji = e),
                        child: AnimatedScale(
                          scale: emoji == e ? 1.35 : 1,
                          duration: AppMotion.fast,
                          curve: Curves.easeOutBack,
                          child: Text(e, style: TextStyle(fontSize: 30, color: emoji == e ? null : Colors.black.withValues(alpha: 0.5))),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final k in cheerMessageKeys)
                    ChoiceChip(
                      label: Text(l10n.get(k)),
                      selected: msgKey == k && custom.text.isEmpty,
                      selectedColor: familyColor.withValues(alpha: 0.2),
                      onSelected: (_) => setState(() {
                        msgKey = k;
                        custom.clear();
                      }),
                    ),
                ]),
                TextField(
                  controller: custom,
                  maxLength: 200,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: l10n.get('cheerOwn'), counterText: ''),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: familyColor, padding: const EdgeInsets.symmetric(vertical: 14)),
                  icon: EmojiGlyph(emoji, size: (18) * 1.1),
                  label: Text(l10n.get('cheerSend'), style: ctx.text.titleMedium?.copyWith(color: Colors.white)),
                  onPressed: () async {
                    final msg = custom.text.trim().isNotEmpty ? custom.text.trim() : l10n.get(msgKey);
                    final err = await ref.read(circleOf(kind).notifier).cheer(to.userId, emoji, msg);
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    if (!context.mounted) return;
                    if (err == null) {
                      Celebration.burst(context, count: 50);
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: InkText(l10n.fmt('cheerSent', {'name': to.name}))));
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('familyOffline'))));
                    }
                  },
                ),
                Text(l10n.get('cheerPrivacy'), textAlign: TextAlign.center, style: ctx.text.labelSmall?.copyWith(color: p.muted)),
              ],
            ),
          ),
        ),
      );
    }),
  );
}

class _CheerNote extends StatelessWidget {
  final Cheer cheer;
  final FamilyState state;
  final int index;
  const _CheerNote({required this.cheer, required this.state, required this.index});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const colors = [Color(0xFFFFE98A), Color(0xFFFFD6E2), Color(0xFFD7F0E3), Color(0xFFD9E4FF)];
    final note = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: StickyNote(
        color: colors[index % colors.length],
        angle: index.isEven ? -0.012 : 0.012,
        edge: StickyNote.edgeFor(index),
        curl: index.isOdd,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          children: [
            AnimatedEmoji(cheer.emoji, motion: EmojiMotion.pulse, size: 28, active: !cheer.seen),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cheer.message, style: context.text.titleMedium?.copyWith(color: const Color(0xFF2B2B2B))),
                  Text('— ${state.avatarOf(cheer.fromUser)} ${state.nameOf(cheer.fromUser)}',
                      style: context.text.labelMedium?.copyWith(color: const Color(0xFF6B6B6B))),
                ],
              ),
            ),
            if (!cheer.seen) Container(width: 8, height: 8, decoration: BoxDecoration(color: p.margin, shape: BoxShape.circle)),
          ],
        ),
      ),
    );
    return cheer.seen
        ? note
        : note.animate().fadeIn(duration: 300.ms).slideX(begin: 0.2).then().shake(hz: 3, rotation: 0.02, duration: 500.ms);
  }
}
