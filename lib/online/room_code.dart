import 'dart:math';

/// Short room codes double as PeerJS peer ids for the host.
///
/// Format: `tb` + 6 chars from an unambiguous alphabet (no 0/O/1/I/l).
class RoomCode {
  RoomCode._();

  static const prefix = 'tb';
  static const length = 6;
  static const alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

  static final _re = RegExp(
    r'^tb[23456789ABCDEFGHJKLMNPQRSTUVWXYZ]{6}$',
    caseSensitive: false,
  );

  static String generate([Random? random]) {
    final rng = random ?? Random.secure();
    final buf = StringBuffer(prefix);
    for (var i = 0; i < length; i++) {
      buf.write(alphabet[rng.nextInt(alphabet.length)]);
    }
    return buf.toString().toLowerCase();
  }

  /// Normalize user input to canonical lowercase peer id, or null if invalid.
  static String? normalize(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[\s\-_]'), '');
    if (!_re.hasMatch(cleaned)) return null;
    return cleaned.toLowerCase();
  }

  static bool isValid(String raw) => normalize(raw) != null;
}
