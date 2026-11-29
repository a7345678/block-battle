# 方块对战（俄罗斯方块对战）

Flutter iOS-ready **单机同屏双人对战**：经典俄罗斯方块 + 消行攻击，无联网对战。面向手机竖屏对坐 + 真·多指触控；桌面 / Web 仍可用键盘。

| | |
| --- | --- |
| **Display name** | 方块对战 |
| **Bundle ID** | `com.a7345678.tetrisbattle` |
| **iOS** | 16.0+ |
| **模式** | 同设备双人（触控优先；键盘可选） |
| **本地路径** | `/agent/repos/tetris-battle`（独立工程，非 Workplace EQ 改名） |

产品脚手架（隐私 / App Store 取向）参考同作者仓库 [AI-Workplace-Training](https://github.com/a7345678/AI-Workplace-Training)；`PrivacyInfo.xcprivacy` 等上架取向亦参考 [ruancanghui-hub/lessdo](https://github.com/ruancanghui-hub/lessdo)，未复制其产品功能。

## 布局（竖屏 · 对坐）

对齐原型 `media/tetris-battle/tetris-mobile-2p-prototype.jpg`：

- **上半屏**：玩家 1，整区旋转 180°，触控条在手机顶端外侧  
- **下半屏**：玩家 2，正向，触控条在手机底端外侧  
- 棋盘两侧：NEXT / HOLD（点 HOLD 暂存）  
- 中间状态条：对战中 + 双方待收垃圾行  
- 触控用 `Listener` pointer-down，**双手可同时按下**（非轮流独占）

横屏 / 宽屏：左右并排 + 各自触控条；键盘仍可用。

## 已实现

1. **双棋盘同屏对战** + 竖屏对坐 / 横屏并排  
2. **真·多指触控**：两侧触控板可同时操作（非轮流独占）  
3. **经典规则**：7-bag、暂存、下一个、幽灵落点、软/硬降、短 lock delay  
4. **消行攻击**：双消 1 / 三消 2 / 四消 4；垃圾与攻击互相抵消后打给对方  
5. **分数**：1/2/3/4 消 → 100/300/500/800；垃圾成功落到对方盘面每行 +50（护盾挡住不计）  
6. **道具（7）**：消行掉落；每人 2 格点按使用（垃圾锤 / 穿透箭 / 加倍弹 / 护盾 / 清扫 / 致盲 / 锁键）  
7. **胜负**：一方顶格终局，比总分 → 垃圾行数 → 平局  
8. **消行炸裂**：方块碎裂飞散，1–4 档强度递增 + 独立 SFX  
9. **隐私姿态**：不追踪；隐私 URL 占位 + 设置页入口

## 触控（每侧）

| 按钮 | 作用 |
| --- | --- |
| ← / → | 左右 |
| ↓ | 软降 |
| ↑ | 硬降 |
| 两侧「旋」 | 逆时针 / 顺时针 |
| 存 | 暂存 Hold |

## 键盘（可选）

| | 玩家 1 | 玩家 2 |
| --- | --- | --- |
| 左右 | `A` / `D` | `←` / `→` |
| 软降 | `S` | `↓` |
| 硬降 | `W` | `↑` |
| 旋转 | `E` | Right Shift |
| 暂存 | `L` | `3` |
| 道具格 1/2 | `1` / `2` | `8` / `9` |

## Run

```bash
flutter pub get
flutter run
```

Web：

```bash
flutter run -d web-server --web-hostname=0.0.0.0 --web-port=8080
```

```bash
flutter analyze
flutter test
flutter build ios --release --no-codesign   # 需 macOS + Xcode
```

## App Store 下一步

1. Apple Developer App ID = `com.a7345678.tetrisbattle`  
2. 托管真实隐私政策，替换 `lib/app.dart` 中 URL  
3. 核对 `ios/Runner/PrivacyInfo.xcprivacy`  
4. 替换 App Icon；审核说明：同设备双人触控对战、无追踪、无账号、无联网多人

## 隐私

- `NSPrivacyTracking` = false；无追踪域名；无收集数据类型  
- `UserDefaults` API（`CA92.1`）  
- 设置页「隐私政策 URL 占位」

## 模板来源

iOS 16 / `PrivacyInfo.xcprivacy` / 隐私 URL 占位参考 Workplace EQ 与 [ruancanghui-hub/lessdo](https://github.com/ruancanghui-hub/lessdo)。

## Cursor Apps publish（可选）

```bash
flutter build web --release
rm -rf app-web && mkdir app-web && cp -a build/web/. app-web/
git add app-web && git commit && git push
```
