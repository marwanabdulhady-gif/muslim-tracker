import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'synced_doc.dart';

/// A good deed the house could do, as someone wrote it.
@immutable
class JarIdea {
  final String id, text, by; // [by] may be empty
  const JarIdea({required this.id, required this.text, this.by = ''});

  Map<String, String> toJson() => {'id': id, 'text': text, 'by': by};
  static JarIdea? read(Object? j) => j is Map && j['id'] is String && j['text'] is String ? JarIdea(id: j['id'] as String, text: j['text'] as String, by: '${j['by'] ?? ''}') : null;
}

/// A paper out of the jar: just drawn, kept for [month], or done.
@immutable
class JarPaper {
  final JarIdea idea;
  final String month; // yyyy-MM
  final bool kept, done;
  const JarPaper(this.idea, this.month, {this.kept = false, this.done = false});

  JarPaper copyWith({String? month, bool? kept, bool? done}) => JarPaper(idea, month ?? this.month, kept: kept ?? this.kept, done: done ?? this.done);
  Map<String, dynamic> toJson() => {'id': idea.id, 'idea': idea.toJson(), 'month': month, 'kept': kept, 'done': done};
  static JarPaper? read(Object? j) {
    final idea = j is Map ? JarIdea.read(j['idea']) : null;
    final month = '${j is Map ? j['month'] : ''}';
    return idea == null || !RegExp(r'^\d{4}-\d\d$').hasMatch(month) ? null : JarPaper(idea, month, kept: (j as Map)['kept'] == true, done: j['done'] == true);
  }
}

String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

/// The house's jar: folded ideas, the paper that is out, and what was done.
@immutable
class HouseJar {
  final List<JarIdea> ideas;
  final JarPaper? paper;
  final List<JarPaper> memories; // the newest first
  const HouseJar({this.ideas = const [], this.paper, this.memories = const []});

  /// A deed that was done stays out until its month is over.
  JarPaper? out(String month) => paper != null && paper!.done && paper!.month != month ? null : paper;
  List<JarPaper> past(String month) => [if (paper != null && out(month) == null) paper!, ...memories];
}

/// The jar is saved with the account, like the other documents, so it comes back
/// on a new phone. The family doesn't share one jar yet: each account has its own.
final houseJarProvider = StateNotifierProvider<HouseJarNotifier, HouseJar>((ref) {
  ref.watch(authUserIdProvider);
  return HouseJarNotifier();
});

class HouseJarNotifier extends SyncedDocNotifier<HouseJar> {
  final math.Random _chance;
  HouseJarNotifier({math.Random? chance})
      : _chance = chance ?? math.Random(),
        super('houseJar', const HouseJar());

  /// When two phones are combined, a paper may come back in the jar beside the
  /// one that is out or done: it is one paper, and it stays where it got to.
  @override
  HouseJar decode(Map<String, dynamic> json) {
    List<T> all<T extends Object>(Object? from, T? Function(Object?) read) => from is List ? from.map(read).nonNulls.toList() : [];
    final memories = all(json['memories'], JarPaper.read)..sort((a, b) => b.month.compareTo(a.month));
    final done = {for (final m in memories) m.idea.id};
    var paper = JarPaper.read(json['paper']);
    if (paper != null && done.contains(paper.idea.id)) paper = null;
    return HouseJar(
      ideas: [for (final i in all(json['ideas'], JarIdea.read)) if (i.id != paper?.idea.id && !done.contains(i.id)) i],
      paper: paper,
      memories: memories,
    );
  }

  @override
  Map<String, dynamic> encode(HouseJar value) => {
        'ideas': [for (final i in value.ideas) i.toJson()],
        if (value.paper case final p?) 'paper': p.toJson(),
        'memories': [for (final m in value.memories) m.toJson()],
      };

  JarIdea write(String text, {String by = ''}) {
    final idea = JarIdea(id: '${DateTime.now().microsecondsSinceEpoch}', text: text.trim(), by: by.trim());
    save(HouseJar(ideas: [...state.ideas, idea], paper: state.paper, memories: state.memories));
    return idea;
  }

  void takeBack(String id) {
    if (mounted) save(HouseJar(ideas: [for (final i in state.ideas) if (i.id != id) i], paper: state.paper, memories: state.memories));
  }

  /// One paper by chance. The one that was out, if nobody kept it, goes back
  /// in after, so that another always comes; a deed that was done is kept.
  void draw(String month) {
    final was = state.paper;
    if (state.ideas.isEmpty || was != null && was.kept && !was.done) return;
    final idea = state.ideas[_chance.nextInt(state.ideas.length)];
    save(HouseJar(
      ideas: [for (final i in state.ideas) if (i.id != idea.id) i, if (was != null && !was.kept) was.idea],
      paper: JarPaper(idea, month),
      memories: [if (was != null && was.done) was, ...state.memories],
    ));
  }

  void keep(String month) {
    if (state.paper case final p?) save(HouseJar(ideas: state.ideas, paper: p.copyWith(month: month, kept: true), memories: state.memories));
  }

  /// The paper goes back in the jar.
  void putBack() {
    if (state.paper case final p? when !p.done) save(HouseJar(ideas: [...state.ideas, p.idea], memories: state.memories));
  }

  /// Done is of the month it was done in.
  void done(bool yes, String month) {
    if (state.paper case final p?) save(HouseJar(ideas: state.ideas, paper: p.copyWith(done: yes, month: month), memories: state.memories));
  }

  /// Rubs out one of the deeds that were done; gives the way to bring it back.
  void Function() forget(JarPaper what) {
    final was = state;
    save(HouseJar(ideas: was.ideas, paper: identical(was.paper, what) ? null : was.paper, memories: [for (final m in was.memories) if (!identical(m, what)) m]));
    return () {
      if (mounted) save(was);
    };
  }
}
