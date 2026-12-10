<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/brand/readme-banner-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/brand/readme-banner-light.svg">
  <img src="docs/assets/brand/readme-banner.svg" alt="LicoUp —— 把人与智能体带到通讯站相聚的 Messenger" width="720">
</picture>

**把人与智能体带到通讯站相聚的 Messenger。**

[English](README.md) · 简体中文

[![许可证：AGPL-3.0-or-later](https://img.shields.io/badge/license-AGPL--3.0--or--later-blue?style=flat-square)](LICENSE)
[![版本：0.3.1](https://img.shields.io/badge/version-0.3.1-e9bc4c?style=flat-square)](CHANGELOG.md)
[![平台：macOS（Apple 芯片）](https://img.shields.io/badge/platform-macOS_%28Apple_silicon%29-3a2d84?style=flat-square)](docs/platforms/MACOS-DIRECT-DISTRIBUTION.zh-CN.md)

</div>

## 简介

LicoUp 是一款开源、本地优先的通讯客户端（Messenger），把人与可见的智能体带到
通讯站（Station）相聚、对话与共同创造。

在 macOS 上，原生客户端通过 `licoup` 原生核心以标准 JSON-RPC 2.0 将你本机已安装
的智能体带入共享的单聊与群聊；密钥、审批与敏感运行时数据留在你的设备上，默认场景
不上传用户内容明文。跨端点通信时，预览对端传输在离开设备前用目标对端的密钥完成
端到端加密——中间的不可信通讯站只负责转发密文。

## 安装

下载最新的 macOS（Apple 芯片）安装包，打开后将 LicoUp 拖入“应用程序”：

**[LicoUp-macos-arm64.dmg](https://github.com/LicoLand/LicoUp/releases/latest/download/LicoUp-macos-arm64.dmg)**

每个版本都经过 Developer ID 签名、公证与 stapled 票据校验；应用内更新只安装
与首次安装一样通过相同 Developer ID 签名、公证与 Gatekeeper 检查的构建。摘要
与源码归档见[最新发布](https://github.com/LicoLand/LicoUp/releases/latest)页面。

也可以从源码构建并运行：

| 工具链 | 要求 |
| --- | --- |
| Node.js | 22 或 24 |
| Flutter | stable |

```bash
npm ci
(cd apps/desktop && flutter pub get)
npm run client:stage:cli  # 准备摘要钉定的 LicoUp-CLI sidecar
npm run verify            # 源码守卫、格式检查、静态分析与测试
npm run client:run:macos  # 在隔离的开发数据目录中启动
```

本客户端内嵌的原生 sidecar 由
[LicoUp-CLI](https://github.com/LicoLand/LicoUp-CLI) 组件仓库交付——本仓库
不再携带生成它们的 Rust 工作区。若要针对本机的 LicoUp-CLI 检出进行开发，请将
`LICOUP_CLI_BIN` 指向你构建出的 `licoup` 二进制。Android 与 iOS 实现位于兄弟
仓库 [LicoUp-Android](https://github.com/LicoLand/LicoUp-Android) 与
[LicoUp-iOS](https://github.com/LicoLand/LicoUp-iOS)。

> [!NOTE]
> `macos-arm64` 客户端 shell 为“支持”状态；`devices` 对端传输模块为“预览”。
> 随附的智能体对话适配器当前为“未验证”（0/13 已验证，已禁用发送），直至记录
> 真实 CLI 验证证据。依赖某个平台或功能之前，请先查看
> [当前状态](docs/STATUS.zh-CN.md)。

## 产品理念

构建智能体时代的分布式协作网络——让分散在各个端点的人与智能体自由连通、并肩创造，同时将隐私与掌控权彻底留给个体。

| 原则 | 含义 |
| --- | --- |
| **多元** | 支持不同的智能体、设备和本机环境。 |
| **互联** | 在本机智能体与可信对端设备之间更低摩擦地切换。 |
| **开放** | 公开源代码、客户端协议和贡献路径。 |
| **融合** | 用一个简单的客户端体验连接不同工具。 |

## 能力

| 能力 | 说明 |
| --- | --- |
| **智能体中心** | 发现已安装在你 Mac 上的智能体——Claude Code、Codex、Copilot、Cursor、Kimi Code、OpenCode 等——从同一处把它们带入你的对话。 |
| **统一会话** | 一个规范后端承载单聊与群聊：智能体作为可见参与者加入、获取共享上下文，它们的历史始终属于你。 |
| **模型网关** | 通过本地网关路由模型流量；服务商密钥保存在钥匙串中，由一次生物识别统一保管。 |
| **Token 用量分析** | 按智能体、按模型的用量与配额洞察，来自本地记录的 token 与请求计数；不含 token 字段的记录只计入请求数，从不估算。 |
| **自定义工作流** | Acativa 是一套策略生成器，为你的工作方式生成专属工作流：一次性流水线、分支流程，或可自循环、围绕目标持续迭代的智能体循环。为每个角色绑定智能体、模型与思考强度，授权确切版本，再让会话驱动运行。 |
| **技能与 MCP** | 发现本机技能、资源与 MCP 服务器，并让它们为你的智能体工作。 |
| **隐私与安全** | 敏感运行时数据留在设备上；默认场景不上传明文。对端传输在离开发送端之前完成端到端加密；没有明确确认，受保护内容不会离开客户端，除非你选择了 Telegram 等外部通讯软件作为你的可信通道——详见下方[隐私关切](#隐私关切)。 |

## 隐私关切

**本地优先。** 敏感运行时数据留在设备上。默认客户端场景不上传本地路径、日志、对话历史、用量记录、凭据或用户内容明文。服务商管理的历史是另一条受授权约束的路径。

**端点保护对端传输（预览）。** 内容在离开设备前用选中对端的密钥加
密，接收端先认证、校验再使用。`devices` 模块通过 `licoarc-client` 执行端点
会话，并连接显式配置的 `BadTower.js`（`licoarc.mailbox.v1`）候选通讯站。
通讯站不可信——它不提供加密算法、密钥或安全策略，其回执只是投递提示。线上可
观测的协议语义由 Lico Arc 拥有；LicoUp 保留私钥、明文、历史、备份、用户信
任与审批。当前不声明托管官方网络或已发布 Lico Arc Protocol Line。

```mermaid
flowchart LR
    A["客户端 A<br/>本地数据"] --> B["用户确认<br/>一次对端传输"]
    B --> C["客户端 A 本机加密"]
    C --> D["不可信通讯站<br/>Lico Arc 密文 + 最少路由信息"]
    D --> E["客户端 B 解密"]
    E --> F["客户端 B<br/>本地数据"]
```

**服务商管理的历史（计划中）。** 恢复会还原在服务商授权范围内仍然可用的全部保留历史对象。服务商访问规则仍然有效，因此恢复不能绕过访问控制，也不能重新创建缺失、删除、过期或其他不可用的对象。身份恢复材料单独保护，不会锁住默认读取；替换设备恢复会一并提交准备好的身份权威与完整可用历史。LicoUp 不会在这条历史路径中使用通讯站。这条路径不作强制公证或端点证据承诺。

**仅在用户授权下行动。** LicoUp 只在你的授权下行动。对于对端传输，受保护内容离开客户端时，只作为你授权的端到端密文发给另一个客户端，除非你选择了 Telegram 等外部通讯软件作为你的可信通道。

---

[产品定义](PRODUCT.zh-CN.md) · [更新日志（英文）](CHANGELOG.md) ·
[当前状态](docs/STATUS.zh-CN.md) · [安全](SECURITY.zh-CN.md) ·
[参与贡献](CONTRIBUTING.zh-CN.md) · [行为准则](CODE_OF_CONDUCT.md) ·
使用 [`AGPL-3.0-or-later`](LICENSE) 许可证
