import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../audio/game_sfx.dart';
import '../audio/word_tts.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.volume_up_outlined),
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
          SwitchListTile(
            secondary: const Icon(Icons.record_voice_over_outlined),
            title: const Text('单词朗读'),
            subtitle: const Text('练单词时打首字母即朗读（系统 TTS）'),
            value: WordTts.enabled,
            onChanged: (v) async {
              setState(() => WordTts.enabled = v);
              if (v) {
                await WordTts.unlock();
                await WordTts.speak('hello');
              } else {
                await WordTts.stop();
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
              icon: const Icon(Icons.copy_outlined),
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
            subtitle: Text('单机同屏双人对战（无联网对战）'),
          ),
          const ListTile(
            title: Text('iOS 最低版本'),
            subtitle: Text('16.0+'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('隐私政策 URL 占位'),
            subtitle: Text(TetrisBattleApp.privacyPolicyUrl),
            onTap: () async {
              await Clipboard.setData(
                const ClipboardData(text: TetrisBattleApp.privacyPolicyUrl),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('已复制隐私政策占位 URL')),
                );
              }
            },
          ),
          const ListTile(
            title: Text('隐私说明'),
            subtitle: Text(
              '不收集个人数据、不追踪；仅本地同屏对战。上架前请替换真实隐私政策 URL，并核对 PrivacyInfo.xcprivacy。',
            ),
            isThreeLine: true,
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
