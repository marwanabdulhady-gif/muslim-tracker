import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'synced_doc.dart';

/// What kind of learning item it is; decides the unit and the illustration.
enum LibType { book, course, series, podcast }

extension LibTypeX on LibType {
  /// l10n key of the unit ("pages", "lessons", "episodes").
  String get unitKey => switch (this) {
        LibType.book => 'unitPages',
        LibType.course => 'unitLessons',
        LibType.series => 'unitEpisodes',
        LibType.podcast => 'unitEpisodes',
      };
  String get labelKey => 'lib_$name';
}

/// A book, course, series or podcast the user is working through.
class LibItem {
  final String id;
  final LibType type;
  final String title;
  final String author;
  final int total; // pages / lessons / episodes
  final int color; // palette index
  final DateTime createdAt;
  final DateTime? finishedAt;
  final Map<String, int> log; // dayKey → units done that day

  const LibItem({
    required this.id,
    required this.type,
    required this.title,
    this.author = '',
    required this.total,
    this.color = 0,
    required this.createdAt,
    this.finishedAt,
    this.log = const {},
  });

  int get done => log.values.fold(0, (a, b) => a + b).clamp(0, total);
  double get progress => total == 0 ? 0 : done / total;
  bool get finished => finishedAt != null || (total > 0 && done >= total);
  int unitsOn(String day) => log[day] ?? 0;

  /// Units done in the [days] days ending on [end] (inclusive).
  int unitsInLast(int days, DateTime end) {
    var sum = 0;
    for (var i = 0; i < days; i++) {
      sum += log[dayKey(end.subtract(Duration(days: i)))] ?? 0;
    }
    return sum;
  }

  LibItem copyWith({
    String? title,
    String? author,
    int? total,
    int? color,
    DateTime? finishedAt,
    bool clearFinished = false,
    Map<String, int>? log,
  }) =>
      LibItem(
        id: id,
        type: type,
        title: title ?? this.title,
        author: author ?? this.author,
        total: total ?? this.total,
        color: color ?? this.color,
        createdAt: createdAt,
        finishedAt: clearFinished ? null : (finishedAt ?? this.finishedAt),
        log: log ?? this.log,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'author': author,
        'total': total,
        'color': color,
        'createdAt': createdAt.toIso8601String(),
        if (finishedAt != null) 'finishedAt': finishedAt!.toIso8601String(),
        'log': log,
      };

  static LibItem fromJson(Map<String, dynamic> j) => LibItem(
        id: j['id'] as String,
        type: LibType.values.firstWhere((t) => t.name == j['type'], orElse: () => LibType.book),
        title: j['title'] as String? ?? '',
        author: j['author'] as String? ?? '',
        total: (j['total'] as num?)?.toInt() ?? 1,
        color: (j['color'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
        finishedAt: DateTime.tryParse(j['finishedAt'] as String? ?? ''),
        log: (j['log'] as Map? ?? const {}).map((k, v) => MapEntry(k as String, (v as num).toInt())),
      );
}

class LibraryNotifier extends SyncedDocNotifier<List<LibItem>> {
  LibraryNotifier() : super('library', const []);

  @override
  List<LibItem> decode(Map<String, dynamic> json) =>
      (json['items'] as List? ?? const []).map((e) => LibItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();

  @override
  Map<String, dynamic> encode(List<LibItem> value) => {'items': value.map((e) => e.toJson()).toList()};

  void add(LibItem item) => save([item, ...state]);

  void remove(String id) => save(state.where((e) => e.id != id).toList());

  void edit(LibItem item) => save([for (final e in state) e.id == item.id ? item : e]);

  /// Sets how many units were done on [day]. Returns true if this finished the item.
  bool setUnits(String id, String day, int units) {
    var justFinished = false;
    save([
      for (final e in state)
        if (e.id != id)
          e
        else
          () {
            final log = {...e.log};
            units <= 0 ? log.remove(day) : log[day] = units;
            var next = e.copyWith(log: log);
            if (!e.finished && next.done >= next.total) {
              next = next.copyWith(finishedAt: DateTime.now());
              justFinished = true;
            } else if (e.finishedAt != null && next.done < next.total) {
              next = next.copyWith(clearFinished: true);
            }
            return next;
          }(),
    ]);
    return justFinished;
  }

  void markFinished(String id, bool finished) => save([
        for (final e in state)
          if (e.id != id) e else finished ? e.copyWith(finishedAt: DateTime.now()) : e.copyWith(clearFinished: true),
      ]);
}

final libraryProvider = StateNotifierProvider<LibraryNotifier, List<LibItem>>((ref) {
  ref.watch(authUserIdProvider); // reload when the account changes
  return LibraryNotifier();
});

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);
