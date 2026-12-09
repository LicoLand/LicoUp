# Desktop client and native CLI

[Architecture](README.md)

The desktop shell runs `licoup` as an independent process. Flutter owns presentation, navigation, and transient UI state. The CLI owns native operations, local persistence, and admission rules. Do not link the native product core into the desktop process through FFI or `flutter_rust_bridge`. Platform window and operating-system integration stay separate from this boundary.

## Command and JSON-RPC 2.0 contract

Each native capability has one semantic operation with two symmetric interfaces: `licoup <subcommand> --json` for one-shot invocations, and standard JSON-RPC 2.0 (UTF-8 NDJSON over stdio) for persistent desktop sessions via `licoup serve --stdio`.

In `apps/desktop/lib/src/platform/native_client/`, a single `package:json_rpc_2` peer over `package:stream_channel` multiplexes concurrent requests, `licoup.stream.event` progress notifications (correlated by `params.requestId`), and in-flight cancellations (`rpc.cancel` and `agent.conversation.execution.detach`) by integer request ID. Exclusive data-home operations (`data.home.relocate`, `data.home.recover`, `data.home.cleanup`, and `backup export` / `backup import`) run in a dedicated `licoup serve --stdio --exclusive-data-home` child after quiescing the shared bridge. Secrets are passed only through private pipes, never as command-line arguments or diagnostic text. Feature widgets never construct process arguments or parse transport frames.

## Startup and recovery

`ClientShell` renders on the first frame with compiled layout, navigation, appearance, and language defaults. Resolving the data directory, acquiring the instance lock, admitting native state, restoring preferences, and loading feature data run asynchronously. None is a prerequisite for rendering the sidebar or entering Settings.

Riverpod coordinates hydration within each composition. Conversation and catalog reads share the state-admission prerequisite, not each other's completion. A failed feature displays a non-modal, localized action in its own destination; Retry repeats only the failed operation. A shared data-root failure offers Settings and data-directory recovery without replacing the shell. Only a confirmed change of data directory quiesces writers and rebuilds the composition.

Local stores initialize idempotently and preserve unrecognized fields and existing records on failure. An explicit `LICOUP_HOME` takes precedence over the saved locator and default desktop directory. `npm run client:run:macos` defaults to `~/.lico-up-dev` (`0700`), stages the local `licoup` sidecar binary, and forwards `LICOUP_HOME` to LaunchServices and the CLI without touching `~/.lico-up`.
