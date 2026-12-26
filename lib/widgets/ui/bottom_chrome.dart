import 'package:flutter/widgets.dart';

/// Height of the paper index tabs, **not** counting the system gesture bar.
const double kIndexTabsHeight = 70;

/// Everything that occupies the bottom of the screen: the tabs plus the
/// gesture bar / home indicator.
///
/// The coach note and the end-of-page spacer both use this. They used to use
/// the magic numbers 64 and 120 instead, neither of which knew about the safe
/// area — so on a phone with gesture navigation the note sat on top of the
/// tabs, and the last card of a long page hid behind it.
double bottomChromeHeight(BuildContext context) =>
    kIndexTabsHeight + MediaQuery.paddingOf(context).bottom;
