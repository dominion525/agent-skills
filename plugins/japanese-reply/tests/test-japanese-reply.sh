#!/usr/bin/env bash
# japanese-reply のテスト。jq と ruby が必要。spinel があれば、コンパイルしたバイナリでも確認する。

plugin="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pass=0
fail=0

report() {
  if [ "$1" = "$2" ]; then
    pass=$((pass+1))
  else
    fail=$((fail+1))
    echo "FAIL: [$3] expected=$1 got=$2"
  fi
}

# judge <stop_hook_active> <返答> <コマンド...>
judge() {
  local active="$1" text="$2" out code; shift 2
  out=$(jq -n --argjson a "$active" --arg t "$text" '{stop_hook_active:$a,last_assistant_message:$t}' | "$@" 2>&1)
  code=$?
  if [ $code -ne 0 ]; then echo "異常終了"
  elif [ -z "$out" ]; then echo "素通り"
  elif printf '%s\n' "$out" | jq -e '.hookSpecificOutput | .hookEventName == "Stop" and (.additionalContext | contains("日本語で書き直して"))' > /dev/null 2>&1; then echo "書き直し"
  else echo "不明な出力"; fi
}

EN="I have finished the fix and all the tests pass now."
CODE="$(for _ in 1 2 3 4 5 6 7 8 9 10; do echo 'npm install something-long'; done)"
F3='```'; F4='````'

cases() {
  local n="$1"; shift
  report 書き直し "$(judge false "$EN" "$@")" "$n 英語"
  report 書き直し "$(judge false "Commit 2 is done: 「組織を開く」 was changed to a link, and nothing is pushed yet." "$@")" "$n 日本語の引用を含む英語"
  report 素通り "$(judge true "$EN" "$@")" "$n 書き直し後の 2 回目"
  report 素通り "$(judge false "修正が終わり、テストは全部通りました。" "$@")" "$n 日本語"
  report 素通り "$(judge false "OK, done." "$@")" "$n 短い返答"
  report 素通り "$(judge false "" "$@")" "$n 空"
  report 素通り "$(judge false "次を実行してください。"$'\n\n'"${F3}sh"$'\n'"$CODE"$'\n'"$F3" "$@")" "$n コードブロック"
  report 素通り "$(judge false "下書きです。"$'\n\n'"${F4}markdown"$'\n'"$EN"$'\n'"${F3}sh"$'\n'"$CODE"$'\n'"$F3"$'\n'"$EN"$'\n'"$F4" "$@")" "$n 入れ子のコードブロック"
  report 素通り "$(judge false "記録しました。"$'\n\n'"Sources:"$'\n'"- [Some Long English Title of a Page](https://example.com/a)" "$@")" "$n 出典リンク"
  report 素通り "$(judge false "原文です。"$'\n\n'"> $EN" "$@")" "$n 引用"
  report 素通り "$(judge false '{"status":"finished","message":"everything passes now"}' "$@")" "$n JSON だけ"
}

cases ruby env LC_ALL=C ruby --disable=gems -EUTF-8 "$plugin/japanese-reply.rb"

# 起動スクリプトは、インストール先（<バージョン>/）とデータ用ディレクトリを一時ディレクトリに作って確認する
data="$tmp/data"
install_as() { mkdir -p "$tmp/$1"; cp "$plugin/japanese-reply.sh" "$plugin/japanese-reply.rb" "$tmp/$1/"; }
run() { local v="$1"; shift; judge false "$EN" env CLAUDE_PLUGIN_ROOT="$tmp/$v" CLAUDE_PLUGIN_DATA="$data" "$@" "$tmp/$v/japanese-reply.sh"; }

install_as 0.0.1
mkdir "$tmp/bin"; ln -s "$(command -v ruby)" "$tmp/bin/ruby"
report 書き直し "$(run 0.0.1 PATH="$tmp/bin:/usr/bin:/bin")" "spinel なし"
report 無い "$([ -e "$data" ] && echo 有る || echo 無い)" "spinel なしではコンパイルしない"

if command -v spinel > /dev/null 2>&1; then
  wait_build() { local b="$data/$1/japanese-reply"; for _ in $(seq 300); do [ -x "$b" ] && [ ! "$tmp/$1/japanese-reply.rb" -nt "$b" ] && { echo 完了; return; }; sleep 0.1; done; echo 時間切れ; }
  raise_min() { sed 's/^MIN_LATIN = 20 /MIN_LATIN = 9999 /' "$plugin/japanese-reply.rb" > "$tmp/$1/japanese-reply.rb"; }

  report 書き直し "$(run 0.0.1)" "初回は Ruby で判定"
  report 完了 "$(wait_build 0.0.1)" "裏でコンパイル"
  cases spinel "$data/0.0.1/japanese-reply"
  report 書き直し "$(run 0.0.1 PATH=/usr/bin:/bin)" "バイナリで判定"

  # ソースの日付が古くても、別のバージョンなら前の版のバイナリを使わない
  install_as 0.0.2; raise_min 0.0.2; touch -t 202001010000 "$tmp/0.0.2/japanese-reply.rb"
  report 素通り "$(run 0.0.2)" "更新直後は新しい版で判定"
  report 完了 "$(wait_build 0.0.2)" "更新後にコンパイル"
  report 素通り "$(run 0.0.2)" "更新後のバイナリで判定"

  sleep 1; raise_min 0.0.1
  report 素通り "$(run 0.0.1)" "ソースを直した直後は新しいソースで判定"
  report 完了 "$(wait_build 0.0.1)" "ソースを直したら再コンパイル"
  report "japanese-reply" "$(ls "$data/0.0.1")" "途中のファイルが残らない"
else
  echo "（spinel が無いため、コンパイルの確認は省略）"
fi

echo "japanese-reply: $pass passed, $fail failed"
[ $fail -eq 0 ]
