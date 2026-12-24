# japanese-reply

Claude Code の最終回答が英語になったとき、日本語で書き直させる Stop hook です。

CLAUDE.md や `language` の設定で日本語を指定していても、長い作業や英語の出力を読んだ後に、返答が英語になることがあります。この hook は返答の終わりに日本語と英字の割合を数え、英語なら 1 回だけ書き直しを求めます。

判定は Ruby で書いています。[Spinel](https://github.com/matz/spinel)（Ruby をネイティブの実行ファイルにコンパイルするツール）があれば、インストールした環境で自動的にコンパイルし、以後はそのバイナリを使います。

## インストール

### 1. Spinel を入れる（推奨）

Spinel が無くても Ruby で動きますが、入れておくと hook の起動が速くなります。手元の Mac（M4、Ruby 4.0.10、Spinel 2026.12.22.1）では、起動スクリプトも含めた hook 1 回の時間が、Ruby で約 16 ms、Spinel のバイナリで約 9 ms でした。

Homebrew の公式リポジトリや RubyGems には無いので、ソースからビルドします。C コンパイラ（macOS なら Xcode Command Line Tools）と、Prism が使える Ruby（3.3 以降は標準で入っています）が必要です。

```bash
git clone --branch 2026.12.22.1 https://github.com/matz/spinel ~/src/spinel
make -C ~/src/spinel deps
make -C ~/src/spinel
make -C ~/src/spinel install PREFIX="$HOME/.local"
```

`~/.local/bin` に PATH を通し、`spinel --version` で確認します。

判定で使う `\p{Hiragana}` には、リリース版 2026.12.22.1 で対応していることを確認しています。2026.11.29 は対応していません。対応していない版ではコンパイルに失敗し、hook は Ruby のまま動きます。

### 2. プラグインを入れる

```bash
claude plugin marketplace add dominion525/agent-skills
claude plugin install japanese-reply@dominion525-skills
```

新しく開いたセッションから有効になります。開いているセッションでは `/reload-plugins` を実行します。

Spinel を後から入れた場合も、設定は要りません。次に hook が動いたときにコンパイルします。

### 3. コンパイルされたか確かめる

Claude に一度返答させた後、次のファイルがあれば、バイナリで動いています。

```bash
ls ~/.claude/plugins/data/japanese-reply-dominion525-skills/*/japanese-reply
```

無い場合は、Claude Code を起動したシェルで `command -v spinel` が通るかを確認してください。

## 動作環境

- Ruby（Spinel のバイナリができるまでと、Spinel が無い環境で使う）
- macOS と Claude Code 2.1.347 で動作を確認しています

## 仕組み

```
hooks/hooks.json       Stop イベントへの登録
japanese-reply.sh      起動スクリプト。バイナリか Ruby かを選ぶ
japanese-reply.rb      判定の本体
```

起動スクリプトは毎回、次のどれかを選びます。

- バイナリがあり、ソースより新しい: バイナリを実行する
- バイナリが無いか古い、かつ `spinel` がある: 裏でコンパイルを始め、今回は Ruby で実行する
- `spinel` が無い: Ruby で実行する

バイナリは、プラグインを更新しても残る `${CLAUDE_PLUGIN_DATA}` の下に、バージョンごとに置きます。

## 判定

コードブロック、インラインコード、リンク、URL、パス、引用を除いた本文で、英字が 20 字以上あり、日本語の割合が 25% 未満なら英語とみなします。

- 書き直しを求めるのは 1 回だけです。書き直しがまた英語でも、そのまま終わります
- 対象は最終回答だけです。ツールを呼ぶ前の途中の一言は検査しません
- 最初の英語の返答は画面に残り、その後に日本語の返答が続きます
- 英語で答えるよう頼んだ場合も、日本語に書き直されます。英文が欲しいときは、コードブロックに入れるよう頼んでください
- JSON だけの返答は対象外です

## 開発

```bash
bash tests/test-japanese-reply.sh
```

`jq` と `ruby` が必要です。`spinel` があれば、コンパイルしたバイナリでも同じテストを行います。

`japanese-reply.rb` は Ruby と Spinel の両方で動かすため、gem や `eval` は使いません。配布する内容を変えたら、`.claude-plugin/plugin.json` の `version` を上げます。
