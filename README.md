# 方块对战

方块消行游戏，支持单人 90 秒挑战、同屏双人和 WebRTC 好友联机。手机竖屏可以对坐，横屏并排，桌面和 Web 支持键盘。

| | |
| --- | --- |
| **Display name** | 方块对战 |
| **iOS Bundle ID** | `com.a7345678.blockbattle` |
| **iOS** | 16.0+ |
| **模式** | 单人 90 秒 · 同屏双人 · 好友联机 1v1 |

## 布局（竖屏 · 对坐 · 同屏）

- **上半屏**：玩家 1，整区旋转 180°
- **下半屏**：玩家 2，正向
- 每块棋盘左侧并排放置左移和右移键，右侧放置旋转和降落键，两侧各有一个道具位。
- 触控用 `Listener` pointer-down，**双手可同时按下**

同屏对战默认随屏幕宽高自动切换。手机关闭旋转锁后横拿，或在电脑上拉宽浏览器，两个棋盘会左右并排。也可以在对战状态栏点旋转图标，手动选择 **自动 / 竖屏对坐 / 横屏并排**。切换布局会保留当前对局。

联机 UI：本机大棋盘 + 对手小预览；非对坐同屏。

## 已实现

1. **双棋盘同屏对战** + 竖屏对坐 / 横屏并排  
2. **真·多指触控**  
3. **经典规则**：7-bag、暂存、下一个、幽灵落点、软/硬降、短 lock delay  
4. **9 × 16 棋盘**。消行攒能量，付出 3 点能量可以短暂冰冻对手的棋格，或准备一个能挡下一次道具的护盾。随机掉落的额外道具可以点按使用。
5. **联机 1v1**：短房间号 / 分享链接 · PeerJS 信令 · WebRTC DataChannel · 主机权威同步 · 房间号重连  
6. **隐私姿态**：不追踪；设置页 + `privacy.html` 披露联机 PeerJS / STUN·TURN

## 单人挑战

每局底部都会生成一组不同的缺口，首块方块至少有一种落法能消掉底行。挑战限时 90 秒，每 10 秒提高一档下落速度，每 20 秒出现一波霜冻。消一行获得一点能量，花两点可预先开护盾挡一波霜冻，或立刻解冻。成绩保存在本机。

## 联机对战（WebRTC）

1. 首页 → **联机对战** → **创建房间**（得到 `tbXXXXXX`）或 **加入房间**  
2. **复制链接**或**分享链接**发送房间网址，如 `https://<web-host>/?room=tbXXXXXX`。打开网址即可加入房间。
3. 对手加入后自动开局：房主 = 玩家1（权威），加入方 = 玩家2（只发操作）  
4. 断线后可用**同一房间号**重连（房主保持页面）

9 × 16 棋盘使用新版联机协议。两位玩家都更新后才能开局。

### 信令 / ICE

| | |
| --- | --- |
| **信令** | PeerJS 云 `0.peerjs.com`（代码内固定，无需密钥） |
| **STUN** | `stun:stun.l.google.com:19302` + Bethesda |
| **TURN** | 默认不带（避免内置演示凭据）；硬 NAT 时再自配 |

当前不读环境变量 / app secrets；若以后要自建 PeerServer 或专用 TURN，再在 `lib/online/online_config.dart` 加配置即可。

## 触控 / 键盘

单人用方向键或 `A D S W` 移动和降落，`E` 旋转、`L` 暂存、`1` 护盾、`2` 解冻。双人中玩家一用 `Q` 进攻、`R` 防守，玩家二用 `4` 进攻、`5` 防守。联机使用玩家一键位或触控。

## Run（日常调试用热重载，不要反复 publish）

```bash
flutter pub get
flutter run                 # 本机设备 / 模拟器
```

Web 实时调试（改代码保存即可热重载；终端里 `r` 热重载、`R` 热重启、`q` 退出）：

```bash
flutter run -d chrome --web-port=8080
# 或无无头/局域网访问：
flutter run -d web-server --web-hostname=0.0.0.0 --web-port=8080
```

Cursor / VS Code：用运行配置 **「方块对战 (Chrome 热重载)」**（`.vscode/launch.json`）即可断点调试。

仅在发版时再打静态包并发布：

```bash
flutter analyze
flutter test
flutter build web --release --base-href / --output app-web
# 然后 publish-app / 合 PR
```

## App Store 首发

填写 [App Store 上架材料](docs/app-store.md)。iOS 无签名构建检查可在 GitHub Actions 的 **iOS build** 工作流中查看。

## 隐私

- `NSPrivacyTracking` = false  
- 设置 → 隐私说明 / 同目录 `privacy.html`：不收集个人数据；联机时经 PeerJS 信令与 STUN/TURN 建连，对战数据 P2P，无账号
