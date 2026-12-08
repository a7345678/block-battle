import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../game/frost_duel.dart';
import 'frost_duel_codec.dart';
import 'online_session.dart';

/// Only the host runs the match. The guest sends actions and receives frames.
class FrostOnlineDuel extends ChangeNotifier {
  FrostOnlineDuel(this.session, {FrostDuel? hostGame})
    : _hostGame = session.role == OnlineRole.host
          ? hostGame ?? FrostDuel()
          : null {
    _hostGame?.addListener(_publishHost);
    _messages = session.messages.listen(_handle);
    _statuses = session.statusChanges.listen(_statusChanged);
    if (!host && session.isConnected) _requestFrame();
  }

  final OnlineSession session;
  final FrostDuel? _hostGame;
  late final StreamSubscription<Map<String, dynamic>> _messages;
  late final StreamSubscription<SessionStatus> _statuses;
  bool get host => _hostGame != null;
  int get localSide => host ? 0 : 1;
  bool get connected => session.isConnected;
  bool _guestReady = false;
  bool _localRematch = false;
  bool _guestRematch = false;
  bool get waitingForRematch => _localRematch;
  bool get canStart => host && connected && _guestReady;
  bool get reconnecting => session.status == SessionStatus.connecting;
  String? get connectionError => session.errorMessage;
  FrostDuelFrame? _guestFrame;
  FrostDuelFrame? get frame => _hostGame?.frame ?? _guestFrame;
  int _sequence = 0;
  String? _lastFrame;
  Duration _waiting = Duration.zero;
  bool _closed = false;

  void advance(Duration dt) {
    if (!connected) return;
    if (host) {
      if (_guestReady) _hostGame?.advance(dt);
    } else if (_guestFrame == null) {
      _waiting += dt;
      if (_waiting >= const Duration(seconds: 1)) {
        _waiting = Duration.zero;
        _requestFrame();
      }
    }
  }

  void start() {
    if (canStart && frame?.phase == FrostDuelPhase.ready) _hostGame?.start();
  }

  void rematch() {
    final current = frame;
    if (!connected ||
        current?.phase != FrostDuelPhase.finished ||
        _localRematch) {
      return;
    }
    _localRematch = true;
    if (host) {
      _maybeRematch();
    } else {
      _send({'t': 'ice-rematch', 'round': current!.round});
    }
    notifyListeners();
  }

  void act(FrostDuelAction action, {int? value}) {
    final current = frame;
    if (!connected || current?.phase != FrostDuelPhase.playing) return;
    final turn = current!.players[localSide].turn;
    if (host) {
      _hostGame?.act(
        localSide,
        action,
        value: value,
        round: current.round,
        turn: turn,
      );
    } else {
      _send({
        't': 'ice-action',
        'action': action.index,
        'value': value,
        'round': current.round,
        'turn': turn,
      });
    }
  }

  void _statusChanged(SessionStatus status) {
    _guestReady = false;
    if (status == SessionStatus.connected) {
      if (!host) _requestFrame();
    } else {
      if (_hostGame?.phase == FrostDuelPhase.playing) _hostGame?.togglePause();
      if (!host) _guestFrame = null;
      _localRematch = false;
      _guestRematch = false;
    }
    notifyListeners();
  }

  void _requestFrame() => _send({'t': 'ice-sync'});

  void _handle(Map<String, dynamic> message) {
    if (!connected) return;
    if (host) {
      final game = _hostGame!;
      if (message['t'] == 'ice-sync') {
        _guestReady = true;
        if (game.phase == FrostDuelPhase.paused) game.togglePause();
        _publishHost(force: true);
      } else if (_guestReady && message['t'] == 'ice-action') {
        final action = message['action'];
        final value = message['value'];
        final round = message['round'];
        final turn = message['turn'];
        if (action is int &&
            action >= 0 &&
            action < FrostDuelAction.values.length &&
            (value is int || value == null) &&
            round is int &&
            turn is int) {
          game.act(
            1,
            FrostDuelAction.values[action],
            value: value as int?,
            round: round,
            turn: turn,
          );
        }
      } else if (_guestReady &&
          message['t'] == 'ice-rematch' &&
          game.phase == FrostDuelPhase.finished &&
          message['round'] == game.frame.round) {
        _guestRematch = true;
        _maybeRematch();
      }
    } else if (message['t'] == 'ice-frame') {
      final serial = message['seq'];
      final data = message['data'];
      if (serial is! int || serial <= _sequence || data is! Map) return;
      try {
        final snapshot = decodeFrostDuel(data);
        if (snapshot.round != _guestFrame?.round) _localRematch = false;
        _guestFrame = snapshot;
        _sequence = serial;
        notifyListeners();
      } on FormatException {
        return;
      } on TypeError {
        return;
      }
    }
  }

  void _maybeRematch() {
    if (!_localRematch || !_guestRematch) return;
    _localRematch = false;
    _guestRematch = false;
    _hostGame?.start();
  }

  void _publishHost({bool force = false}) {
    if (connected && _guestReady) {
      final data = encodeFrostDuel(_hostGame!.frame);
      final cached = jsonEncode(data);
      if (force || _lastFrame != cached) {
        _lastFrame = cached;
        _send({'t': 'ice-frame', 'seq': ++_sequence, 'data': data});
      }
    }
    notifyListeners();
  }

  void _send(Map<String, dynamic> message) {
    if (_closed) return;
    unawaited(
      session.send(message).catchError((Object error) {
        debugPrint('Frost duel data channel: $error');
      }),
    );
  }

  @override
  void dispose() {
    _closed = true;
    unawaited(_messages.cancel());
    unawaited(_statuses.cancel());
    _hostGame?.dispose();
    super.dispose();
  }
}
