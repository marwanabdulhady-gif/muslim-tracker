import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the coach note should be on screen right now.
///
/// It used to sit on top of the page content permanently — a wide paper note
/// covering the bottom corner of whatever you were reading, and never moving
/// out of the way. Now the page tells it to step aside while you scroll down
/// and it comes back as soon as you stop or scroll up, which is the ordinary
/// behaviour people expect from a floating button.
final coachFabVisibleProvider = StateProvider<bool>((ref) => true);

/// Which notebook section is open (0 Today, 1 Insights, 2 Settings).
///
/// Lifted out of HomeShell so an empty state can send her somewhere useful
/// ("log your first prayer" -> Today) instead of describing a door she then
/// has to find herself.
final homeTabProvider = StateProvider<int>((ref) => 0);
