-- ~/.config/nvim/lua/plugins/claudocode.lua
--   https://github.com/coder/claudecode.nvim
local claude_cmd = vim.fn.exepath("claude") -- PATH上の claude を動的に解決（バージョン更新に追従）
return {
  "coder/claudecode.nvim",
  cond = require("configs.ai_switch").claude,
  dependencies = {
    { "folke/snacks.nvim" },
  },
  opts = {
    terminal_cmd = claude_cmd ~= "" and claude_cmd or "claude",
  },
  config = true,
  event = "VeryLazy", -- 別ペインの claude から /ide で接続できるよう、起動時にサーバーを立てる
  -- <leader>a = AI prefix。CodeCompanion の aa / at / ai / as とは重ならない文字を使う
  keys = {
    { "<leader>ac", "<cmd>ClaudeCode<cr>", desc = "[Claude Code] 開閉" },
    { "<leader>af", "<cmd>ClaudeCodeFocus<cr>", desc = "[Claude Code] フォーカス" },
    { "<leader>ar", "<cmd>ClaudeCode --resume<cr>", desc = "[Claude Code] 過去の会話を選んで再開" },
    { "<leader>aC", "<cmd>ClaudeCode --continue<cr>", desc = "[Claude Code] 直前の会話を継続" },
    { "<leader>ab", "<cmd>ClaudeCodeAdd %<cr>", desc = "[Claude Code] このファイルを渡す" },
    { "<leader>av", ":ClaudeCodeSend<cr>", mode = "x", desc = "[Claude Code] 選択範囲を渡す" },
    { "<leader>av", "<cmd>ClaudeCodeTreeAdd<cr>", ft = "NvimTree", desc = "[Claude Code] ツリーのファイルを渡す" },
    { "<leader>ay", "<cmd>ClaudeCodeDiffAccept<cr>", desc = "[Claude Code] 変更案を採用" },
    { "<leader>an", "<cmd>ClaudeCodeDiffDeny<cr>", desc = "[Claude Code] 変更案を却下" },
  },
}
