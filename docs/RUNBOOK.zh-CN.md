# LicoUp 运行手册

本文档说明 LicoUp 桌面客户端的依赖准备、沙盒运行与验证流程。

## 快速开始

1. 获取 Flutter 依赖：
   ```bash
   cd apps/desktop && flutter pub get
   ```
2. 在 macOS 隔离开发目录（`LICOUP_HOME=~/.lico-up-dev`）启动客户端：
   ```bash
   npm run client:run:macos
   ```
3. 执行完整验证：
   ```bash
   npm run verify
   ```
