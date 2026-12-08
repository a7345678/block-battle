# iOS 团队签名

这项 GitHub Action 使用 App Store Connect 团队 API Key 和固定的团队 RSA 私钥。它按公钥查找可复用的 Apple Distribution 证书，再为传入的 Bundle ID 查找已生效的 App Store 描述文件。资料缺失或过期时由 Apple API 签发。每次运行结束会清理临时钥匙串和描述文件。

## 首次配置

1. 由 Apple 团队管理员在 App Store Connect 的「用户和访问」→「集成」→「团队密钥」创建签名使用的团队 API Key。保存其 Key ID、Issuer ID 和一次性下载的 `.p8`。
2. 在 GitHub 仓库的 `ios-release` 环境配置以下 Variables 和 Secrets。签名项目用同一个 Apple Team ID 和 RSA 私钥。该 RSA 私钥生成一次即可。
3. 核对 App 的 Bundle ID 已注册，App Store Connect 中已有对应的 App 记录。

| 类型 | 名称 | 内容 |
| --- | --- | --- |
| Variable | `APPLE_TEAM_ID` | Apple Developer Membership 中的 Team ID |
| Variable | `APPLE_TEAM_API_KEY_ID` | 团队 API Key ID |
| Variable | `APPLE_TEAM_API_ISSUER_ID` | 团队 API 页面显示的 Issuer ID |
| Secret | `APPLE_TEAM_API_PRIVATE_KEY` | 完整的 `.p8` PEM |
| Secret | `APPLE_DISTRIBUTION_PRIVATE_KEY` | 固定的团队 RSA 私钥 PEM |

## 《方块对战》发 TestFlight

在 Actions 的 **iOS build** 选择内测分支 `codex/ios-beta/frost-20261208`。勾选 **Produce and verify a signed IPA** 会验证签名包。勾选 **Sign and upload to App Store Connect** 会构建并上传。iOS 版本默认 `1.0`，留空的构建号使用本次 GitHub 运行编号加一。另一个发布渠道上传过更高构建号时，可以填写覆盖值。

## 团队内其他 App

其他仓库可引用这一 action 的已验证提交，将 `bundle-id` 改为对应 App 的 Bundle ID。把输出的 `profile-name` 配置到 App target 的 Release 签名，并把 `export-options` 交给 `xcodebuild -exportArchive`。各仓库可以配置同一组环境 Secrets。使用 GitHub 组织时，可以把组织 Secrets 共享给选定的发布仓库。

```yaml
- id: signing
  uses: a7345678/block-battle/.github/actions/apple-signing@<已验证的提交>
  with:
    bundle-id: com.example.nextapp
    team-id: ${{ vars.APPLE_TEAM_ID }}
    api-key-id: ${{ vars.APPLE_TEAM_API_KEY_ID }}
    api-issuer-id: ${{ vars.APPLE_TEAM_API_ISSUER_ID }}
    api-private-key: ${{ secrets.APPLE_TEAM_API_PRIVATE_KEY }}
    distribution-private-key: ${{ secrets.APPLE_DISTRIBUTION_PRIVATE_KEY }}
# 在这里执行 App 的归档和导出。
- name: Clean up signing
  if: ${{ always() && steps.signing.outputs.state-path != '' }}
  env:
    SIGNING_STATE: ${{ steps.signing.outputs.state-path }}
    SIGNING_CLEANUP: ${{ steps.signing.outputs.cleanup-script }}
  run: bash "$SIGNING_CLEANUP" "$SIGNING_STATE"
```

含 App Extension 的项目还需要为各扩展 Bundle ID 配置对应的描述文件与导出设置。

[Apple 团队 API Key 文档](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api/)
