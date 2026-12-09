# 客户端分支晋升与 macOS 直发制品

[文档索引](../README.md) · [English authority](PROMOTION-GATES.md)

英文文档是规范事实来源。GitHub 默认分支继续保持为 `release`；默认分支与已验证
源码的晋升方向是两个独立概念。

## 晋升模型

源码严格按 `nightly` → `stable` → `release` 的顺序逐级晋升，每一步都是对
已验证历史的 fast-forward：不做 squash、不做 rebase、不生成 merge commit。
`release` 分支受保护：拒绝删除与非 fast-forward 更新，且被晋升的修订必须通过
`verify` 检查。`verify` 会在推送到 `nightly`、`release` 以及
`macos-*-release-candidate` 分支时运行，因此沿晋升链推进的修订始终带有
最新的绿色检查。

每次晋升前须核验本次推送的确切引用变更，通过后方可从干净的本地检出推送。
发布切分期间不得改动 Rulesets、必需
检查名称或默认分支。一份快照切分后，不得把更晚的 `nightly` 再并入同一轮
正在进行的公开发布。

## macOS 本地安装

先暂存锁定的 LicoUp-CLI 伴生二进制，再安装桌面客户端：

```sh
npm run client:stage:cli
npm run client:install:macos -- --launch
```

安装器构建 macOS 应用包、对每一层执行 ad-hoc 签名、替换
`/Applications/LicoUp.app`，并用一次性数据目录对装好的 custody 助手做冒烟
检查。`LICOUP_CLI_BIN` 可指定确切的 CLI 二进制；未指定时会重新以 release
模式构建同目录的 LicoUp-CLI 检出，确保安装的应用不会打包过期伴生二进制。
安装保留个人历史、设置、密钥及其他用户数据。

## 源码发布

`release` 精确修订的源码发布完全在本地准备，绝不由托管工作流完成：对冻结
修订执行 `git archive` 并生成 `.sha256` 伴侣文件，随后创建 `v{version}`
标签与正文绑定 `apple-release-source:v1:{revision}` 的 GitHub Release
`LicoUp {version}`。所有门禁通过后，才从本机干净的 `release` 检出上传这两份源码资产。
远程工作流不得构建、签名、公证或上传制品。

## macOS 直发制品

Nightly 在 `nightly` 分支上使用 `tools/release-plane/macos-direct-arm64-nightly.json`
和固定的 `nightly` 预发布标签。Stable 在 `release` 分支上使用
`tools/release-plane/macos-direct-arm64.json` 和不可变的 `v{version}` 标签。
两份更新清单都标明各自的通道和客户端内置的迁移边界。只有当 Stable 版本严格高于
已安装的 Nightly 版本且不是预发布版本时，客户端才可切换至 Stable。

对冻结的修订运行仓库预检和测试：

```sh
node tools/scripts/macos-release/gate-source.mjs
node tools/scripts/macos-release/gate-release-policy.mjs
node --test tools/scripts/macos-release/release.test.mjs
```

构建或签名前，必须确认冻结修订已在对应的候选分支（Stable 为 `macos-release-candidate`，
Nightly 为 `macos-nightly-release-candidate`）通过 `verify` 检查。先签名嵌套可执行文件，
再签名 `LicoUp.app`；两者均须使用 Developer ID、启用 Hardened Runtime 并附安全时间戳。
应用完成公证、装订票据并通过 Gatekeeper 后才可生成更新 ZIP。最终 DMG 也须签名、
公证、装订票据并通过 Gatekeeper。

`tools/scripts/macos-release/write-update-manifest.mjs` 对照 `tools/client-update-public-keys.json`
核验离线根和在线通道两个角色的 Ed25519 密钥，并签署包含更新 ZIP 摘要的清单。
macOS 直发制品仅限以下五项：

- `LicoUp-macos-arm64.dmg` 和 `LicoUp-macos-arm64.dmg.sha256`
- `LicoUp-macos-arm64-update.zip` 和 `LicoUp-macos-arm64-update.zip.sha256`
- `LicoUp-update-manifest.json`

资产冲突时须停止发布，不得替换已公开的文件。匿名下载并核验五项资产的摘要，
安装并确认应用可稳定启动后，才可删除候选分支；不得将其合并回主线。收据记录冻结
修订、制品摘要、Apple 验证结果及安装与启动检查，不包含凭据、账户或设备标识、
本机路径、原始命令输出或运行时数据。

## 独立软件包资产

`tools/client-release-package-set.json` 声明第一方软件包集合：每项都给出
软件包来源及其独立资产发布时使用的载荷角色。发布契约测试会枚举已提交的
软件包目录与声明来源，使集合在客户端/组件仓库拆分两侧都保持构造上的完备。
软件包载荷在各自独立授权的步骤中准备与发布；它们不属于上述客户端发布
草稿，客户端构建也不会签名或发布它们。
