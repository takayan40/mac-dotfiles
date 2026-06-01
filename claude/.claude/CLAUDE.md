# Global Claude Code Rules

## 選択肢提示は必ず AskUserQuestion ツールを使う

複数の選択肢をユーザーに提示する場面（アプローチ選択、設定値の決定、方針確認など）では、テキストで列挙するだけでなく、**必ず `AskUserQuestion` ツールを呼び出すこと**。
