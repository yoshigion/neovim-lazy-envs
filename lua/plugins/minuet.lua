-- lua/plugins/minuet.lua
-- Claude による補完。<C-j> で手動起動する（キーは cmp.lua）。
return {
  "milanglacier/minuet-ai.nvim",
  cond = require("configs.ai_switch").claude,
  config = function()
    require("minuet").setup({
      provider = "claude",
      cmp = { enable_auto_complete = false }, -- 手動起動だけにする
      provider_options = {
        claude = {
          model = "claude-haiku-5-5",
          -- 思考が max_tokens を使い切り、候補が出なくなるのを防ぐ
          optional = { thinking = { type = "disabled" } },
        },
      },
    })
  end,
}
