# 方块对战 App Store 首发材料

账号已加入 Apple Developer Program。首发面向中国大陆以外的地区，沿用免费游玩的模式。以下内容可录入 App Store Connect，发布方式建议先选手动发布。

| 项目 | 内容 |
| --- | --- |
| 平台 | iOS（iPhone、iPad） |
| 名称 | 方块对战 |
| 副标题 | 同屏双人和好友联机 |
| Bundle ID | `com.a7345678.blockbattle` |
| SKU | `block-battle-ios` |
| 主要语言 | 简体中文 |
| 类别 | 游戏，益智 |
| 首发版本 | `1.0.0` |
| 定价 | 免费 |
| 隐私政策 | https://h5.aigrowpark.com/tetris-battle/privacy.html |
| 支持页面 | [现有反馈入口](https://github.com/a7345678/tetris-battle/issues)，提审前补公开客服联系方式 |

## 商店介绍

和朋友来一局方块对战。两个人可以在同一台设备上对坐玩，也可以各用一台设备，通过房间链接开一场联机对战。

- 同屏双人。竖屏上下对坐，横屏左右并排，可以在对战中切换布局。
- 联机一对一。创建房间后分享链接，也可以输入房间号加入。
- 消行攻击。连续消行可以向对手施压，使用道具改变战局。
- 触控操作。两侧按键支持多指触控，移动、旋转和降落都有音效反馈。

关键词可用 `方块,益智,消除,双人,同屏,联机,对战,道具`。

## 自动填写草稿

[自动填写资料](app-store-metadata.json)用于同步简体中文名称、副标题、商店介绍、关键词、隐私政策链接和审核备注。如果苹果报告简体中文名称已被其他账号使用，新建的简体中文本地化会尝试使用「方块对战·双人对决」。

在 App Store Connect 的个人资料生成 Individual API Key，然后将 Key ID 和 `.p8` 文件全文添加到仓库的 Actions Secrets，名称分别为 `APP_STORE_CONNECT_KEY_ID` 和 `APP_STORE_CONNECT_PRIVATE_KEY`。

准备好现有的 iOS 应用记录及其首发草稿后，从 `codex/app-store-metadata` 推送到 `codex/app-store-metadata-run/` 下的新分支，即可触发 **App Store draft metadata**。运行日志会显示 Apple 确认的草稿字段。客服联系方式、截图、价格、地区和审核提交在 App Store Connect 中完成。

## App Review Notes

No account or review credentials are required. Open **同屏对战** on the home screen to play a two-player match on one device. Touch controls are provided for both players, with portrait and landscape layouts.

To test multiplayer, open **联机对战** and tap **创建房间** on one device. On a second device, open **联机对战**, tap **加入房间**, and enter the displayed room code. The match starts after the guest connects. The app also supports sending an HTTPS invitation link that opens the game in a compatible browser. Multiplayer uses PeerJS signaling and public STUN servers for WebRTC DataChannel connections.

## 提审前需要确认

- 用 Apple 团队签名，在 Xcode 26 或以上版本构建并上传 TestFlight。在 iPhone 和 iPad 真机验证同屏、房间分享及联机，再提交审核。
- 提供 iPhone 和 iPad 的实际游戏截图，并由账号持有人填写 App Review 联系信息、年龄分级和地区可用性。
- 同步发布更新后的隐私政策。App Store 的支持页面需要展示玩家能使用的联系方式，例如客服邮箱。
- 核实 PeerJS、STUN 及其他第三方依赖的数据处理后填写 App Privacy。游戏本身无账号和广告追踪。联机使用标准 WebRTC 加密，需按拟发布地区完成加密出口合规问卷。
