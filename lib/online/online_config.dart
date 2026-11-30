/// Fixed PeerJS cloud + public STUN for online play.
///
/// Demo TURN credentials are intentionally omitted from the shipped bundle
/// (they are public but trip security scanners). Most NATs work with STUN;
/// add a private TURN later via config if hard-NAT peers need a relay.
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
        ],
      );

  Map<String, dynamic> peerRtcConfig() => {
        'iceServers': iceServers,
        'sdpSemantics': 'unified-plan',
      };
}
