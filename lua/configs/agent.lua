-- lua/configs/agent.lua
-- Copilot エージェントの画面。キーは lua/configs/keymaps.lua。
-- Copilot CLI（copilot コマンド）があればそれを使い、無ければ CodeCompanion 内蔵のツールで代用する。
-- Copilot CLI は組織の設定で使えない場合があるため、入れていなくても同じキーで動くようにしている。
local M = {}

local agent ---@type CodeCompanion.Chat? 使用中のエージェントのチャット

function M.has_cli()
  local path = vim.fn.exepath("copilot")
  return path ~= "" and not vim.startswith(path, "/mnt/") -- WSL2 から見える Windows 側の copilot は使わない
end

---閉じられていなければ、使用中のチャットを返す
local function current()
  if agent and require("codecompanion").buf_get_chat(agent.bufnr) ~= agent then agent = nil end
  return agent
end

local function create()
  local cli = M.has_cli()
  agent = require("codecompanion").chat({
    params = { adapter = cli and "copilot_acp" or "copilot" },
    stop_context_insertion = true, -- 選択範囲は M.send_selection で渡す
    window_opts = { position = "right" },
  })
  if agent and not cli then agent.tool_registry:add("agent") end
  return agent
end

---表示してフォーカスする。まだ無ければ作る
function M.focus()
  local chat = current()
  if not chat then return create() end
  local last = require("codecompanion").last_chat()
  if last and last ~= chat and last.ui:is_visible() then last.ui:hide() end
  require("codecompanion").restore(chat.bufnr)
  return chat
end

function M.toggle()
  local chat = current()
  if chat and chat.ui:is_visible() then return chat.ui:hide() end
  M.focus()
end

local function send(text)
  local chat = M.focus()
  if chat then chat.prompt:add({ content = text }) end
end

---ファイルの場所を渡す（中身はエージェントが自分で読む）
function M.send_file(path)
  path = path or vim.api.nvim_buf_get_name(0)
  if path == "" then return vim.notify("ファイル名がないため渡せません", vim.log.levels.WARN) end
  local buf = vim.fn.bufnr(path)
  if buf ~= -1 and vim.bo[buf].modified then
    vim.notify("未保存の変更があります。エージェントが読むのは保存済みの内容です", vim.log.levels.WARN)
  end
  send(("`%s`\n"):format(vim.fn.fnamemodify(path, ":.")))
end

---NvimTree でカーソルのあるファイルを渡す
function M.send_tree_node()
  local node = require("nvim-tree.api").tree.get_node_under_cursor()
  if node and node.absolute_path then M.send_file(node.absolute_path) end
end

---選択範囲を、ファイル名と行番号を付けて渡す
function M.send_selection()
  local first, last = vim.fn.line("v"), vim.fn.line(".")
  if first > last then first, last = last, first end
  local lines = vim.api.nvim_buf_get_lines(0, first - 1, last, false)
  local path, ft = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(0), ":."), vim.bo.filetype
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  send(("`%s` %d-%d 行目:\n```%s\n%s\n```\n"):format(path, first, last, ft, table.concat(lines, "\n")))
end

---確認待ちの間だけエージェントの画面に割り当てられるキーの動作を返す
local function pending(chat, name)
  local lhs = require("codecompanion.config").interactions.shared.keymaps[name].modes.n
  local map = vim.api.nvim_buf_call(chat.bufnr, function() return vim.fn.maparg(lhs, "n", false, true) end)
  return map.buffer == 1 and map.callback or nil
end

---変更案を採用・却下する。差分とエージェントの画面では CodeCompanion のキーが先に働くため、ここに来るのは
---別の画面にいるときか、エージェントが「1回だけ却下」の選択肢を送ってこなかったとき
function M.decide(accept)
  local chat = current()
  local choose = chat and pending(chat, accept and "accept_change" or "reject_change")
  if chat and not accept then choose = choose or pending(chat, "cancel") end
  if not choose then return vim.notify("確認待ちの変更案はありません") end
  if accept then -- 内容を見ないまま採用しないよう、先にエージェントの画面へ移る
    M.focus()
    return vim.notify("内容を確認してから、もう一度押すと採用します（gv で差分を表示）")
  end
  choose()
  for _, win in ipairs(vim.api.nvim_list_wins()) do -- 開いたままの差分を閉じる
    local buf = vim.api.nvim_win_get_buf(win)
    local q = vim.api.nvim_buf_call(buf, function() return vim.fn.maparg("q", "n", false, true) end)
    if q.buffer == 1 and q.desc == "Close diff" then vim.api.nvim_win_close(win, true) end
  end
end

---過去の会話を再開する。latest なら最後の会話、そうでなければ一覧から選ぶ
function M.resume(latest)
  if not M.has_cli() then
    return vim.notify("会話の再開には Copilot CLI が必要です（setup/install.sh --only copilot）", vim.log.levels.WARN)
  end
  local old = current()
  if old then old:close() end
  local chat = create()
  if not chat then return end

  -- エージェントの起動が終わってから、CodeCompanion の /resume を実行する
  vim.api.nvim_create_autocmd("User", {
    pattern = "CodeCompanionACPSessionPost",
    once = true,
    callback = vim.schedule_wrap(function()
      if current() ~= chat then return end
      local select = vim.ui.select
      if latest then
        -- 一覧は新しい順に並ぶ。先頭を選んだことにする
        vim.ui.select = function(items, _, on_choice)
          vim.ui.select = select
          on_choice(items[1], 1)
        end
      end
      require("codecompanion.interactions.chat.slash_commands.builtin.resume")
        .new({ Chat = chat, config = {}, context = chat.buffer_context })
        :execute()
    end),
  })
end

return M
