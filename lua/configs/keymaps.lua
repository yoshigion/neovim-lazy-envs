-- lua/config/keymaps.lua
local map = vim.keymap.set
local opts = { noremap = true, silent = true }

---- nvim-tree.lua
-- Ctrl-e to toggle nvim-tree
map("n", "<C-e>", ":NvimTreeToggle<CR>", opts)

---- telescope.lua
map("n", "<leader>ff", ":Telescope find_files<CR>", opts)
map("n", "<leader>fg", ":Telescope live_grep<CR>", opts)

map("n", "<leader>fw", ":Telescope grep_string word_match=-w<CR>", { silent = true, desc = "カーソル下の単語を全文検索" })
map("n", "<leader>fb", ":Telescope buffers sort_mru=true<CR>", { silent = true, desc = "開いているファイル" })
map("n", "<leader>fr", ":Telescope resume<CR>", { silent = true, desc = "直前の検索を再表示" })
map("n", "<leader>fk", ":Telescope keymaps<CR>", { silent = true, desc = "キー割り当てを検索" })

---- 定義ジャンプ・コードリーディング（configs/jump.lua。LSP 固有のキーは configs/lsp.lua）
local jump = require("configs.jump")
map("n", "gd", jump.definition, { desc = "定義へジャンプ" })
map("n", "<C-]>", function()
  if vim.bo.buftype ~= "" then -- :help などは標準動作のまま
    return vim.cmd("normal! \29")
  end
  jump.definition()
end, { desc = "定義へジャンプ" })
map("n", "grr", jump.references, { desc = "参照の一覧" })
map("n", "<leader>p", jump.peek, { desc = "定義を覗く（移動しない）" })
map("n", "<leader>i", "<cmd>JumpInfo<cr>", { desc = "ジャンプできない原因を診断" })

-- AI（<leader>a で統一。Claude と GitHub Copilot の On/Off は configs/ai_switch.lua）
local ai = require("configs.ai_switch")
-- CodeCompanion（使うモデルの既定は plugins/codecompanion.lua）
map({ "n", "v" }, "<leader>aa", ai.when_any("<cmd>CodeCompanionChat<cr>"),        { desc = "[AI] Chat を開く" })
map({ "n", "v" }, "<leader>at", ai.when_any("<cmd>CodeCompanionChat Toggle<cr>"), { desc = "[AI] Chat トグル" })
map("n",          "<leader>ai", ai.when_any("<cmd>CodeCompanion<cr>"),            { desc = "[AI] インライン編集" })
map("v",          "<leader>ai", ai.when_any(":CodeCompanion<cr>"),                { desc = "[AI] 選択範囲をインライン編集" })
map({ "n", "v" }, "<leader>as", ai.when_any("<cmd>CodeCompanionChat Add<cr>"),    { desc = "[AI] 選択をチャットへ" })
-- エージェント。Claude を使うときは Claude Code が受け持つ（キーは plugins/claudecode.lua）。
-- Claude を止めているときは、同じキーを Copilot のエージェント（configs/agent.lua）に割り当てる。
-- 差分とエージェントの画面での ay・an は plugins/codecompanion.lua
if not ai.claude then
  local agent = require("configs.agent")
  map("n", "<leader>ac", ai.when_any(agent.toggle),                          { desc = "[Copilot] 開閉" })
  map("n", "<leader>af", ai.when_any(agent.focus),                           { desc = "[Copilot] フォーカス" })
  map("n", "<leader>aC", ai.when_any(function() agent.resume(true) end),     { desc = "[Copilot] 直前の会話を継続" })
  map("n", "<leader>ar", ai.when_any(function() agent.resume() end),         { desc = "[Copilot] 過去の会話を選んで再開" })
  map("n", "<leader>ab", ai.when_any(function() agent.send_file() end),      { desc = "[Copilot] このファイルを渡す" })
  map("x", "<leader>av", ai.when_any(agent.send_selection),                  { desc = "[Copilot] 選択範囲を渡す" })
  map("n", "<leader>ay", ai.when_any(function() agent.decide(true) end),     { desc = "[Copilot] 変更案を採用" })
  map("n", "<leader>an", ai.when_any(function() agent.decide(false) end),    { desc = "[Copilot] 変更案を却下" })
end
-- Copilot だけのキー（Claude と両方を使うときも有効）
map("n", "<leader>ad", ai.when_copilot("<cmd>CodeCompanionCodeReview<cr>"), { desc = "[Copilot] 変更をまとめて確認" })
map("n", "<leader>al", ai.when_copilot(function() require("codecompanion").toggle_cli() end), { desc = "[Copilot] CLI を端末の画面で開閉" })

-- diagnostic keymaps
map("n", "]d", function()
  vim.diagnostic.jump({ count = 1, float = true })
end, { desc = "次の診断へジャンプしてフロート表示" })
map("n", "[d", function()
  vim.diagnostic.jump({ count = -1, float = true })
end, { desc = "前の診断へジャンプしてフロート表示" })
