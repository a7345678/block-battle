# 方块对战（俄罗斯方块对战）

Flutter iOS-ready **同屏双人 + WebRTC 联机 1v1**：经典俄罗斯方块 + 消行攻击与道具。面向手机竖屏对坐 + 真·多指触控；桌面 / Web 可用键盘；联机可分享短房间链接。

| | |
| --- | --- |
| **Display name** | 方块对战 |
| **Bundle ID** | `com.a7345678.tetrisbattle` |
| **iOS** | 16.0+ |
| **模式** | 同设备双人 · **联机 1v1（WebRTC DataChannel）** |
| **本地路径** | `/agent/repos/tetris-battle` |

设计说明：[`docs/webrtc-online-design.md`](https://github.com/a7345678/tetris-battle)（仓库外 Project 文档）/ 本 PR 同步实现。

## 布局（竖屏 · 对坐 · 同屏）

- **上半屏**：玩家 1，整区旋转 180°，触控条在手机顶端外侧  
- **下半屏**：玩家 2，正向，触控条在手机底端外侧  
- 触控用 `Listener` pointer-down，**双手可同时按下**

联机 UI：本机大棋盘 + 对手小预览；非对坐同屏。

## 已实现

1. **双棋盘同屏对战** + 竖屏对坐 / 横屏并排  
2. **真·多指触控**  
3. **经典规则**：7-bag、暂存、下一个、幽灵落点、软/硬降、短 lock delay  
4. **消行攻击** + **分数** + **道具（7）** + **消行炸裂**  
5. **联机 1v1**：短房间号 / 分享链接 · PeerJS 信令 · WebRTC DataChannel · 主机权威同步 · 房间号重连  
6. **隐私姿态**：不追踪；设置页 + `privacy.html` 披露联机 PeerJS / STUN·TURN

## 联机对战（WebRTC）

1. 首页 → **联机对战** → **创建房间**（得到 `tbXXXXXX`）或 **加入房间**  
2. **分享链接**（`share_plus`）形如 `https://<web-host>/?room=tbXXXXXX#/r/tbXXXXXX` — 打开即进加入页  
3. 对手加入后自动开局：房主 = 玩家1（权威），加入方 = 玩家2（只发操作）  
4. 断线后可用**同一房间号**重连（房主保持页面）

### 信令 / ICE

| | |
| --- | --- |
| **信令** | PeerJS 云 `0.peerjs.com`（代码内固定，无需密钥） |
| **STUN** | `stun:stun.l.google.com:19302` + Bethesda |
| **TURN** | 默认不带（避免内置演示凭据）；硬 NAT 时再自配 |

当前不读环境变量 / app secrets；若以后要自建 PeerServer 或专用 TURN，再在 `lib/online/online_config.dart` 加配置即可。

## 触控 / 键盘

同屏：见原双人键位。联机：本机使用 P1 键位（`A D S W E L` / `1` `2`）或触控条。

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
./tool/build_web.sh
# 然后 publish-app / 合 PR
```

首屏性能要点：本地子集字体 `AppSans`（避免 CanvasKit 回退到 `fonts.gstatic.com`）、联机模块 deferred 拆包、`--pwa-strategy=none`。

## App Store 下一步

1. Apple Developer App ID = `com.a7345678.tetrisbattle`  
2. 如需独立域名隐私政策，可替换 `web/privacy.html` 并保持应用内披露一致  
3. 审核说明：同设备双人 + 可选 WebRTC 联机；无追踪、无账号

## 隐私

- `NSPrivacyTracking` = false  
- 设置 → 隐私说明 / 同目录 `privacy.html`：不收集个人数据；联机时经 PeerJS 信令与 STUN/TURN 建连，对战数据 P2P，无账号
