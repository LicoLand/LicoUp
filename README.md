<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/brand/readme-banner-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/brand/readme-banner-light.svg">
  <img src="docs/assets/brand/readme-banner.svg" alt="LicoUp — Messenger bringing people and agents to a station where they meet" width="720">
</picture>

**A messenger bringing people and agents to a station where they meet.**

English · [简体中文](README.zh-CN.md)

[![License: AGPL-3.0-or-later](https://img.shields.io/badge/license-AGPL--3.0--or--later-blue?style=flat-square)](LICENSE)
[![Version: 0.3.1](https://img.shields.io/badge/version-0.3.1-e9bc4c?style=flat-square)](CHANGELOG.md)
[![Platform: macOS (Apple silicon)](https://img.shields.io/badge/platform-macOS_%28Apple_silicon%29-3a2d84?style=flat-square)](docs/platforms/MACOS-DIRECT-DISTRIBUTION.md)

</div>

## Introduction

LicoUp is an open-source, local-first messenger that brings people and visible
agents to a station where they meet, converse, and create together.

On macOS, the native client brings the agents already installed on your machine
into shared one-to-one and group conversations through the `licoup` native core
over standard JSON-RPC 2.0, keeping keys, approvals, and sensitive runtime data
on your device with no plaintext user content uploaded in default scenarios.
Across endpoints, preview peer transfers travel through an untrusted station
encrypted end-to-end with the selected peer's keys before leaving your device —
the station only ever relays ciphertext.

## Installation

Download the latest macOS (Apple silicon) installer and drag LicoUp into
Applications:

**[LicoUp-macos-arm64.dmg](https://github.com/LicoLand/LicoUp/releases/latest/download/LicoUp-macos-arm64.dmg)**

Every release is Developer ID signed, notarized, and staple-verified, and
in-app updates only install a build that passes the same Developer ID
signature, notarization, and Gatekeeper checks as the original install.
Digests and the source archive are on the
[latest release](https://github.com/LicoLand/LicoUp/releases/latest) page.

To build and run from source instead:

| Toolchain | Requirement |
| --- | --- |
| Node.js | 22 or 24 |
| Flutter | stable |

```bash
npm ci
(cd apps/desktop && flutter pub get)
npm run client:stage:cli  # stage the digest-pinned LicoUp-CLI sidecar
npm run verify            # source guard, format check, analysis, and tests
npm run client:run:macos  # launch against an isolated development home
```

The native sidecar this client embeds is delivered by the
[LicoUp-CLI](https://github.com/LicoLand/LicoUp-CLI) component repository —
this repository does not carry the Rust workspace that produces it. To develop
against a local LicoUp-CLI checkout instead, set `LICOUP_CLI_BIN` to your
built `licoup` binary. The Android and iOS implementations live in the sibling
[LicoUp-Android](https://github.com/LicoLand/LicoUp-Android) and
[LicoUp-iOS](https://github.com/LicoLand/LicoUp-iOS) repositories.

> [!NOTE]
> The `macos-arm64` client shell is `supported`; the `devices` peer-transfer
> module is a `preview`. Packaged agent conversation adapters are presently
> `unverified` (0/13 verified, send disabled) until real CLI verification
> evidence is recorded. Check [Status](docs/STATUS.md) before relying on a
> platform or feature.

## Perspective

Building a distributed collaboration network for the agentic era — where humans and agents across endpoints connect and create freely, while privacy and ownership remain firmly with the individual.

| Principle | Idea |
| --- | --- |
| **Diverse** | Work with different agents, devices, and local setups. |
| **Connected** | Move between local agents and trusted peer devices with less friction. |
| **Open** | Keep the source, client protocols, and contribution path visible. |
| **Integrated** | Give different tools one simple client experience. |

## Capabilities

| Capability | Description |
| --- | --- |
| **Agent Hub** | Discover the agents already installed on your Mac — Claude Code, Codex, Copilot, Cursor, Kimi Code, OpenCode, and more — and bring them into your conversations from one place. |
| **Unified Conversations** | One canonical backend for one-to-one and group sessions: agents join as visible participants, pick up shared context, and their history stays yours. |
| **Model Gateway** | Route model traffic through the local gateway, with provider keys held in the Keychain under a single biometric custody. |
| **Token Usage Analytics** | Per-agent and per-model usage and quota insight from locally recorded token and request counts; records without token fields stay request counts, never estimates. |
| **Custom Workflows** | Acativa is a strategy generator for your way of working: one-shot pipelines, branching flows, or self-looping agent cycles that keep iterating toward the goal. Bind each role's agent, model, and reasoning effort, authorize the exact revision, and let the conversation run it. |
| **Skills and MCP** | Discover local skills, resources, and MCP servers and put them to work for your agents. |
| **Privacy and Security** | Sensitive runtime data stays on the device; default scenarios do not upload plaintext. Peer transfers are end-to-end encrypted before they leave the sender, and no protected content leaves the client without explicit approval, unless you choose Telegram or another external messenger as a trusted channel — details in [Privacy concerns](#privacy-concerns). |

## Privacy concerns

**Local first.** Sensitive runtime data stays on the device. Default client
scenarios upload no local paths, logs, conversation history, usage records,
credentials, or plaintext user content. Provider-managed history is a separate
authorization-bound path.

**Endpoint-protected peer transfer (preview).** Content is encrypted with the
selected peer's keys before it leaves the device; the receiving endpoint
authenticates and verifies it before use. The `devices` module executes
endpoint sessions over `licoarc-client` and connects to an explicitly
configured `BadTower.js` (`licoarc.mailbox.v1`) candidate station. The station
is untrusted — it supplies no algorithms, keys, or security policy, and its
receipts are only delivery hints. Lico Arc owns the wire-observable protocol
semantics; LicoUp keeps private keys, plaintext, history, backups, trust, and
approvals. No hosted official network or Published Lico Arc Protocol Line is
claimed.

```mermaid
flowchart LR
    A["Client A<br/>local data"] --> B["User approves<br/>one peer transfer"]
    B --> C["Encrypt on Client A"]
    C --> D["Untrusted station<br/>Lico Arc ciphertext + minimum route"]
    D --> E["Decrypt on Client B"]
    E --> F["Client B<br/>local data"]
```

**Provider-managed history (planned).** Recovery restores every retained history
object still available under the provider authorization. Provider access rules
still apply, so recovery cannot bypass access or recreate missing,
deleted, or expired objects. Identity recovery material is separately
protected and does not lock default reads. Replacement-device recovery commits
prepared identity authority and complete available history together. LicoUp
does not use Stations for this history path. This path makes no mandatory
notary or endpoint-evidence promise.

**Only with your authorization.** LicoUp acts only under your authorization.
For peer transfers, protected content leaves the client only as an
end-to-end-encrypted transfer you authorized to another client, unless you
choose Telegram or another external messenger as a trusted channel.

---

[Product definition](PRODUCT.md) · [Changelog](CHANGELOG.md) ·
[Status](docs/STATUS.md) · [Security](SECURITY.md) ·
[Contributing](CONTRIBUTING.md) · [Code of conduct](CODE_OF_CONDUCT.md) ·
Licensed under [`AGPL-3.0-or-later`](LICENSE)
