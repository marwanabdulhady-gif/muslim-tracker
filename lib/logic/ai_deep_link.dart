import '../data/docs/expenses.dart';

/// Deep-link contract for AI assistants and automations.
///
/// An assistant (Muse, Shortcuts, Tasker, a chat link) can *propose* an
/// expense by opening:
///
///   muslimtracker://add-expense?amount=45.5&category=food&note=غداء&day=2026-12-25&currency=SAR
///
/// The link never writes anything by itself. Parsing produces a draft
/// that the app must show to the user for explicit confirmation before
/// saving — a link can be sent by anyone, so it is a suggestion, not an
/// instruction. Unknown parameters are ignored; invalid values reject
/// the whole link rather than guessing.
class AssistantExpenseDraft {
  final double amount;
  final String category;
  final String note;
  final String day; // yyyy-MM-dd, '' = today (resolved by the UI)
  final String currency; // '' = the user's saved currency
  const AssistantExpenseDraft({
    required this.amount,
    this.category = 'other',
    this.note = '',
    this.day = '',
    this.currency = '',
  });

  /// Always true: drafts from links require human confirmation.
  bool get requiresConfirmation => true;

  Expense toExpense({required String id, required String today}) => Expense(
        id: id,
        day: day.isEmpty ? today : day,
        amount: amount,
        category: category,
        note: note,
        source: 'assistant',
      );
}

class AssistantDeepLink {
  static const scheme = 'muslimtracker';
  static const maxAmount = 1000000.0;
  static const maxNoteLength = 200;

  static final _dayRe = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Regex shape is not enough: 2026-02-30 would break month grouping
  /// and sorting once saved. DateTime normalizes overflow, so a real
  /// day must round-trip its components.
  static bool _isRealDay(String day) {
    final m = _dayRe.firstMatch(day);
    if (m == null) return false;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    final dt = DateTime.utc(y, mo, d);
    return dt.year == y && dt.month == mo && dt.day == d;
  }

  /// Parses [uri]; returns null for anything that is not a valid
  /// add-expense proposal.
  static AssistantExpenseDraft? parse(Uri uri) {
    if (uri.scheme != scheme) return null;
    final action = uri.host.isNotEmpty ? uri.host : uri.pathSegments.firstOrNull;
    if (action != 'add-expense') return null;
    final q = uri.queryParameters;

    final amount = double.tryParse(q['amount'] ?? '');
    // tryParse accepts NaN/Infinity and NaN comparisons are all false,
    // so finiteness must be checked explicitly or a NaN expense poisons
    // every total it joins.
    if (amount == null || !amount.isFinite || amount <= 0 || amount > maxAmount) {
      return null;
    }

    var category = q['category'] ?? 'other';
    if (!expenseCategories.any((c) => c.id == category)) category = 'other';

    var note = (q['note'] ?? '').trim();
    if (note.length > maxNoteLength) note = note.substring(0, maxNoteLength);

    var day = q['day'] ?? '';
    if (day.isNotEmpty && !_isRealDay(day)) return null;

    var currency = (q['currency'] ?? '').toUpperCase();
    if (currency.isNotEmpty && !expenseCurrencies.contains(currency)) {
      return null;
    }

    return AssistantExpenseDraft(
      amount: amount,
      category: category,
      note: note,
      day: day,
      currency: currency,
    );
  }

  /// Parses a task proposal: muslimtracker://add-task?title=...&note=...
  /// Same rule as expenses: a suggestion the user confirms, never a write.
  static AssistantTaskDraft? parseTask(Uri uri) {
    if (uri.scheme != scheme) return null;
    final action = uri.host.isNotEmpty ? uri.host : uri.pathSegments.firstOrNull;
    if (action != 'add-task') return null;
    final q = uri.queryParameters;
    var title = (q['title'] ?? '').trim();
    if (title.isEmpty) return null;
    if (title.length > maxNoteLength) title = title.substring(0, maxNoteLength);
    var note = (q['note'] ?? '').trim();
    if (note.length > maxNoteLength) note = note.substring(0, maxNoteLength);
    return AssistantTaskDraft(title: title, note: note);
  }

  /// Parses a health proposal: muslimtracker://add-health?steps=8000&sleep=420&exercise=20
  /// Bridge until native Health Connect/HealthKit reading ships: an
  /// automation or assistant that already has the numbers proposes them,
  /// the user confirms in-app, nothing is read or written silently.
  static AssistantHealthDraft? parseHealth(Uri uri) {
    if (uri.scheme != scheme) return null;
    final action = uri.host.isNotEmpty ? uri.host : uri.pathSegments.firstOrNull;
    if (action != 'add-health') return null;
    final q = uri.queryParameters;
    int? value(String key, int max) {
      final raw = q[key];
      if (raw == null || raw.trim().isEmpty) return null;
      final n = int.tryParse(raw.trim());
      if (n == null || n < 0 || n > max) return -1;
      return n;
    }
    final steps = value('steps', 200000);
    final sleep = value('sleep', 1440);
    final exercise = value('exercise', 1440);
    if ([steps, sleep, exercise].any((v) => v == -1)) return null;
    if (steps == null && sleep == null && exercise == null) return null;
    return AssistantHealthDraft(steps: steps, sleepMinutes: sleep, exerciseMinutes: exercise);
  }

  static Uri buildHealthLink(AssistantHealthDraft d) => Uri(
        scheme: scheme,
        host: 'add-health',
        queryParameters: {
          if (d.steps != null) 'steps': '${d.steps}',
          if (d.sleepMinutes != null) 'sleep': '${d.sleepMinutes}',
          if (d.exerciseMinutes != null) 'exercise': '${d.exerciseMinutes}',
        },
      );

  static Uri buildTaskLink(AssistantTaskDraft d) => Uri(
        scheme: scheme,
        host: 'add-task',
        queryParameters: {
          'title': d.title,
          if (d.note.isNotEmpty) 'note': d.note,
        },
      );

  /// Parses a bank-message link: muslimtracker://bank-message?text=...
  ///
  /// This is the iOS automatic-reading channel: iOS gives no app SMS
  /// permission, but a one-time Shortcuts personal automation (Message
  /// trigger, Run Immediately, iOS 17+) can open this link with the
  /// incoming bank text URL-encoded. The text is then classified like
  /// any shared bank message — codes stripped, expense proposed,
  /// nothing saved without the user's tap. Returns the raw text, or
  /// null when the link is not a bank-message link.
  static String? parseBankMessage(Uri uri) {
    if (uri.scheme != scheme) return null;
    final action = uri.host.isNotEmpty ? uri.host : uri.pathSegments.firstOrNull;
    if (action != 'bank-message') return null;
    final text = (uri.queryParameters['text'] ?? '').trim();
    if (text.isEmpty || text.length > 2000) return null;
    final sender = (uri.queryParameters['sender'] ?? '').trim();
    return sender.isEmpty ? text : '$sender\n$text';
  }

  static Uri buildBankMessageLink(String text, {String sender = ''}) => Uri(
        scheme: scheme,
        host: 'bank-message',
        queryParameters: {
          'text': text,
          if (sender.isNotEmpty) 'sender': sender,
        },
      );

  /// Builds a proposal link an assistant can hand to the user.
  static Uri buildExpenseLink(AssistantExpenseDraft d) => Uri(
        scheme: scheme,
        host: 'add-expense',
        queryParameters: {
          'amount': d.amount.toString(),
          'category': d.category,
          if (d.note.isNotEmpty) 'note': d.note,
          if (d.day.isNotEmpty) 'day': d.day,
          if (d.currency.isNotEmpty) 'currency': d.currency,
        },
      );
}


/// A task an assistant proposes for today; confirmed by the user in-app.
class AssistantTaskDraft {
  final String title;
  final String note;
  const AssistantTaskDraft({required this.title, this.note = ''});
  bool get requiresConfirmation => true;
  String get displayText => note.isEmpty ? title : '$title\n$note';
}

/// Health numbers an assistant/automation proposes; confirmed by the user.
class AssistantHealthDraft {
  final int? steps;
  final int? sleepMinutes;
  final int? exerciseMinutes;
  const AssistantHealthDraft({this.steps, this.sleepMinutes, this.exerciseMinutes});
  bool get requiresConfirmation => true;
}
