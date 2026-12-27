#!/usr/bin/env bash
# 編集した直後に、そのファイルを整形して検査する。
set -uo pipefail
file=$(jq -r '.tool_input.file_path // empty') || {
  echo "hookの入力を読めません。jqを入れてください。" >&2
  exit 2
}
cd "$CLAUDE_PROJECT_DIR" || exit 0
source tool/env.sh

root=$(pwd -P)
case "$file" in
  "$root"/* | "$CLAUDE_PROJECT_DIR"/*) ;;
  *) exit 0 ;;
esac
[ -f "$file" ] || exit 0

report() {
  printf '%s\n%s\n' "規約違反です。直してください: $file" "$1" >&2
  exit 2
}

case "$file" in
  *.dart)
    output=$(dart format "$file" 2>&1) || report "$output"
    output=$(dart analyze --fatal-infos "$file" 2>&1) || report "$output"
    ;;
  *.swift)
    if has_swift_format; then
      swift_format format --in-place "$file"
      output=$(swift_format lint --strict "$file" 2>&1) || report "$output"
    fi
    ;;
  */pubspec.yaml | */Info.plist) ;;
  *) exit 0 ;;
esac
output=$(dart run tool/check_rules.dart 2>&1) || report "$output"
exit 0
