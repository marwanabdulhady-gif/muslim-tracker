import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/data/family/family.dart';
import 'package:muslim_leader/data/halaqa.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async => openTestBoxes());

  test('a khatma read together: parts taken, read, given back, and the next one', () async {
    final b = MemoryFamilyBackend();
    final n = FamilyGroupNotifier(b);
    await Future<void>.delayed(Duration.zero);
    await n.create('Home', 'Dad', '🧔');
    expect(n.state.khatma.read, 0);
    expect(await n.takePart(3), isNull);
    expect(n.state.khatma.of(3)!.taker, 'me');
    expect(await n.takePart(3), isNotNull, reason: 'a part is taken once');
    await n.markPart(3, true);
    expect(n.state.khatma.read, 1);
    await n.dropPart(3);
    expect(n.state.khatma.of(3), isNotNull, reason: 'a part read is kept');
    for (var j = 1; j <= 30; j++) {
      if (j == 3) continue;
      await n.takePart(j);
      await n.markPart(j, true);
    }
    expect(n.state.khatma.finished, isTrue);
    await n.takePart(1);
    expect(n.state.khatma.round, 2);
    expect(n.state.khatma.read, 0);
    n.dispose();
  });

  test('the friends are a circle of their own', () async {
    final b = MemoryFamilyBackend();
    final friends = FamilyGroupNotifier(b, kind: 'friends');
    final family = FamilyGroupNotifier(b);
    await Future<void>.delayed(Duration.zero);
    await friends.create('Thursday', 'Marwan', '🧔');
    await family.load();
    expect(friends.state.family!.kind, 'friends');
    expect(family.state.family, isNull);
    friends.dispose();
    family.dispose();
  });

  test('the halaqa hears only counts, and leaves when the mushaf closes', () async {
    Hive.box('settings').put('halaqaOn', true);
    final b = MemoryHalaqa({5: 7, 9: 2});
    final n = HalaqaNotifier(b);
    n.on(5);
    await Future<void>.delayed(const Duration(milliseconds: 2200));
    expect(n.state!.here, 7);
    expect(n.state!.everywhere, 9);
    n.on(0);
    expect(b.at, 0);
    n.set(false, 5);
    expect(n.state, isNull);
    n.dispose();
  });
}
