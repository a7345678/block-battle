import 'dart:async';

import 'package:flutter/foundation.dart';

import '../audio/game_sfx.dart';
import '../game/battle_controller.dart';
import '../game/player_board.dart';
import 'board_codec.dart';
import 'net_messages.dart';
import 'online_session.dart';

/// Host-authoritative online match wrapper.
///
/// Host runs [BattleController]; guest sends inputs and applies snapshots.
class OnlineBattleController extends ChangeNotifier {
  OnlineBattleController({required this.session}) {
    _msgSub = session.messages.listen(_onMessage);
    _statusSub = session.statusChanges.listen((_) {
      notifyListeners();
      if (session.status == SessionStatus.connected &&
          session.role == OnlineRole.host &&
          !_matchStarted) {
        _startAsHost();
      }
    });

    // Display boards: host uses battle.p1/p2; guest keeps local mirrors.
    guestViewP1 = PlayerBoard(name: '房主');
    guestViewP2 = PlayerBoard(name: '你');

    if (session.isConnected && session.role == OnlineRole.host) {
      _startAsHost();
    }
  }

  final OnlineSession session;

  BattleController? hostBattle;
  late PlayerBoard guestViewP1;
  late PlayerBoard guestViewP2;

  BattlePhase phase = BattlePhase.ready;
  String? winnerName;
  bool _matchStarted = false;
  int _snapSeq = 0;
  Timer? _snapTimer;
  StreamSubscription? _msgSub;
  StreamSubscription? _statusSub;
  VoidCallback? _hostListener;

  bool get isHost => session.role == OnlineRole.host;

  PlayerBoard get localBoard {
    if (isHost) return hostBattle!.p1;
    return guestViewP2;
  }

  PlayerBoard get remoteBoard {
    if (isHost) return hostBattle!.p2;
    return guestViewP1;
  }

  bool get connected => session.isConnected;

  void _startAsHost() {
    if (_matchStarted) return;
    _matchStarted = true;
    hostBattle?.dispose();
    hostBattle = BattleController()..start();
    phase = BattlePhase.playing;
    winnerName = null;
    GameSfx.unlock();

    _hostListener = () {
      phase = hostBattle!.phase;
      winnerName = hostBattle!.winnerName;
      _broadcastSnapshot();
      notifyListeners();
    };
    hostBattle!.addListener(_hostListener!);

    _snapTimer?.cancel();
    _snapTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!session.isConnected) return;
      _broadcastSnapshot();
    });
    _broadcastSnapshot();
    notifyListeners();
  }

  void _broadcastSnapshot() {
    final battle = hostBattle;
    if (battle == null || !isHost) return;
    final msg = msgSnapshot(
      seq: ++_snapSeq,
      phase: battle.phase.name,
      winner: battle.winnerName,
      p1: encodeBoard(battle.p1),
      p2: encodeBoard(battle.p2),
    );
    session.send(msg);
  }

  void _onMessage(Map<String, dynamic> msg) {
    final t = msg['t'];
    if (t == NetMsg.input && isHost) {
      _applyGuestInput(msg['a'] as String? ?? '');
      return;
    }
    if (t == NetMsg.snapshot && !isHost && msg['v'] == battleProtocolVersion) {
      _applySnapshot(msg);
      return;
    }
  }

  void _applyGuestInput(String action) {
    final b = hostBattle;
    if (b == null) return;
    switch (action) {
      case NetInput.left:
        b.p2Left();
      case NetInput.right:
        b.p2Right();
      case NetInput.soft:
        b.p2Soft();
      case NetInput.hard:
        b.p2Hard();
      case NetInput.rot:
        b.p2RotateCw();
      case NetInput.hold:
        b.p2Hold();
      case NetInput.item0:
        b.p2UseItem(0);
      case NetInput.item1:
        b.p2UseItem(1);
      case NetInput.attack:
        b.p2Power(false);
      case NetInput.defense:
        b.p2Power(true);
      case NetInput.rematch:
        b.rematch();
        phase = BattlePhase.playing;
        winnerName = null;
      default:
        break;
    }
  }

  void _applySnapshot(Map<String, dynamic> msg) {
    final seq = msg['seq'] as int? ?? 0;
    if (seq > 0 && seq <= _snapSeq) return;
    _snapSeq = seq;

    final p1 = msg['p1'];
    final p2 = msg['p2'];
    final remoteCueId = guestViewP1.itemEffects.lastOrNull?.id ?? 0;
    final localCueId = guestViewP2.itemEffects.lastOrNull?.id ?? 0;
    if (p1 is Map) applyBoard(guestViewP1, Map<String, dynamic>.from(p1));
    if (p2 is Map) applyBoard(guestViewP2, Map<String, dynamic>.from(p2));
    final localCue = guestViewP2.itemEffects.lastOrNull;
    final remoteCue = guestViewP1.itemEffects.lastOrNull;
    if (localCue != null && localCue.id > localCueId) {
      GameSfx.item(localCue.kind);
    } else if (remoteCue != null && remoteCue.id > remoteCueId) {
      GameSfx.item(remoteCue.kind);
    }

    final phaseName = msg['phase'] as String? ?? 'playing';
    phase = BattlePhase.values.firstWhere(
      (e) => e.name == phaseName,
      orElse: () => BattlePhase.playing,
    );
    winnerName = msg['winner'] as String?;
    notifyListeners();
  }

  // --- Local inputs ---

  void localLeft() {
    if (isHost) {
      hostBattle?.p1Left();
    } else {
      if (connected &&
          phase == BattlePhase.playing &&
          localBoard.canMove(0, -1)) {
        GameSfx.move();
      }
      session.send(msgInput(NetInput.left));
    }
  }

  void localRight() {
    if (isHost) {
      hostBattle?.p1Right();
    } else {
      if (connected &&
          phase == BattlePhase.playing &&
          localBoard.canMove(0, 1)) {
        GameSfx.move(right: true);
      }
      session.send(msgInput(NetInput.right));
    }
  }

  void localSoft() {
    if (isHost) {
      hostBattle?.p1Soft();
    } else {
      session.send(msgInput(NetInput.soft));
    }
  }

  void localHard() {
    if (isHost) {
      hostBattle?.p1Hard();
    } else {
      session.send(msgInput(NetInput.hard));
    }
  }

  void localRotate() {
    if (isHost) {
      hostBattle?.p1RotateCw();
    } else {
      session.send(msgInput(NetInput.rot));
    }
  }

  void localHold() {
    if (isHost) {
      hostBattle?.p1Hold();
    } else {
      session.send(msgInput(NetInput.hold));
    }
  }

  void localUseItem(int slot) {
    if (isHost) {
      hostBattle?.p1UseItem(slot);
    } else {
      session.send(msgInput(slot == 0 ? NetInput.item0 : NetInput.item1));
    }
  }

  void localPower(bool defense) {
    if (isHost) {
      hostBattle?.p1Power(defense);
    } else {
      session.send(msgInput(defense ? NetInput.defense : NetInput.attack));
    }
  }

  void rematch() {
    if (isHost) {
      hostBattle?.rematch();
      phase = BattlePhase.playing;
      winnerName = null;
      notifyListeners();
    } else {
      session.send(msgInput(NetInput.rematch));
    }
  }

  @override
  void dispose() {
    _snapTimer?.cancel();
    _msgSub?.cancel();
    _statusSub?.cancel();
    if (hostBattle != null && _hostListener != null) {
      hostBattle!.removeListener(_hostListener!);
    }
    hostBattle?.dispose();
    super.dispose();
  }
}
