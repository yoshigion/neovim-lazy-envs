-- lua/plugins/copilot.lua
-- GitHub Copilot の入力補完。候補はカーソルの先に薄い文字で出る。
-- 採用と手動での呼び出しは <C-j>（cmp.lua）。サインインは :Copilot auth
return {
  "zbirenbaum/copilot.lua",
  cond = require("configs.ai_switch").copilot,
  cmd = "Copilot",
  event = "InsertEnter",
  opts = {
    auth_provider_url = require("configs.copilot_host").url(), -- 会社の GitHub（ghe.com）を使う場合
    panel = { enabled = false },
    suggestion = {
      auto_trigger = true, -- 補完は AI クレジットを消費しないため、自動で出す
      keymap = {
        accept = false, -- <C-j> に割り当てる（cmp.lua）
        accept_line = "<C-l>",
        next = "<M-]>",
        prev = "<M-[>",
        dismiss = "<C-]>",
      },
    },
    filetypes = { ["*"] = true },
    -- 秘密情報を置くことの多いファイルは Copilot に渡さない
    should_attach = function(buf, name)
      if not vim.bo[buf].buflisted or vim.bo[buf].buftype ~= "" then return false end
      local base = vim.fs.basename(name)
      return not (base:match("^%.env") or base:match("%.pem$") or base:match("%.key$") or base:match("^id_%w+$"))
    end,
    server_opts_overrides = {
      -- 日本語の編集で増分同期が落ちた事例があるため、常に全文を送る（lsp/efm.lua と同じ対策）
      flags = { allow_incremental_sync = false },
    },
  },
  config = function(_, opts)
    require("copilot").setup(opts)
    -- 起動直後の :Copilot auth や :Copilot status は、言語サーバーの準備が済んでいないと
    -- 何も表示せずに終わる。準備を待ってから実行する（use_client を呼ぶのは :Copilot コマンドだけ）
    local client = require("copilot.client")
    local use_client = client.use_client
    client.use_client = function(callback)
      vim.wait(60000, function() return client.is_disabled() or client.initialized end, 50)
      use_client(callback)
    end
  end,
}
