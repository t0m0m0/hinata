#!/usr/bin/env bash
# 規約チェックの入口。hooksもCIも、必ずこれを呼ぶ。
#
#   tool/check.sh format  整形する（ファイルを書き換える）
#   tool/check.sh lint    整形漏れ、静的解析、プロジェクト規約を調べる
#   tool/check.sh test    自動テストを走らせる
#   tool/check.sh all     lint と test（省略時）
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=tool/env.sh
source tool/env.sh

dart_dirs=(lib test tool)
swift_dirs=(ios/Runner ios/RunnerTests)

fail() {
  echo "✗ $*" >&2
  exit 1
}

require_flutter() {
  command -v flutter >/dev/null 2>&1 ||
    fail "Flutterが見つかりません。$(cat .flutter-version) を入れてください。"
  if [ ! -f .dart_tool/package_config.json ] ||
    [ pubspec.yaml -nt .dart_tool/package_config.json ]; then
    flutter pub get >/dev/null
  fi
}

run_format() {
  dart format "${dart_dirs[@]}"
  if has_swift_format; then
    swift_format format --in-place --recursive "${swift_dirs[@]}"
  else
    echo "! swift-formatがないため、Swiftの整形は飛ばしました。" >&2
  fi
}

lint_swift() {
  if has_swift_format; then
    swift_format lint --strict --recursive "${swift_dirs[@]}" ||
      fail "Swiftの規約違反です。tool/check.sh format で直るものもあります。"
  elif [ "$(uname)" = Darwin ] || [ "${REQUIRE_SWIFT_FORMAT:-0}" = 1 ]; then
    fail "swift-formatが見つかりません。Xcode 16以降を入れてください。"
  else
    echo "! swift-formatがないため、Swiftの検査はCIに任せます。" >&2
  fi
}

run_lint() {
  dart format --output=none --set-exit-if-changed "${dart_dirs[@]}" ||
    fail "整形されていません。tool/check.sh format を実行してください。"
  dart analyze --fatal-infos --fatal-warnings ||
    fail "静的解析の指摘があります。"
  dart run tool/check_rules.dart || fail "プロジェクト規約の違反があります。"
  lint_swift
}

require_flutter
case "${1:-all}" in
  format) run_format ;;
  lint) run_lint ;;
  test) flutter test ;;
  all)
    run_lint
    flutter test
    ;;
  *) fail "使い方: tool/check.sh [format|lint|test|all]" ;;
esac
