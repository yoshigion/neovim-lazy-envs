-- lsp/bashls.lua
-- bash / sh: 補完・定義ジャンプ・参照・名前の変更。
-- 診断は shellcheck、整形は shfmt を、サーバーが自分で呼び出す（どちらも PATH 上にあればよい）。
return {
  cmd = { "bash-language-server", "start" },
  -- .sh / .bash のほか、拡張子がなくても 1 行目が bash や sh ならファイル種別は sh になる
  filetypes = { "sh" },
  root_markers = { ".shellcheckrc", ".git" },
  settings = {
    bashIde = {
      -- source で読み込んだファイルの関数・変数だけを候補にする。true にすると
      -- プロジェクト内の無関係なスクリプトにある同名の関数にも飛ぶ。
      -- 動的に読み込む関数は、ctags（lua/configs/jump.lua の2段目）で見つける。
      includeAllWorkspaceSymbols = false,
    },
  },
}
