#!/usr/bin/env bash
# クローンした直後に一度だけ実行する。git hooksを有効にする。
set -euo pipefail
cd "$(dirname "$0")/.."
git config core.hooksPath .githooks
echo "✓ git hooksを有効にしました（.githooks）"
