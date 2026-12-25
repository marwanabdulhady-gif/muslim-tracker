import 'package:flutter/widgets.dart';

import 'generated/app_localizations_gen.dart';

/// Typed localizations with a locale fallback.
///
/// `AppLocalizationsGen.of` null-asserts, so any surface pumped without the
/// gen delegate (older test harnesses, previews) crashed instead of rendering
/// in the ambient locale. The app wires the delegate in `main.dart`; this
/// keeps migrated widgets safe everywhere else without changing copy.
extension GenL10n on BuildContext {
  AppLocalizationsGen get genL10n =>
      Localizations.of<AppLocalizationsGen>(this, AppLocalizationsGen) ??
      lookupAppLocalizationsGen(Localizations.localeOf(this));
}
