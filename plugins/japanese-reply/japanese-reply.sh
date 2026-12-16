#!/bin/sh
# Stop hook: 最終回答が英語なら日本語で書き直させる。判定は japanese-reply.rb が行う。
# Spinel でコンパイルしたバイナリがあれば実行し、無いか古ければ裏でコンパイルして今回は Ruby で動かす。

root="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")" && pwd)}"
src="$root/japanese-reply.rb"

# プラグイン本体の場所は更新で変わるため、バイナリは更新後も残る CLAUDE_PLUGIN_DATA に置く。
# インストール先のディレクトリ名はバージョンなので、それで分けて古い版のバイナリを使わないようにする
out="${CLAUDE_PLUGIN_DATA:-$root/build}/${root##*/}"
bin="$out/japanese-reply"

if [ -x "$bin" ] && [ ! "$src" -nt "$bin" ]; then
  exec "$bin"
fi

if command -v spinel > /dev/null 2>&1; then
  (
    # 別名で作ってから差し替える（書きかけのバイナリを他のセッションに実行させない）
    mkdir -p "$out"
    spinel "$src" -o "$bin.$$" && mv -f "$bin.$$" "$bin"
  ) < /dev/null > /dev/null 2>&1 &
fi

# gem を読み込まないことで起動を速くする。ロケール未設定でも日本語を扱えるよう UTF-8 を指定する
exec ruby --disable=gems -EUTF-8 "$src"
