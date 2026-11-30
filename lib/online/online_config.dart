/// Fixed PeerJS cloud + public STUN / PeerJS demo TURN for online play.
///
/// No env / dart-define / app-secrets wiring for now; add that later if needed.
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

  static OnlineConfig resolve() => const OnlineConfig(
        peerHost: '0.peerjs.com',
        peerPort: 443,
        peerPath: '/',
        peerKey: 'peerjs',
        peerSecure: true,
        iceServers: [
          {
            'urls': [
              'stun:stun.l.google.com:19302',
              'stun:stun.bethesda.net:3478',
            ],
          },
          {
            'urls': [
              'turn:eu-0.turn.peerjs.com:3478',
              'turn:us-0.turn.peerjs.com:3478',
            ],
            'username': 'peerjs',
            'credential': 'peerjsp',
          },
        ],
      );

  Map<String, dynamic> peerRtcConfig() => {
        'iceServers': iceServers,
        'sdpSemantics': 'unified-plan',
      };
}
