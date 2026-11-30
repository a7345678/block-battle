#!/usr/bin/env bash
# Release web build for Cursor Apps (`app-web/`).
# - No service worker (avoids stale multi‑MB caches)
# - Drop debug .symbols and unused skwasm binaries to shrink publish size
set -euo pipefail
cd "$(dirname "$0")/.."

flutter build web \
  --release \
  --base-href / \
  --output app-web \
  --pwa-strategy=none

# canvaskit renderer only — skwasm / heavy variants are unused at runtime
rm -f app-web/canvaskit/*.symbols \
      app-web/canvaskit/chromium/*.symbols \
      app-web/flutter_service_worker.js
rm -rf app-web/canvaskit/skwasm.js \
       app-web/canvaskit/skwasm.js.symbols \
       app-web/canvaskit/skwasm.wasm \
       app-web/canvaskit/skwasm_heavy.js \
       app-web/canvaskit/skwasm_heavy.js.symbols \
       app-web/canvaskit/skwasm_heavy.wasm \
       app-web/canvaskit/experimental_webparagraph \
       2>/dev/null || true

echo "Built app-web/ ($(du -sh app-web | cut -f1))"
ls -lah app-web/main.dart.js app-web/assets/fonts/AppSans.ttf 2>/dev/null || true
