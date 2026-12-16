# 最終回答が英語なら、日本語で書き直すよう Claude に伝える（Stop hook の判定本体）。
# 起動は japanese-reply.sh が行う。Spinel でもコンパイルするので、gem は使わない。
require "json"

MIN_LATIN = 20      # 英字がこれより少ない短い返答は判定しない
MIN_JA_RATIO = 0.25 # 日本語 / (日本語 + 英字) がこれを下回ったら英語とみなす

MESSAGE = "最後の返答が英語になっています。同じ内容を日本語で書き直してください。" \
          "コード、コマンド、ファイル名はそのままで構いません。謝罪や前置きは不要です。"

# 日本語の返答でも英字になる部分を除く
def prose(text)
  text.gsub(/^[ \t]*(`{3,}).*?^[ \t]*\1`*[ \t]*$/m, " ") # コードブロック（4 連以上も含む）
      .gsub(/`[^`\n]*`/, " ")                            # インラインコード
      .gsub(/\[[^\]]*\]\([^)]*\)/, " ")                  # リンク（出典の英語タイトルごと）
      .gsub(%r{https?://\S+}, " ")                       # URL
      .gsub(%r{[~/.\w-]*/[\w./-]+}, " ")                 # パス
      .gsub(/^[ \t]*>.*$/, " ")                          # 引用
end

def english?(text)
  body = prose(text)
  ja = body.scan(/[\p{Hiragana}\p{Katakana}\p{Han}]/).size
  latin = body.scan(/[A-Za-z]/).size
  latin >= MIN_LATIN && ja.to_f / (ja + latin) < MIN_JA_RATIO
end

# claude -p の出力をスクリプトが読む場合があるので、JSON だけの返答は対象外にする
def json?(text)
  return false unless text.match?(/\A\s*[\[{]/)
  JSON.parse(text)
  true
rescue JSON::ParserError
  false
end

input = JSON.parse($stdin.read)
text = input["last_assistant_message"].to_s

# stop_hook_active は書き直し後の 2 回目。ここで止めると終われなくなるので通す
if !input["stop_hook_active"] && !json?(text) && english?(text)
  puts JSON.generate({ "hookSpecificOutput" => { "hookEventName" => "Stop", "additionalContext" => MESSAGE } })
end
