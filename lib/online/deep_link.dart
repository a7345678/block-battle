import 'room_code.dart';

const publicGameUrl = 'https://h5.aigrowpark.com/tetris-battle/';

/// Build a room URL at the same web deployment path as the current page.
Uri roomInviteUri(Uri base, String code) {
  if ((base.scheme != 'http' && base.scheme != 'https') || base.host.isEmpty) {
    base = Uri.parse(publicGameUrl);
  }
  final page = base.path.endsWith('/index.html') ? base.resolve('.') : base;
  final path = page.path.endsWith('/') ? page.path : '${page.path}/';
  return Uri.parse(
    '${page.origin}$path',
  ).replace(queryParameters: {'room': code});
}

/// Parse room code from web / app launch URI.
///
/// Supports:
/// - `?room=tbXXXXXX`
/// - `#/r/tbXXXXXX` or `#r/tbXXXXXX`
String? roomCodeFromUri(Uri uri) {
  final q = uri.queryParameters['room'];
  final fromQuery = RoomCode.normalize(q ?? '');
  if (fromQuery != null) return fromQuery;

  final frag = uri.fragment;
  if (frag.isEmpty) return null;
  final cleaned = frag.startsWith('/') ? frag.substring(1) : frag;
  final parts = cleaned.split('/');
  if (parts.length >= 2 && (parts[0] == 'r' || parts[0] == 'join')) {
    return RoomCode.normalize(parts[1]);
  }
  return RoomCode.normalize(cleaned);
}
