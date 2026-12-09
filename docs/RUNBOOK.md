# LicoUp Runbook

Operational procedures for building, running, and verifying the LicoUp desktop client.

## Quick Start

1. Resolve Flutter dependencies:
   ```bash
   cd apps/desktop && flutter pub get
   ```
2. Launch an isolated macOS development build (`LICOUP_HOME=~/.lico-up-dev`):
   ```bash
   npm run client:run:macos
   ```
3. Run the verification suite:
   ```bash
   npm run verify
   ```
