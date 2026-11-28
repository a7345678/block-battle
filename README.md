# 方块对战（俄罗斯方块对战）

Flutter iOS-ready 单机同屏双人对战：经典俄罗斯方块 + 消行攻击，无联网对战。

| | |
| --- | --- |
| **Display name** | 方块对战 |
| **Bundle ID** | `com.a7345678.tetrisbattle` |
| **iOS** | 16.0+ |
| **模式** | 同设备双人（键盘 / 桌面 / Web） |
| **本地路径** | `/agent/repos/tetris-battle`（独立工程，非 Workplace EQ 改名） |

产品脚手架（隐私 / App Store 取向）参考同作者仓库 [AI-Workplace-Training](https://github.com/a7345678/AI-Workplace-Training)；`PrivacyInfo.xcprivacy` 等上架取向亦参考 [ruancanghui-hub/lessdo](https://github.com/ruancanghui-hub/lessdo)，未复制其产品功能。

GitHub：请新建 `a7345678/tetris-battle` 后 `git remote add origin … && git push -u origin main`（本环境 token 无法 `repo create`）。

## 已实现

1. **双棋盘同屏对战**：玩家 1 / 玩家 2 各一盘  
2. **经典规则**：7-bag、暂存（Hold）、下一个预览、幽灵落点、软降 / 硬降  
3. **消行攻击**：双消 1 / 三消 2 / 四消 4 行垃圾；垃圾可与攻击互相抵消  
4. **胜负**：对方堆顶（top-out）即胜；支持再来一局  
5. **隐私姿态**：不追踪、不收集个人数据；隐私政策 URL 占位 + 设置页入口

## 操作

| | 玩家 1 | 玩家 2 |
| --- | --- | --- |
| 左右 | `A` / `D` | `←` / `→` |
| 软降 | `S` | `↓` |
| 硬降 | `W` | `↑` |
| 旋转 | `J` / `K` | `1` / `2` |
| 暂存 | `L` | `3` |
| 再来一局 | `Enter`（结算后） | 同左 |
| 返回 | `Esc` | 同左 |

## Run

```bash
flutter pub get
flutter run
```

Web 演示：

```bash
flutter run -d web-server --web-hostname=0.0.0.0 --web-port=8080
```

校验：

```bash
flutter analyze
flutter test
flutter build ios --release --no-codesign   # 需 macOS + Xcode
```

Xcode：`open ios/Runner.xcworkspace`

## App Store 下一步

1. Apple Developer App ID = `com.a7345678.tetrisbattle`；证书与描述文件  
2. 托管真实隐私政策，替换 `lib/app.dart` 中 URL  
3. 核对 `ios/Runner/PrivacyInfo.xcprivacy`  
4. 替换 App Icon；准备截图与审核说明（本地双人对战、无追踪、无账号）  
5. 审核备注写明：同设备键盘对战，不含在线多人

## 隐私

- `NSPrivacyTracking` = false；无追踪域名；无收集数据类型  
- 仅声明 `UserDefaults` API 类别（`CA92.1`），与模板一致  
- 设置页提供「隐私政策 URL 占位」复制入口

## 模板来源

iOS 16 / `PrivacyInfo.xcprivacy` / 隐私 URL 占位模式参考 Workplace EQ 与 [ruancanghui-hub/lessdo](https://github.com/ruancanghui-hub/lessdo)。

## Cursor Apps publish（可选）

Host needs `index.html` at the published root. Use folder **`app-web/`**（Flutter web release）：

```bash
flutter build web --release
rm -rf app-web && mkdir app-web && cp -a build/web/. app-web/
git add app-web && git commit && git push
```
