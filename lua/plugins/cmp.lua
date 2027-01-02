-- lua/plugins/cmp.lua
return {
  "hrsh7th/nvim-cmp",
  event = "InsertEnter",
  dependencies = {
    -- LSP
    { "hrsh7th/cmp-nvim-lsp" },
    -- Buffer/Vim-builtin functionality
    { "hrsh7th/cmp-buffer" },  -- buffer
    -- Filesystem paths
    { "hrsh7th/cmp-path" },
    -- Command line
    { "hrsh7th/cmp-cmdline" },
    -- Snippets
    { "L3MON4D3/LuaSnip" },  -- luasnip
    -- For luasnip users.
    { "saadparwaiz1/cmp_luasnip" },
    { "rafamadriz/friendly-snippets" },
    { "milanglacier/minuet-ai.nvim" }, -- Claude による補完（NVIM_CLAUDE=off なら読み込まない）
    { "nvim-lua/plenary.nvim" },
  },
  config = function()
    local cmp = require("cmp")
    local luasnip = require("luasnip")
    require("luasnip.loaders.from_vscode").lazy_load()

    local ai = require("configs.ai_switch")
    -- Copilot の候補（薄い文字）を隠す / 戻す
    local function hide_copilot(hidden)
      vim.b.copilot_suggestion_hidden = hidden
      require("copilot.suggestion").update_preview()
    end

    local sources = { { name = "nvim_lsp" }, { name = "luasnip" } }
    if ai.claude then table.insert(sources, { name = "minuet" }) end -- Claude（minuet-ai 経由）
    vim.list_extend(sources, { { name = "buffer" }, { name = "path" } })

    cmp.setup({
      snippet = {
        expand = function(args)
          luasnip.lsp_expand(args.body)
        end,
      },
      mapping = cmp.mapping.preset.insert({
        ["<CR>"] = cmp.mapping.confirm({ select = true }),
        ["<Tab>"] = cmp.mapping(function(fallback)
          if cmp.visible() then
            cmp.select_next_item()
          elseif luasnip.expand_or_jumpable() then
            luasnip.expand_or_jump()
          else
            fallback()
          end
        end, { "i", "s" }),
        ["<S-Tab>"] = cmp.mapping(function(fallback)
          if cmp.visible() then
            cmp.select_prev_item()
          elseif luasnip.jumpable(-1) then
            luasnip.jump(-1)
          else
            fallback()
          end
        end, { "i", "s" }),
        ["<C-b>"] = cmp.mapping.scroll_docs(-4),
        ["<C-f>"] = cmp.mapping.scroll_docs(4),
        ["<C-Space>"] = cmp.mapping.complete(),
        ["<C-e>"] = cmp.mapping.abort(),
        -- AI の補完。Copilot の候補（薄い文字）が出ていれば採用する。出ていなければ、Claude を使うときは Claude の補完を、
        -- Copilot だけのときは Copilot の候補を呼び出す。どちらも止めている間は通常の補完を開く
        ["<C-j>"] = cmp.mapping(function()
          local copilot = ai.copilot and require("copilot.suggestion")
          if copilot and copilot.is_visible() then return copilot.accept() end
          if ai.claude then
            return cmp.complete({ config = { sources = cmp.config.sources({ { name = "minuet" } }) } })
          end
          if not copilot then return cmp.complete() end
          cmp.close()
          hide_copilot(false)
          if not copilot.is_visible() then copilot.next() end
        end, { "i" }),
      }),
      -- Claude 補完の応答を待つ（既定の 500ms では間に合わない）
      performance = ai.claude and { fetching_timeout = 2000 } or nil,
      -- lazydev（vim.* API。Lua のみ）だけは他より先のグループに置く
      sources = vim.list_extend({ { name = "lazydev", group_index = 0 } }, cmp.config.sources(sources)),
    })

    -- 補完メニューと Copilot の候補が重ならないよう、メニューが開いている間は候補を隠す
    if ai.copilot then
      cmp.event:on("menu_opened", function() hide_copilot(true) end)
      cmp.event:on("menu_closed", function() hide_copilot(false) end)
    end
  end,
}
