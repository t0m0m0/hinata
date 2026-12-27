# Flutterとswift-formatの場所を探す。各スクリプトから source して使う。

# hooksから起動されると、シェルの設定が読まれずPATHが足りないことがある。
for dir in "${FLUTTER_ROOT:-}/bin" "$HOME/flutter/bin" \
  "$HOME/development/flutter/bin" "$HOME/fvm/default/bin" \
  /opt/homebrew/bin /usr/local/bin /opt/flutter/bin; do
  if [ -d "$dir" ]; then PATH="$PATH:$dir"; fi
done
export PATH

# swift-formatを呼ぶ。見つからなければ127を返す。
swift_format() {
  if command -v swift-format >/dev/null 2>&1; then
    swift-format "$@"
  elif command -v xcrun >/dev/null 2>&1 &&
    xcrun --find swift-format >/dev/null 2>&1; then
    xcrun swift-format "$@"
  else
    return 127
  fi
}

has_swift_format() {
  local status=0
  swift_format --version >/dev/null 2>&1 || status=$?
  [ "$status" -eq 0 ]
}
