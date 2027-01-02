-- lua/configs/lsp.lua
-- 言語サーバーの有効化と共通キー。サーバーごとの設定は lsp/<name>.lua。
-- Rust は rustaceanvim が起動するため、ここには含めない（二重起動すると競合する）。
local M = {}

M.servers = { "clangd", "basedpyright", "ruff", "ruby_lsp", "lua_ls", "bashls", "marksman", "efm" }

---整形。none-ls に使えるツールがあればそれを、なければ言語サーバーを使う
local function format()
  local buf = vim.api.nvim_get_current_buf()
  local clients = vim.lsp.get_clients({ bufnr = buf, method = "textDocument/formatting" })
  local none_ls = vim.iter(clients):any(function(c) return c.name == "null-ls" end)
  vim.lsp.buf.format({
    async = true,
    filter = function(c) return not none_ls or c.name == "null-ls" end,
  })
end

local function attach_keymaps(buf)
  local function map(lhs, rhs, desc, mode)
    for _, m in ipairs(type(mode) == "table" and mode or { mode or "n" }) do
      -- ftplugin/ で決めたバッファ専用のキー（Rust の <leader>ca など）を優先する
      local exists = vim.api.nvim_buf_call(buf, function() return vim.fn.maparg(lhs, m, false, true) end)
      if exists.buffer ~= 1 then
        vim.keymap.set(m, lhs, rhs, { buffer = buf, silent = true, desc = "[LSP] " .. desc })
      end
    end
  end
  local function picker(name)
    return function() require("telescope.builtin")[name]() end
  end
  map("gri", picker("lsp_implementations"), "実装へ")
  map("grt", picker("lsp_type_definitions"), "型の定義へ")
  map("grc", vim.lsp.buf.incoming_calls, "呼び出し元")
  map("gro", vim.lsp.buf.outgoing_calls, "呼び出し先")
  map("grh", function() vim.lsp.buf.typehierarchy("subtypes") end, "派生型の一覧")
  map("gO", picker("lsp_document_symbols"), "ファイル内のシンボル一覧")
  map("<leader>fs", picker("lsp_dynamic_workspace_symbols"), "プロジェクト全体のシンボル検索")
  map("<leader>ca", vim.lsp.buf.code_action, "コードアクション", { "n", "x" })
  map("<leader>=", format, "整形", { "n", "x" })
end

function M.setup()
  -- 全サーバー共通の capabilities（nvim-cmp のスニペット補完に対応）
  local caps = vim.lsp.protocol.make_client_capabilities()
  caps.textDocument.completion.completionItem.snippetSupport = true
  caps.textDocument.completion.completionItem.resolveSupport =
    { properties = { "documentation", "detail", "additionalTextEdits" } }
  vim.lsp.config("*", { capabilities = caps })

  -- 導入済みのサーバーだけ有効化する（未導入の言語でエラーを出さない）
  for _, name in ipairs(M.servers) do
    if vim.fn.executable(vim.lsp.config[name].cmd[1]) == 1 then vim.lsp.enable(name) end
  end

  vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("LspKeymaps", { clear = true }),
    callback = function(ev)
      local client = vim.lsp.get_client_by_id(ev.data.client_id)
      -- Copilot は補完専用で全てのファイルに付くため、キーの割り当て対象から外す
      if not client or client.name == "copilot" then return end
      -- Python の hover は basedpyright に任せる（ruff は lint と整形を担当）
      if client.name == "ruff" then client.server_capabilities.hoverProvider = false end
      attach_keymaps(ev.buf)
    end,
  })
end

return M
