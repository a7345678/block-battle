import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:peerdart/peerdart.dart';

import 'net_messages.dart';
import 'online_config.dart';
import 'room_code.dart';

enum OnlineRole { host, guest }

enum SessionStatus {
  idle,
  connecting,
  waitingForPeer,
  connected,
  disconnected,
  failed,
}

/// PeerJS + WebRTC DataChannel session for a single room.
class OnlineSession extends ChangeNotifier {
  OnlineSession({OnlineConfig? config})
    : config = config ?? OnlineConfig.resolve();

  final OnlineConfig config;

  Peer? _peer;
  DataConnection? _conn;
  StreamSubscription? _openSub;
  StreamSubscription? _connSub;
  StreamSubscription? _dataSub;
  StreamSubscription? _closeSub;
  StreamSubscription? _errorSub;
  Timer? _agreementTimer;

  OnlineRole? role;
  String? roomCode;
  SessionStatus status = SessionStatus.idle;
  String? errorMessage;
  bool get isConnected => status == SessionStatus.connected;

  final _messages = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get messages => _messages.stream;

  final _statusChanges = StreamController<SessionStatus>.broadcast();
  Stream<SessionStatus> get statusChanges => _statusChanges.stream;

  void _setStatus(SessionStatus next, {String? error}) {
    status = next;
    errorMessage = error;
    _statusChanges.add(next);
    notifyListeners();
  }

  PeerOptions _options() => PeerOptions(
    host: config.peerHost,
    port: config.peerPort,
    path: config.peerPath,
    key: config.peerKey,
    secure: config.peerSecure,
    config: config.peerRtcConfig(),
  );

  /// Host: peer id = room code. Waits for one guest DataChannel.
  Future<String> createRoom() async {
    await disposePeer();
    role = OnlineRole.host;

    String? code;
    Object? lastErr;
    for (var attempt = 0; attempt < 5; attempt++) {
      code = RoomCode.generate();
      try {
        await _openPeer(code);
        roomCode = code;
        _setStatus(SessionStatus.waitingForPeer);
        _listenForIncoming();
        return code;
      } catch (e) {
        lastErr = e;
        await disposePeer();
      }
    }
    _setStatus(SessionStatus.failed, error: '无法创建房间: $lastErr');
    throw StateError('createRoom failed: $lastErr');
  }

  /// Guest: connect to host peer id (= room code).
  Future<void> joinRoom(String rawCode) async {
    final code = RoomCode.normalize(rawCode);
    if (code == null) {
      _setStatus(SessionStatus.failed, error: '房间号无效');
      throw ArgumentError('invalid room code');
    }

    await disposePeer();
    role = OnlineRole.guest;
    roomCode = code;
    _setStatus(SessionStatus.connecting);

    await _openPeer(); // random guest id
    final conn = _peer!.connect(
      code,
      options: PeerConnectOption(reliable: true, label: 'block-battle'),
    );
    _attachConnection(conn);
  }

  /// Guest reconnect: same room code, new peer id.
  Future<void> reconnect() async {
    final code = roomCode;
    if (code == null || role != OnlineRole.guest) {
      throw StateError('reconnect only for guest with room');
    }
    await joinRoom(code);
  }

  Future<void> _openPeer([String? id]) async {
    final completer = Completer<void>();
    final peer = Peer(id: id, options: _options());
    _peer = peer;

    late StreamSubscription sub;
    late StreamSubscription errSub;
    sub = peer.on<String?>('open').listen((openedId) {
      if (!completer.isCompleted) completer.complete();
    });
    errSub = peer.on('error').listen((err) {
      if (!completer.isCompleted) {
        completer.completeError(err ?? 'peer error');
      } else {
        _setStatus(SessionStatus.failed, error: '$err');
      }
    });

    try {
      await completer.future.timeout(const Duration(seconds: 12));
    } finally {
      await sub.cancel();
      await errSub.cancel();
    }
  }

  void _listenForIncoming() {
    _connSub?.cancel();
    _connSub = _peer?.on<DataConnection>('connection').listen((conn) {
      if (_conn != null && _conn!.open) {
        // Already have a peer; ignore extras for 1v1.
        conn.dispose();
        return;
      }
      _attachConnection(conn);
    });
  }

  void _attachConnection(DataConnection conn) {
    _detachConnection(keepPeer: true);
    _conn = conn;
    var sentHello = false;
    var compatible = false;

    void reject(String message) {
      if (_conn != conn) return;
      _detachConnection(keepPeer: true);
      _setStatus(SessionStatus.failed, error: message);
    }

    void negotiate() {
      if (sentHello || !conn.open) return;
      sentHello = true;
      _agreementTimer?.cancel();
      _agreementTimer = Timer(const Duration(seconds: 7), () {
        reject('联机握手超时，请确认双方已更新游戏后重试。');
      });
      unawaited(
        send(msgHello(role: role!.name, room: roomCode!)).catchError((
          Object _,
        ) {
          if (!compatible) reject('连接已断开，请重新加入房间。');
        }),
      );
    }

    _agreementTimer = Timer(const Duration(seconds: 18), () {
      reject('对战连接超时，请检查网络后重试。');
    });

    _openSub = conn.on('open').listen((_) => negotiate());
    _dataSub = conn.on('data').listen((data) {
      if (data is! Map || _conn != conn) return;
      final message = Map<String, dynamic>.from(data);
      if (!compatible) {
        if (message['t'] != NetMsg.hello ||
            message['v'] != battleProtocolVersion ||
            message['room'] != roomCode) {
          reject('双方游戏版本不同，请更新后再加入房间。');
          return;
        }
        negotiate();
        compatible = true;
        _agreementTimer?.cancel();
        _setStatus(SessionStatus.connected);
        return;
      }
      _messages.add(message);
    });

    _closeSub = conn.on('close').listen((_) {
      _agreementTimer?.cancel();
      _setStatus(SessionStatus.disconnected);
    });

    _errorSub = conn.on('error').listen((err) {
      _agreementTimer?.cancel();
      _setStatus(SessionStatus.disconnected, error: '$err');
    });

    // Host incoming connections may already be opening.
    negotiate();
  }

  Future<void> send(Map<String, dynamic> message) async {
    final conn = _conn;
    if (conn == null || !conn.open) return;
    await conn.send(message);
  }

  void _detachConnection({required bool keepPeer}) {
    _agreementTimer?.cancel();
    _agreementTimer = null;
    _openSub?.cancel();
    _dataSub?.cancel();
    _closeSub?.cancel();
    _errorSub?.cancel();
    _openSub = null;
    _dataSub = null;
    _closeSub = null;
    _errorSub = null;
    try {
      _conn?.dispose();
    } catch (_) {}
    _conn = null;
    if (!keepPeer) {
      _connSub?.cancel();
      _connSub = null;
    }
  }

  Future<void> disposePeer() async {
    _detachConnection(keepPeer: false);
    try {
      _peer?.dispose();
    } catch (_) {}
    _peer = null;
    if (status != SessionStatus.idle) {
      // leave roomCode for reconnect UX
    }
  }

  @override
  void dispose() {
    disposePeer();
    _messages.close();
    _statusChanges.close();
    super.dispose();
  }
}
