import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../audio/game_sfx.dart';
import '../online/deep_link.dart';
import '../online/online_session.dart';
import '../online/room_code.dart';
import '../widgets/game_icon.dart';
import 'frost_duel_screen.dart';

enum _LobbyMode { choose, create, join }

class OnlineLobbyScreen extends StatefulWidget {
  const OnlineLobbyScreen({super.key, this.initialRoomCode});

  final String? initialRoomCode;

  @override
  State<OnlineLobbyScreen> createState() => _OnlineLobbyScreenState();
}

class _OnlineLobbyScreenState extends State<OnlineLobbyScreen> {
  static const _testFlight = bool.fromEnvironment('BLOCK_BATTLE_TESTFLIGHT');
  late final OnlineSession _session;
  _LobbyMode _mode = _LobbyMode.choose;
  final _joinCtrl = TextEditingController();
  bool _busy = false;
  String? _statusLine;
  bool _navigatedToBattle = false;

  @override
  void initState() {
    super.initState();
    _session = OnlineSession()..addListener(_onSession);
    final initial = widget.initialRoomCode;
    if (initial != null && RoomCode.isValid(initial)) {
      _mode = _LobbyMode.join;
      _joinCtrl.text = RoomCode.normalize(initial)!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _join());
    }
  }

  void _onSession() {
    if (!mounted) return;
    setState(() {
      _statusLine = switch (_session.status) {
        SessionStatus.connecting => '正在连接信令…',
        SessionStatus.waitingForPeer => '等待对手加入…',
        SessionStatus.connected => '已连接，进入对战',
        SessionStatus.disconnected => '连接断开',
        SessionStatus.failed => _session.errorMessage ?? '连接失败',
        SessionStatus.idle => null,
      };
    });

    if (_session.isConnected && !_navigatedToBattle) {
      _navigatedToBattle = true;
      _openBattle();
    }
  }

  Future<void> _openBattle() async {
    if (!mounted) return;
    unawaited(GameSfx.unlock());
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => FrostDuelScreen(session: _session)),
    );
  }

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _mode = _LobbyMode.create;
      _statusLine = '创建房间中…';
    });
    try {
      final code = await _session.createRoom();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusLine = '房间 $code · 分享给对手';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusLine = '创建失败: $e';
      });
    }
  }

  Future<void> _join() async {
    final code = RoomCode.normalize(_joinCtrl.text);
    if (code == null) {
      setState(() => _statusLine = '请输入有效房间号（如 tbAB12CD）');
      return;
    }
    setState(() {
      _busy = true;
      _mode = _LobbyMode.join;
      _statusLine = '加入 $code …';
      _navigatedToBattle = false;
    });
    try {
      await _session.joinRoom(code);
      if (!mounted) return;
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusLine = '加入失败: $e';
      });
    }
  }

  Future<void> _share(BuildContext buttonContext) async {
    final code = _session.roomCode;
    if (code == null) return;
    final link = _testFlight ? null : roomInviteUri(Uri.base, code);
    final invite = '用 TestFlight 安装《方块对战》，在联机对战中输入房间号 $code。';
    final button = buttonContext.findRenderObject();
    try {
      await SharePlus.instance.share(
        ShareParams(
          uri: link,
          text: _testFlight ? invite : null,
          sharePositionOrigin: button is RenderBox
              ? button.localToGlobal(Offset.zero) & button.size
              : null,
          mailToFallbackEnabled: false,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      await _copyText(
        link?.toString() ?? invite,
        _testFlight ? '房间邀请已复制' : '房间链接已复制',
      );
    }
  }

  Future<void> _copyLink() async {
    final code = _session.roomCode;
    if (code == null) return;
    await _copyText(roomInviteUri(Uri.base, code).toString(), '房间链接已复制');
  }

  Future<void> _copyCode() async {
    final code = _session.roomCode;
    if (code == null) return;
    await _copyText(code, '房间号已复制');
  }

  Future<void> _copyText(String text, String successMessage) async {
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: text));
      message = successMessage;
    } catch (_) {
      message = '复制失败，请检查剪贴板权限';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    // If we navigated into battle, session ownership moves there.
    if (!_navigatedToBattle) {
      _session.removeListener(_onSession);
      _session.dispose();
    } else {
      _session.removeListener(_onSession);
    }
    _joinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Navigator.canPop(context) ? const GameBackButton() : null,
        title: const Text('联机对战'),
        backgroundColor: Colors.transparent,
      ),
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0A0F1C), Color(0xFF12263A), Color(0xFF0D1B2A)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'WebRTC 1v1',
                      style: TextStyle(
                        color: cs.primary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _testFlight ? '邀请使用同一内测版本的好友，凭房间号加入。' : '分享房间链接，邀请好友对战。',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 28),
                    if (_mode == _LobbyMode.choose) ...[
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(220, 48),
                        ),
                        onPressed: _busy ? null : _create,
                        child: const Text('创建房间'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(220, 48),
                        ),
                        onPressed: _busy
                            ? null
                            : () => setState(() => _mode = _LobbyMode.join),
                        child: const Text('加入房间'),
                      ),
                    ],
                    if (_mode == _LobbyMode.create) ...[
                      if (_session.roomCode != null) ...[
                        SelectableText(
                          _session.roomCode!,
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 3,
                            color: cs.primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            if (!_testFlight)
                              FilledButton(
                                onPressed: _copyLink,
                                child: const Text('复制链接'),
                              ),
                            Builder(
                              builder: (buttonContext) => FilledButton.tonal(
                                onPressed: () => _share(buttonContext),
                                child: Text(_testFlight ? '分享邀请' : '分享链接'),
                              ),
                            ),
                            TextButton(
                              onPressed: _copyCode,
                              child: const Text('复制房间号'),
                            ),
                          ],
                        ),
                      ],
                      if (_busy) ...[
                        const SizedBox(height: 16),
                        const CircularProgressIndicator(),
                      ],
                    ],
                    if (_mode == _LobbyMode.join) ...[
                      TextField(
                        controller: _joinCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: '房间号',
                          hintText: 'tbXXXXXX',
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _join(),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(220, 48),
                        ),
                        onPressed: _busy ? null : _join,
                        child: const Text('加入'),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _mode = _LobbyMode.choose),
                        child: const Text('返回'),
                      ),
                      if (_busy) ...[
                        const SizedBox(height: 12),
                        const CircularProgressIndicator(),
                      ],
                    ],
                    if (_statusLine != null) ...[
                      const SizedBox(height: 20),
                      Text(
                        _statusLine!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    Text(
                      '使用公共 STUN 直连，连接可能失败。',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
