import 'room_code.dart';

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
