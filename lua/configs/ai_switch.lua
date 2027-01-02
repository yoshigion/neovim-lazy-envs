-- lua/configs/ai_switch.lua
-- Claude と GitHub Copilot の On/Off。~/.bashrc に次のように書いたほうは、補完・チャット・エージェントを読み込まない。
--   export NVIM_CLAUDE=off     Claude を使わない（オフィスなど）
--   export NVIM_COPILOT=off    GitHub Copilot を使わない
-- 何も書かなければ両方を使う。行を消して端末を開き直すと元に戻る。setup/install.sh と test/run.sh も同じ変数に従う。
-- 両方を使うときは、共通のキーとチャットの既定を Claude が受け持つ（lua/configs/keymaps.lua、lua/plugins/cmp.lua）。
local M = {
  claude = vim.env.NVIM_CLAUDE ~= "off",
  copilot = vim.env.NVIM_COPILOT ~= "off",
}
M.any = M.claude or M.copilot

local function notifier(message)
  return function() vim.notify(message, vim.log.levels.WARN) end
end

---Copilot だけで使うキーの動作。止めている間は「停止中」の通知に置き換える
function M.when_copilot(action)
  return M.copilot and action or notifier("GitHub Copilot は停止中です（NVIM_COPILOT=off）")
end

---どちらか一方があれば使えるキーの動作。両方を止めている間は「停止中」の通知に置き換える
function M.when_any(action)
  return M.any and action or notifier("Claude と GitHub Copilot は停止中です（NVIM_CLAUDE=off、NVIM_COPILOT=off）")
end

return M
