import '../data/docs/expenses.dart' show Expense;
import 'bank_sms.dart' show BankTxn, normalizeMerchantKey;

/// Connection state as the person experiences it, not as two loose
/// booleans. `needsPermission` is the revoked-in-Settings case: the
/// person turned bank reading on in the app, so calling it simply
/// "Off" is wrong and hides the one step that fixes it.
enum BankLinkState { unknown, off, needsPermission, on }

BankLinkState bankLinkState({required bool smsOn, required bool? permission}) {
  if (permission == null) return BankLinkState.unknown;
  if (smsOn && permission) return BankLinkState.on;
  if (smsOn && !permission) return BankLinkState.needsPermission;
  return BankLinkState.off;
}

/// Gate for the automatic bank-read check (launch + resume).
///
/// Three failure modes this removes, all seen in the previous
/// timestamp-only throttle:
/// - The throttle was consumed before eligibility was known, so a
///   launch with reading off (or permission not yet granted) blocked
///   the automatic check for 30 minutes even after the person turned
///   it on in Settings and came back. Ineligible checks now release
///   the gate without consuming anything ([abandoned]).
/// - Launch and resume could run the check concurrently and stack
///   two confirmation sheets. [tryBegin] is single-flight.
/// - A failed read was indistinguishable from a successful one, so
///   recovery waited the full success throttle. Failures back off
///   briefly and grow (5, 10, 20… capped), successes reset.
///
/// Pure and clock-injected so the whole policy is unit-testable.
class AutoImportGate {
  AutoImportGate({
    this.successThrottle = const Duration(minutes: 30),
    this.failureBase = const Duration(minutes: 5),
    this.failureCap = const Duration(minutes: 30),
  });

  final Duration successThrottle;
  final Duration failureBase;
  final Duration failureCap;

  bool _inFlight = false;
  DateTime? _nextAllowed;
  int _failures = 0;

  /// Back to a fresh gate (tests; also a manual "check now" could use it).
  void reset() {
    _inFlight = false;
    _nextAllowed = null;
    _failures = 0;
  }

  bool get inFlight => _inFlight;
  int get consecutiveFailures => _failures;

  /// Claims the single flight if the gate is open at [now].
  bool tryBegin(DateTime now) {
    if (_inFlight) return false;
    final next = _nextAllowed;
    if (next != null && now.isBefore(next)) return false;
    _inFlight = true;
    return true;
  }

  /// The check never really ran (reading off, snoozed, no permission
  /// yet): release the flight and consume no throttle, so the moment
  /// the person enables it the next resume can read immediately.
  void abandoned() => _inFlight = false;

  /// A read completed (found something or not): normal throttle.
  void succeeded(DateTime now) {
    _inFlight = false;
    _failures = 0;
    _nextAllowed = now.add(successThrottle);
  }

  /// A read threw: short, growing backoff instead of silence for the
  /// full success throttle — and instead of retrying on every resume.
  void failed(DateTime now) {
    _inFlight = false;
    _failures++;
    var wait = failureBase * (1 << (_failures - 1));
    if (wait > failureCap) wait = failureCap;
    _nextAllowed = now.add(wait);
  }
}

/// Whether [txn] was very likely already recorded by hand, so the
/// import sheet should not pre-tick it and create a duplicate.
///
/// Fingerprint dedupe (smsSeen) cannot see manual entries: the person
/// typed the coffee in at noon, the bank text arrives at night, and
/// the sheet happily offered it again. Conservative fuzzy match, in
/// the spirit of Actual Budget's import reconciliation (exact id
/// first — already done by fingerprint — then amount/date/payee):
/// same amount, day within one day (bank posting lag), and the
/// merchant name overlapping the note the person wrote. Anything
/// weaker stays pre-ticked; the person can always re-tick a match
/// here, so a false positive costs one tap, never a lost expense.
bool likelyAlreadyRecorded(BankTxn txn, List<Expense> items) {
  final merchantKey = normalizeMerchantKey(txn.merchant);
  if (merchantKey.isEmpty) return false;
  final txnDay = DateTime(txn.date.year, txn.date.month, txn.date.day);
  for (final e in items) {
    if (e.source == 'sms' || e.ref == txn.ref) continue;
    if ((e.amount - txn.amount).abs() > 0.005) continue;
    final day = DateTime.tryParse(e.day);
    if (day == null) continue;
    final eDay = DateTime(day.year, day.month, day.day);
    if (eDay.difference(txnDay).inDays.abs() > 1) continue;
    final noteKey = normalizeMerchantKey(e.note);
    if (noteKey.isEmpty) continue;
    if (noteKey.contains(merchantKey) || merchantKey.contains(noteKey)) {
      return true;
    }
  }
  return false;
}
