#!/usr/bin/env bash
# セッション開始時にgit hooksを有効にし、道具の不足を知らせる。
set -uo pipefail
cd "$CLAUDE_PROJECT_DIR" || exit 0
source tool/env.sh
git config core.hooksPath .githooks

if ! command -v jq >/dev/null 2>&1; then
  echo "jqがありません。編集時のhooksが動かないので、先に入れてください。"
fi
if ! command -v flutter >/dev/null 2>&1; then
  echo "Flutterがありません。$(cat .flutter-version) を入れるまで規約チェックは通りません。"
fi
exit 0
