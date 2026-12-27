# ひなた

スマホを明るい空にかざすと開く、小さなSNS。暗い場所では開かない。

今はフェーズ2で、自分の声だけで試す段階。空にかざすと前回の自分の声が流れ、今日の空1枚と20秒の声を残せる。空と声は「残す」を選んだときだけ端末に保存し、何も送信しない。

## はじめかた

必要なもの: Flutter（版は `.flutter-version`）、Xcode 16以降、`jq`

```sh
tool/setup.sh        # git hooksを有効にする（クローン後に1回）
tool/check.sh all    # 整形、静的解析、規約、テスト
```

コーディング規約は [docs/coding-standards.md](docs/coding-standards.md) にある。

iPhoneへの入れかたと、屋外での確認は [docs/device-check.md](docs/device-check.md) にある。
