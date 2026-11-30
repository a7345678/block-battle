import 'online_config_stub.dart'
    if (dart.library.html) 'online_config_web.dart' as js_cfg;

/// STUN / TURN / PeerJS settings for online play.
///
/// Defaults use PeerJS cloud signaling + their demo TURN (enough for most demos).
/// Override via `--dart-define` or `window.TETRIS_ONLINE_CONFIG` (web).
///
/// Dart-defines / JS keys:
/// - `PEERJS_HOST`, `PEERJS_PORT`, `PEERJS_PATH`, `PEERJS_KEY`, `PEERJS_SECURE`
/// - `STUN_URL`
/// - `TURN_URL`, `TURN_USERNAME`, `TURN_CREDENTIAL` (optional hard-NAT relay)
class OnlineConfig {
  const OnlineConfig({
    required this.peerHost,
    required this.peerPort,
    required this.peerPath,
    required this.peerKey,
    required this.peerSecure,
    required this.iceServers,
  });

  final String peerHost;
  final int peerPort;
  final String peerPath;
  final String peerKey;
  final bool peerSecure;
  final List<Map<String, dynamic>> iceServers;

  static OnlineConfig resolve() {
    final js = js_cfg.readJsOnlineConfig();

    String pick(String key, String fromDefine, String fallback) {
      if (fromDefine.isNotEmpty) return fromDefine;
      final fromJs = js[key];
      if (fromJs is String && fromJs.isNotEmpty) return fromJs;
      return fallback;
    }

    const peerHostDef = String.fromEnvironment('PEERJS_HOST');
    const peerPortDef = String.fromEnvironment('PEERJS_PORT');
    const peerPathDef = String.fromEnvironment('PEERJS_PATH');
    const peerKeyDef = String.fromEnvironment('PEERJS_KEY');
    const peerSecureDef = String.fromEnvironment('PEERJS_SECURE');
    const stunDef = String.fromEnvironment('STUN_URL');
    const turnUrlDef = String.fromEnvironment('TURN_URL');
    const turnUserDef = String.fromEnvironment('TURN_USERNAME');
    const turnCredDef = String.fromEnvironment('TURN_CREDENTIAL');

    final peerHost = pick('PEERJS_HOST', peerHostDef, '0.peerjs.com');
    final peerPortStr = pick('PEERJS_PORT', peerPortDef, '443');
    final peerPath = pick('PEERJS_PATH', peerPathDef, '/');
    final peerKey = pick('PEERJS_KEY', peerKeyDef, 'peerjs');
    final peerSecureStr = pick('PEERJS_SECURE', peerSecureDef, 'true');
    final stun = pick('STUN_URL', stunDef, 'stun:stun.l.google.com:19302');
    final turnUrl = pick('TURN_URL', turnUrlDef, '');
    final turnUser = pick('TURN_USERNAME', turnUserDef, '');
    final turnCred = pick('TURN_CREDENTIAL', turnCredDef, '');

    final ice = <Map<String, dynamic>>[
      {
        'urls': [stun, 'stun:stun.bethesda.net:3478'],
      },
      // PeerJS cloud TURN (public demo credentials; override for production).
      {
        'urls': [
          'turn:eu-0.turn.peerjs.com:3478',
          'turn:us-0.turn.peerjs.com:3478',
        ],
        'username': 'peerjs',
        'credential': 'peerjsp',
      },
    ];

    if (turnUrl.isNotEmpty) {
      ice.add({
        'urls': turnUrl,
        if (turnUser.isNotEmpty) 'username': turnUser,
        if (turnCred.isNotEmpty) 'credential': turnCred,
      });
    }

    return OnlineConfig(
      peerHost: peerHost,
      peerPort: int.tryParse(peerPortStr) ?? 443,
      peerPath: peerPath,
      peerKey: peerKey,
      peerSecure: peerSecureStr == '1' || peerSecureStr.toLowerCase() == 'true',
      iceServers: ice,
    );
  }

  Map<String, dynamic> peerRtcConfig() => {
        'iceServers': iceServers,
        'sdpSemantics': 'unified-plan',
      };
}
