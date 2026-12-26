import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../journal/ink_text.dart';

/// Says what was just taken away, with a few seconds to bring it back.
///
/// [messenger] is taken before a sheet closes, since its own context is gone
/// by then.
void offerUndo(ScaffoldMessengerState messenger, AppLocalizations l10n, String text, VoidCallback undo) => messenger
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(
    content: InkText(text, maxLines: 2, overflow: TextOverflow.ellipsis),
    duration: const Duration(seconds: 6),
    persist: false, // a bar with a button would otherwise stay until tapped
    action: SnackBarAction(label: l10n.get('undo'), onPressed: undo),
  ));
