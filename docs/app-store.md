# 方块对战 App Store 首发材料

账号已加入 Apple Developer Program。首发面向中国大陆以外的地区，沿用免费游玩的模式。以下内容可录入 App Store Connect，发布方式建议先选手动发布。

| 项目 | 内容 |
| --- | --- |
| 平台 | iOS（iPhone、iPad） |
| App Store 名称 | 方块对战·双人对决 |
| 副标题 | 同屏双人和好友联机 |
| Bundle ID | `com.a7345678.blockbattle` |
| SKU | `block-battle-ios` |
| 主要语言 | 简体中文 |
| 类别 | 游戏，益智 |
| App Store 草稿版本 | `1.0` |
| 定价 | 免费 |
| 隐私政策 | https://h5.aigrowpark.com/block-battle/privacy.html |
| 支持页面 | [现有反馈入口](https://github.com/a7345678/block-battle/issues)，提审前补公开客服联系方式 |

## 商店介绍

和朋友来一局方块对战，也可以独自试试 90 秒挑战。两个人可以同屏对坐，或各用一台设备，通过房间链接开一局。

- 同屏双人。竖屏上下对坐，横屏左右并排，可以在对战中切换布局。
- 联机一对一。创建房间后分享链接，也可以输入房间号加入。
- 90 秒挑战。开局有随机缺口，方块越落越快，用护盾和解冻应对霜冻。
- 主动攻防。在 9 × 16 棋盘上消行攒能量，冻结对手的棋格或准备护盾。
- 触控操作。两侧按键支持多指触控，移动、旋转和降落都有音效反馈。

关键词可用 `方块,益智,消除,双人,同屏,联机,对战,道具,单人`。

## App Review Notes

No account or review credentials are required. Open **单人挑战**, then **开始挑战**, to try the 90-second offline challenge with randomized openings, increasing drop speed, and defensive abilities. The highest score stays on the device. Open **同屏对战** on the home screen to play a two-player match on one device in portrait or landscape.

To test multiplayer, open **联机对战** and tap **创建房间** on one device. On a second device, open **联机对战**, tap **加入房间**, and enter the displayed room code. The match starts after the guest connects. The app also supports sending an HTTPS invitation link that opens the game in a compatible browser. Multiplayer uses PeerJS signaling and public STUN servers for WebRTC DataChannel connections.

## 提审前需要确认

- 用 Apple 团队签名，在 Xcode 26 或以上版本构建并上传 TestFlight。在 iPhone 和 iPad 真机验证同屏、房间分享及联机，再提交审核。
- 提供 iPhone 和 iPad 的实际游戏截图，并由账号持有人填写 App Review 联系信息、年龄分级和地区可用性。
- 同步发布更新后的隐私政策。App Store 的支持页面需要展示玩家能使用的联系方式，例如客服邮箱。
- 核实 PeerJS、STUN 及其他第三方依赖的数据处理后填写 App Privacy。游戏本身无账号和广告追踪。联机使用标准 WebRTC 加密，需按拟发布地区完成加密出口合规问卷。
