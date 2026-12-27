#!/usr/bin/env bash
# git hooksを飛ばすコマンドを止める。終了コード2でClaudeに理由が伝わる。
set -uo pipefail
command=$(jq -r '.tool_input.command // empty') || {
  echo "hookの入力を読めません。jqを入れてください。" >&2
  exit 2
}

if grep -Eq -- '--no-verify|core\.hooksPath' <<<"$command" ||
  grep -Eq 'git([^;&|]*) commit([^;&|"'"'"']*) -[a-zA-Z]*n' <<<"$command"; then
  echo "規約チェックを飛ばす操作は禁止です。指摘を直してからコミットしてください。" >&2
  exit 2
fi
exit 0
