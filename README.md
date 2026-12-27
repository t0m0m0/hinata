# ひなた

スマホを明るい空にかざすと開く、小さなSNS。暗い場所では開かない。

今はフェーズ1で、開く瞬間の気持ちよさだけを確かめる段階。中身は固定の写真1枚で、映像も写真も保存せず、何も送信しない。

## はじめかた

必要なもの: Flutter（版は `.flutter-version`）、Xcode 16以降、`jq`

```sh
tool/setup.sh        # git hooksを有効にする（クローン後に1回）
tool/check.sh all    # 整形、静的解析、規約、テスト
```

コーディング規約は [docs/coding-standards.md](docs/coding-standards.md) にある。

iPhoneへの入れかたと、屋外での確認は [docs/device-check.md](docs/device-check.md) にある。
