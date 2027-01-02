import '../data/family/family.dart' show inviteIn;

/// Where invite links live on the web: ونس's own invite page. A build given
/// `--dart-define=INVITE_HOST=` (empty) sends invites as a code to type, as
/// before; one given another address uses that one.
const inviteHost = String.fromEnvironment('INVITE_HOST', defaultValue: defaultInviteHost);
const defaultInviteHost = 'wanas-connect.vercel.app';

/// The app's own address for a door, which needs nothing on the web.
const doorScheme = 'wanas';

/// A link that brings someone to the door this [code] opens. The code sits
/// after the #, so the web page's server never receives it.
String doorLink(String code, {String host = inviteHost}) => host.isEmpty ? '$doorScheme://d/#${_plain(code)}' : 'https://$host/d/#${_plain(code)}';

String _plain(String code) => code.replaceAll('-', '');

/// The invite a tapped link carries, or null when it isn't one of ours.
String? inviteOf(Uri? uri, {String host = inviteHost}) {
  if (uri == null) return null;
  final ours = uri.scheme == doorScheme && uri.host == 'd' || uri.scheme == 'https' && host.isNotEmpty && uri.host == host && uri.path.startsWith('/d');
  if (!ours) return null;
  final code = uri.fragment.trim();
  return RegExp(r'^[A-Za-z0-9-]{16,19}$').hasMatch(code) ? inviteIn(code) : null;
}
