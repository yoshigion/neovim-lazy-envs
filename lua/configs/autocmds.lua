-- lua/configs/autocmds.lua

--local group = vim.api.nvim_create_augroup("MyAutoCmds", { clear = true })

-- 保存時に自動でフォーマット
--vim.api.nvim_create_autocmd("BufWritePre", {
--  group = group,
--  pattern = "*",
--  callback = function()
--    vim.lsp.buf.format({ async = false })
--  end,
--})

-- Claude Code や Copilot CLI など外部で書き換えられたファイルを自動で読み直す
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold", "TermLeave" }, {
  group = vim.api.nvim_create_augroup("AutoRead", { clear = true }),
  callback = function()
    if vim.fn.mode() ~= "c" and vim.fn.getcmdwintype() == "" then
      vim.cmd("silent! checktime")
    end
  end,
})
