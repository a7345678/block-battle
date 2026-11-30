// Wire protocol over the WebRTC DataChannel (JSON maps).

abstract final class NetMsg {
  static const hello = 'hello';
  static const input = 'in';
  static const snapshot = 'snap';
  static const ping = 'ping';
  static const pong = 'pong';
  static const bye = 'bye';
}

abstract final class NetInput {
  static const left = 'left';
  static const right = 'right';
  static const soft = 'soft';
  static const hard = 'hard';
  static const rot = 'rot';
  static const hold = 'hold';
  static const item0 = 'item0';
  static const item1 = 'item1';
  static const rematch = 'rematch';
}

Map<String, dynamic> msgHello({required String role, required String room}) => {
      't': NetMsg.hello,
      'role': role,
      'room': room,
    };

Map<String, dynamic> msgInput(String action) => {
      't': NetMsg.input,
      'a': action,
    };

Map<String, dynamic> msgSnapshot({
  required int seq,
  required String phase,
  required String? winner,
  required Map<String, dynamic> p1,
  required Map<String, dynamic> p2,
}) =>
    {
      't': NetMsg.snapshot,
      'seq': seq,
      'phase': phase,
      'winner': winner,
      'p1': p1,
      'p2': p2,
    };
