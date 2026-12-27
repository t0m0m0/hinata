#!/usr/bin/env bash
# 作業を終える前に全体を検査する。シェル経由の変更もここで拾う。
set -uo pipefail
input=$(cat)
cd "$CLAUDE_PROJECT_DIR" || exit 0

# 一度止めても直せなかった場合に、永久に止まり続けるのを防ぐ。
# その場合もpre-commitとCIが残りを止める。
if [ "$(jq -r '.stop_hook_active // false' <<<"$input")" = true ]; then
  exit 0
fi

# コードを触っていなければ何もしない。
changed=$(git status --porcelain -- lib test tool ios pubspec.yaml \
  analysis_options.yaml .swift-format)
[ -n "$changed" ] || exit 0

if ! output=$(tool/check.sh all 2>&1); then
  printf '%s\n%s\n' "規約チェックかテストが通っていません。" \
    "$(tail -n 60 <<<"$output")" >&2
  exit 2
fi
exit 0
