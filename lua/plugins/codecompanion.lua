-- lua/plugins/codecompanion.lua
-- チャット・インライン編集と、Copilot のエージェント。Claude と GitHub Copilot の On/Off は lua/configs/ai_switch.lua。
--   anthropic   : Anthropic API（Claude）。環境変数 ANTHROPIC_API_KEY を使う。Claude を使うときの既定
--   copilot     : Copilot Chat の API。:Copilot auth のサインインを共有する。Claude を止めているときの既定
--   copilot_acp : Copilot CLI（エージェント）。copilot login のサインインを使う
-- キーは lua/configs/keymaps.lua、エージェントの操作は lua/configs/agent.lua。
local ai = require("configs.ai_switch")

return {
  "olimorris/codecompanion.nvim",
  cond = ai.any,
  dependencies = {
    { "nvim-lua/plenary.nvim" },
    { "nvim-treesitter/nvim-treesitter" },
  },
  config = function()
    if ai.copilot then require("configs.copilot_host").patch_codecompanion() end -- 会社の GitHub（ghe.com）を使う場合
    local adapter = ai.claude and "anthropic" or "copilot"
    require("codecompanion").setup({
      adapters = {
        http = {
          anthropic = ai.claude and function()
            return require("codecompanion.adapters").extend("anthropic", {
              env = {
                api_key = "ANTHROPIC_API_KEY",
              },
            })
          end or nil,
        },
        acp = {
          extend = {
            copilot_acp = {
              parameters = {
                clientCapabilities = {
                  -- 人が操作する画面だと伝える（伝えないと自動処理として扱われる。copilot help acp）
                  _meta = { ["github.com/copilot"] = { interactive = true } },
                },
              },
            },
          },
        },
      },
      interactions = {
        -- モデルを固定する場合は adapter = { name = adapter, model = "..." } と書く。Copilot の既定は auto（自動で選ばれる）。
        -- （adapter と並べて model を書いても使われない）
        -- 両方を使うときは、チャットの画面の ga で Copilot に切り替えられる。
        chat = { adapter = adapter },
        inline = { adapter = adapter },
        cmd = { adapter = adapter }, -- :CodeCompanionCmd
        background = { adapter = adapter },
        -- Copilot CLI を端末の画面のまま使う場合（<leader>al）
        cli = ai.copilot and {
          agent = "copilot",
          opts = { auto_insert = true }, -- 画面に入ったら、すぐ入力できるようにする
          agents = {
            copilot = {
              cmd = "copilot",
              args = {},
              resume_args = { "--continue" },
              description = "Copilot CLI",
            },
          },
        } or nil,
        shared = {
          keymaps = {
            accept_change = { modes = { n = "<leader>ay" } },
            reject_change = { modes = { n = "<leader>an" } },
          },
        },
      },
      display = {
        diff = { threshold_for_chat = 0 }, -- 小さな変更案も、差分の画面で開く
        cli = { window = { position = "right" } },
      },
    })

    -- 止めているほうを、接続先の一覧（チャットの画面の ga）からも外す
    local adapters = require("codecompanion.config").adapters
    if not ai.claude then adapters.http.anthropic, adapters.acp.claude_code = nil, nil end
    if not ai.copilot then adapters.http.copilot, adapters.acp.copilot_acp = nil, nil end

    -- 指示を挿入モードのまま送ると、編集画面も挿入モードになり、採用・却下のキーが文字として入ってしまう
    vim.api.nvim_create_autocmd("User", {
      pattern = "CodeCompanionInlineStarted",
      group = vim.api.nvim_create_augroup("InlineStopInsert", { clear = true }),
      callback = vim.schedule_wrap(function() vim.cmd.stopinsert() end),
    })
  end,
}
