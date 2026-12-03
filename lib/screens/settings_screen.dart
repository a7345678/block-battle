import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../audio/game_sfx.dart';
import '../widgets/game_icon.dart';
import 'privacy_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Navigator.canPop(context) ? const GameBackButton() : null,
        title: const Text('设置'),
      ),
      body: ListView(
        children: [
          SwitchListTile(
            secondary: const GameIcon(GameSymbol.volume),
            title: const Text('音效'),
            subtitle: const Text('移动 / 旋转 / 消行 / 胜负提示音'),
            value: GameSfx.enabled,
            onChanged: (v) async {
              setState(() => GameSfx.enabled = v);
              if (v) {
                await GameSfx.unlock();
                GameSfx.start();
              }
            },
          ),
          ListTile(
            title: const Text('应用名称'),
            subtitle: Text(TetrisBattleApp.displayName),
          ),
          ListTile(
            title: const Text('Bundle ID'),
            subtitle: Text(TetrisBattleApp.bundleId),
            trailing: IconButton(
              icon: const GameIcon(GameSymbol.copy),
              onPressed: () async {
                await Clipboard.setData(
                  const ClipboardData(text: TetrisBattleApp.bundleId),
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('已复制 Bundle ID')),
                  );
                }
              },
            ),
          ),
          const ListTile(
            title: Text('模式'),
            subtitle: Text('同屏双人 · 可选 WebRTC 联机 1v1'),
          ),
          const ListTile(
            title: Text('iOS 最低版本'),
            subtitle: Text('16.0+'),
          ),
          const Divider(),
          ListTile(
            leading: const GameIcon(GameSymbol.info),
            title: const Text('隐私说明'),
            subtitle: const Text(
              '不追踪；联机时经 PeerJS / STUN·TURN 建连。点此查看完整说明',
            ),
            isThreeLine: true,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PrivacyScreen()),
              );
            },
          ),
          ListTile(
            leading: const GameIcon(GameSymbol.link),
            title: const Text('隐私页链接'),
            subtitle: Text(TetrisBattleApp.privacyPolicyUrl),
            onTap: () async {
              await Clipboard.setData(
                ClipboardData(text: TetrisBattleApp.privacyPolicyUrl),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('已复制隐私页链接')),
                );
              }
            },
          ),
          const ListTile(
            title: Text('版本'),
            subtitle: Text('1.0.0+1'),
          ),
        ],
      ),
    );
  }
}
