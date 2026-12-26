/// Zakat al-mal arithmetic, on-device and deliberately simple.
///
/// Idea surveyed from the open-source Islamic companion repos (IQRA and
/// DeenIslam, MIT, both ship a zakat calculator; this app tracked money
/// but never answered "how much zakat"). Written from scratch: the
/// well-known rules only — nisab is 85 g of gold or 595 g of silver,
/// the rate is 2.5% of zakatable wealth above nisab after debts.
/// It is a calculator, not a fatwa: the card says so, and anything
/// beyond cash/gold/silver/trade goods is left to a scholar.
class Zakat {
  static const goldNisabGrams = 85.0;
  static const silverNisabGrams = 595.0;
  static const rate = 0.025;

  /// Money value of the nisab at a gram price the user types in
  /// (prices move; the app does not fetch or invent one).
  static double nisabValue({required double gramPrice, required bool gold}) =>
      gramPrice * (gold ? goldNisabGrams : silverNisabGrams);

  /// Zakatable wealth: cash + gold value + silver value + trade goods,
  /// minus debts due. Never below zero.
  static double zakatable({
    double cash = 0,
    double goldValue = 0,
    double silverValue = 0,
    double tradeGoods = 0,
    double debts = 0,
  }) {
    final total = cash + goldValue + silverValue + tradeGoods - debts;
    return total < 0 ? 0 : total;
  }

  /// Zakat due: 2.5% when wealth reaches nisab, otherwise zero.
  /// A non-positive nisab (no gram price entered yet) means "not
  /// computed", also zero — the UI prompts for the price instead.
  static double due({required double wealth, required double nisab}) {
    if (nisab <= 0 || wealth < nisab) return 0;
    return wealth * rate;
  }
}
