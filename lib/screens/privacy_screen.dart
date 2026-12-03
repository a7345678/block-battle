import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../widgets/game_icon.dart';

/// In-app privacy disclosure (matches web/privacy.html).
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final url = TetrisBattleApp.privacyPolicyUrl;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Navigator.canPop(context) ? const GameBackButton() : null,
        title: const Text('隐私说明'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Text(
            TetrisBattleApp.displayName,
            style: TextStyle(
              color: cs.primary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Bundle ID ${TetrisBattleApp.bundleId}',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.55)),
          ),
          const SizedBox(height: 20),
          const _Section(
            title: '我们不做什么',
            body:
                '不创建账号，不收集姓名 / 邮箱 / 手机号；不做广告追踪；不在我方服务器保存对战战绩。',
          ),
          const _Section(
            title: '本地功能',
            body: '同屏双人对战与音效均在本机完成。',
          ),
          const _Section(
            title: '联机对战（可选）',
            body:
                '使用「联机对战」时，应用通过 WebRTC DataChannel 在两台设备间直接同步棋盘与操作。'
                '信令默认走 PeerJS 云（0.peerjs.com），仅交换建连所需 SDP / ICE；'
                'NAT 穿透默认使用公共 STUN；若双方处于严格对称 NAT，可能连不上，届时可自建 TURN。'
                '房间靠短房间号加入（无额外配对密码）；对战数据 P2P，我方不托管。'
                '不进入联机则不会发起上述连接。',
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const GameIcon(GameSymbol.link),
            title: const Text('网页版隐私页'),
            subtitle: Text(url),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('已复制隐私页链接')),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: TextStyle(
              height: 1.45,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
        ],
      ),
    );
  }
}
