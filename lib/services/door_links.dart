import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

import '../logic/door_link.dart';

/// Links that open the app: an invite, or a knock that was told outside it.
abstract class DoorLinks {
  static StreamSubscription<Uri>? _later;
  static bool _first = true;

  /// Hears the link the app was opened with, once, and every one after it.
  static Future<void> listen({required void Function(String code) onInvite, required void Function(String kind, bool knock) onKnock}) async {
    if (kIsWeb) return;
    void hear(Uri? uri) {
      if (inviteOf(uri) case final code?) return onInvite(code);
      if (uri == null || uri.scheme != doorScheme) return;
      const kinds = {'family', 'friends', 'club', 'mosque'};
      if ((uri.host == 'knock' || uri.host == 'in') && kinds.contains(uri.fragment)) onKnock(uri.fragment, uri.host == 'knock');
    }

    try {
      final links = AppLinks();
      await _later?.cancel();
      _later = links.uriLinkStream.listen(hear, onError: (Object e) => debugPrint('links: $e'));
      if (_first) {
        _first = false;
        hear(await links.getInitialLink());
      }
    } catch (e) {
      debugPrint('links: $e'); // a platform without them
    }
  }

  static void stop() {
    unawaited(_later?.cancel());
    _later = null;
  }
}
