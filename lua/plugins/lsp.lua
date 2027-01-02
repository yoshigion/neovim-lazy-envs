-- lua/plugins/lsp.lua
-- 言語サーバーの設定は lsp/*.lua、有効化は lua/configs/lsp.lua。
-- サーバー本体は Mason ではなく setup/install.sh で PATH 上に置く
-- （Claude Code と Copilot CLI からも同じサーバーを使うため）。
return {
  -- Neovim の設定を書くときに vim.* API の補完とジャンプを使えるようにする
  "folke/lazydev.nvim",
  ft = "lua",
  opts = { library = { { path = "${3rd}/luv/library", words = { "vim%.uv" } } } },
}
