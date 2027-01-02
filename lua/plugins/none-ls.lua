-- lua/plugins/none-ls.lua
return {
  "nvimtools/none-ls.nvim",
  dependencies = {
    "nvim-lua/plenary.nvim",
  },
  config = function()
    local null_ls = require("null-ls")

    -- 実行ファイルがあるツールだけ登録する（ないものを登録すると、開くたびにエラーが出る）
    local function if_installed(cmd)
      return function() return vim.fn.executable(cmd) == 1 end
    end

    null_ls.setup({
      sources = {
        -- Formatting
        null_ls.builtins.formatting.stylua.with({
          condition = if_installed("stylua"),
          filetypes = { "lua" },
        }),
        -- シェルスクリプトの整形（shfmt）は lsp/bashls.lua が受け持つ。
        -- none-ls から呼ぶと ftplugin/sh.lua の字下げ幅が渡らず、タブになる。
        null_ls.builtins.formatting.prettierd.with({
          condition = if_installed("prettierd"),
          filetypes = { "javascript", "typescript", "json", "markdown" },
        }),
        null_ls.builtins.formatting.black.with({
          condition = if_installed("black"),
          filetypes = { "python" },
        }),

        -- Diagnostics(Linter)
        null_ls.builtins.diagnostics.selene.with({
          condition = if_installed("selene"),
          filetypes = { "lua", "luau" },
        }),
        null_ls.builtins.diagnostics.dotenv_linter.with({
          condition = if_installed("dotenv-linter"),
          filetypes = { "sh" },
        }),
        null_ls.builtins.diagnostics.vale.with({
          condition = if_installed("vale"),
          filetypes = { "markdown", "tex", "asciidoc" },
        }),
      },
    })
  end,
}
