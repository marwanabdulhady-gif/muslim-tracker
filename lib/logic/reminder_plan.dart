/// One reminder: [same] says everything about it, so two that are alike are
/// the same reminder; [set] hands it to the phone.
typedef PlannedReminder = ({String same, Future<void> Function() set});

/// What the phone was told to remind of. Every tick in the journal plans the
/// next days again, and nearly all of it comes out as it was: only what is
/// different is taken back or set.
class ReminderPlan {
  final Future<void> Function() clear;
  final Future<void> Function(int id) cancel;
  ReminderPlan({required this.clear, required this.cancel});

  Map<int, String>? _set; // null until this run of the app has cleared the old ones
  Future<void> _last = Future.value();

  /// Makes [wanted] what is set. One at a time, in the order they came.
  Future<void> become(Map<int, PlannedReminder> wanted) => _next(() async {
        final set = _set;
        if (set == null) {
          await clear();
        } else {
          for (final id in [...set.keys]) {
            if (wanted.containsKey(id)) continue;
            await cancel(id);
            set.remove(id);
          }
        }
        final now = _set ??= {};
        for (final MapEntry(key: id, value: it) in wanted.entries) {
          if (now[id] == it.same) continue;
          now.remove(id); // if the phone refuses, it's tried again next time
          await it.set();
          now[id] = it.same;
        }
      });

  /// Takes everything back.
  Future<void> empty() => _next(() async {
        await clear();
        _set = {};
      });

  /// [id] was set outside the plan.
  void add(int id) => _set?[id] = '';

  Future<void> _next(Future<void> Function() work) => _last = _last.catchError((_) {}).then((_) => work());
}
