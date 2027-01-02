import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:muslim_leader/services/assistant_hub.dart';
import 'package:muslim_leader/services/assistant_invites.dart';
import 'package:muslim_leader/services/assistant_links.dart';

/// The server's side of letting assistants in, in memory.
class Door implements AssistantInvites, AssistantHub, AssistantLinks {
  static const code = '7KQ4-M2XP-9HTR';
  static final key = 'wanas_${'ab' * 32}';

  final invites = <AssistantInvite>[];
  final guests = <AssistantGrant>[];
  final links = <AssistantLink>[];
  final seen = <AssistantRead>[];
  Duration life = const Duration(minutes: 10);
  Object? error;
  int _n = 0;

  late final overrides = <Override>[
    assistantInvitesProvider.overrideWithValue(this),
    assistantHubProvider.overrideWithValue(this),
    assistantLinksProvider.overrideWithValue(this),
  ];

  AssistantInvite coming(String name, {bool knocked = false, Set<AssistantPart> parts = const {AssistantPart.worship}, bool send = false}) {
    final it = AssistantInvite(id: '${_n++}', name: name, parts: {...parts}, canSend: send, codeUntil: DateTime.now().add(life));
    invites.add(it);
    if (knocked) knock();
    return it;
  }

  void knock([int number = 47]) {
    final it = invites.removeLast();
    invites.add(AssistantInvite(id: it.id, name: it.name, parts: it.parts, canSend: it.canSend, codeUntil: it.codeUntil, number: number, knocked: true));
  }

  @override
  Future<(AssistantInvite, String)> make(String name, Set<AssistantPart> parts, {required bool canSend}) async {
    if (error case final e?) throw e;
    return (coming(name, parts: parts, send: canSend), code);
  }

  @override
  Future<AssistantInvite?> latest() async => invites.lastOrNull;

  @override
  Future<void> open(AssistantInvite it) async {
    invites.removeWhere((x) => x.id == it.id);
    guests.add(AssistantGrant(clientId: 'key:${it.id}', name: it.name, parts: it.parts, canSend: it.canSend));
  }

  @override
  Future<void> drop(String id) async => invites.removeWhere((x) => x.id == id);

  @override
  Future<String> keyFor(String id) async {
    await open(invites.firstWhere((x) => x.id == id));
    return key;
  }

  @override
  Future<List<AssistantGrant>> grants() async => [...guests];

  @override
  Future<void> remove(String clientId) async => guests.removeWhere((g) => g.clientId == clientId);

  @override
  Future<void> change(AssistantGrant g) async => guests[guests.indexWhere((x) => x.clientId == g.clientId)] = g;

  @override
  Future<void> bringBack(AssistantGrant g) async => guests.insert(0, g);

  @override
  Future<List<AssistantRead>> reads() async => [...seen];

  @override
  Future<List<InboxItem>> waiting() async => const [];

  @override
  Future<void> mark(String id, String status) async {}

  @override
  Future<List<AssistantLink>> all() async => [...links];

  @override
  Future<void> close(String id) async => links.removeWhere((l) => l.id == id);
}
