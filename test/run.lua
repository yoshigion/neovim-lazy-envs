local W = vim.fs.normalize(vim.uv.fs_realpath(vim.env.WORK))
local only = vim.split(vim.env.ONLY or "", "%s+", { trimempty = true })
local pass, fail = 0, 0

local function say(s) io.stdout:write(s .. "\n") end
local function report(ok, label, detail)
  if ok then pass = pass + 1 else fail = fail + 1 end
  say(("  %s %-46s %s"):format(ok and "OK" or "NG", label, detail or ""))
end
local function wait(ms, f) return vim.wait(ms, f, 50) end
local last_msg = ""
vim.notify = function(m) last_msg = m end
vim.api.nvim_echo = function() end -- 結果表示と混ざるのを防ぐ

local function cursor_on(line_pat, word)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  for i, l in ipairs(lines) do
    if l:find(line_pat, 1, true) then
      local s = l:find(line_pat, 1, true) + (line_pat:find(word, 1, true) - 1)
      vim.api.nvim_win_set_cursor(0, { i, s - 1 })
      return
    end
  end
  error("pattern not found: " .. line_pat)
end
local function press(keys)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "x", false)
end
local function place()
  return vim.api.nvim_buf_get_name(0):gsub("^" .. vim.pesc(W) .. "/", "") .. ":" .. vim.fn.line(".")
end
local J = require("configs.jump")
local function via() return J.last and J.last.via or "-" end

---@param t {dir:string,file:string,at:string,word:string,to:string,lsp:string?,keys:string?,label:string,nolsp:boolean?}
local function jump(t)
  vim.cmd("silent! %bwipeout!")
  local src = W .. "/" .. t.dir .. "/" .. t.file
  vim.cmd.edit(src)
  if t.lsp then
    wait(60000, function()
      local c = vim.lsp.get_clients({ bufnr = 0, name = t.lsp })[1]
      return c and c.initialized and c:supports_method("textDocument/definition")
    end)
  end
  local from
  -- 索引が終わるまでは ctags が答えることがあるため、期待した段が答えるまで繰り返す
  local ok = wait(t.lsp and 40000 or 6000, function()
    if vim.api.nvim_buf_get_name(0) ~= src then vim.cmd.edit(src) end
    cursor_on(t.at, t.word)
    from, J.last = place(), nil
    press(t.keys or "gd")
    return wait(3500, function() return place() == t.to and (not t.via or via() == t.via) end)
  end)
  local got, how = place(), via()
  report(ok, t.label, ("%s → %s [%s]"):format(from, got, how))
  if ok and not t.keys then
    press("<C-t>")
    if not wait(1000, function() return place() == from end) then report(false, "  <C-t> で戻る", place()) end
  end
end

local function wait_tags(dir)
  local p = require("configs.tags").path(W .. "/" .. dir)
  return wait(10000, function() return vim.uv.fs_stat(p) ~= nil end)
end
local function stop_lsp()
  for _, c in ipairs(vim.lsp.get_clients()) do c:stop(true) end
  wait(3000, function() return #vim.lsp.get_clients() == 0 end)
end

local T = {}
function T.cpp()
  jump({ label = "C++ 別ファイルの実装へ", dir = "cpp", file = "src/main.cpp", at = "total_area(a", word = "total_area", lsp = "clangd", to = "cpp/src/shape.cpp:5", via = "LSP" })
  jump({ label = "C++ #include 先へ", dir = "cpp", file = "src/main.cpp", at = "shape.hpp", word = "shape", lsp = "clangd", to = "cpp/include/shape.hpp:1", via = "LSP" })
  jump({ label = "C++ ヘッダ⇔ソース (<leader>h)", dir = "cpp", file = "src/shape.cpp", at = "namespace geo {", word = "geo", lsp = "clangd", keys = "\\h", to = "cpp/include/shape.hpp:1" })
end
function T.cnodb()
  jump({ label = "C ビルド情報なしでも実装(.c)へ", dir = "cnodb", file = "src/app.c", at = "uart_send(0", word = "uart_send", lsp = "clangd", to = "cnodb/src/drv_uart.c:4", via = "ctags" })
  jump({ label = "C #include 漏れでも実装(.c)へ", dir = "cnodb", file = "src/legacy.c", at = "uart_send(1", word = "uart_send", lsp = "clangd", to = "cnodb/src/drv_uart.c:4" })
  stop_lsp()
  vim.lsp.enable("clangd", false)
  jump({ label = "C LSPなしでも実装(.c)へ", dir = "cnodb", file = "src/app.c", at = "uart_send(0", word = "uart_send", to = "cnodb/src/drv_uart.c:4", via = "ctags" })
  vim.lsp.enable("clangd", true)
end
function T.py()
  jump({ label = "Python クラス定義へ", dir = "py", file = "main.py", at = "Greeter(", word = "Greeter", lsp = "basedpyright", to = "py/pkg/util.py:1", via = "LSP" })
  jump({ label = "Python メソッド定義へ", dir = "py", file = "main.py", at = "g.greet", word = "greet", lsp = "basedpyright", to = "py/pkg/util.py:5", via = "LSP" })
end
function T.rs()
  jump({ label = "Rust メソッド定義へ", dir = "rs", file = "src/main.rs", at = "c.bump", word = "bump", lsp = "rust-analyzer", to = "rs/src/util.rs:8", via = "LSP" })
end
function T.rb()
  jump({ label = "Ruby クラス定義へ", dir = "rb", file = "main.rb", at = "Greeter.new", word = "Greeter", lsp = "ruby_lsp", to = "rb/lib/greeter.rb:1", via = "LSP" })
  jump({ label = "Ruby メソッド定義へ", dir = "rb", file = "main.rb", at = "g.greet", word = "greet", lsp = "ruby_lsp", to = "rb/lib/greeter.rb:6", via = "LSP" })
end
function T.lua()
  jump({ label = "Lua 関数定義へ", dir = "lua", file = "main.lua", at = "util.double", word = "double", lsp = "lua_ls", to = "lua/util.lua:2", via = "LSP" })
end
function T.sh()
  jump({ label = "bash source 先の関数へ", dir = "sh", file = "main.sh", at = "greet_user ", word = "greet_user", lsp = "bashls", to = "sh/lib/util.sh:3", via = "LSP" })
  jump({ label = "bash source 先のファイルへ", dir = "sh", file = "main.sh", at = "lib/util.sh", word = "util", lsp = "bashls", to = "sh/lib/util.sh:1", via = "LSP" })
  jump({ label = "bash 動的に読み込む関数へ", dir = "sh", file = "main.sh", at = "plugin_hello", word = "plugin_hello", lsp = "bashls", to = "sh/plugins/hello.sh:2", via = "ctags" })

  vim.cmd("silent! %bwipeout!")
  vim.cmd.edit(W .. "/sh/main.sh")
  local d = {}
  wait(20000, function()
    d = vim.tbl_filter(function(x) return x.source == "shellcheck" and x.code == "SC2086" end, vim.diagnostic.get(0))
    return #d > 0
  end)
  report(#d > 0, "shellcheck の指摘", d[1] and ("SC2086（%d行目）"):format(d[1].lnum + 1) or "なし")

  -- ftplugin/sh.lua の字下げ幅（空白4つ）に揃うかを見る
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "#!/usr/bin/env bash", "if true; then", "  echo ok", "fi" })
  press("\\=")
  local function line() return vim.api.nvim_buf_get_lines(0, 2, 3, false)[1] end
  report(wait(10000, function() return line() == "    echo ok" end), "shfmt での整形", vim.inspect(line()))
end
function T.doc()
  jump({ label = "AsciiDoc include:: 先へ", dir = "doc", file = "index.adoc", at = "design.adoc", word = "design", to = "doc/chapters/design.adoc:1" })
  jump({ label = "AsciiDoc <<id>>（別ファイル）へ", dir = "doc", file = "index.adoc", at = "sec-design", word = "sec", to = "doc/chapters/design.adoc:1" })
  jump({ label = "AsciiDoc xref:file#id へ", dir = "doc", file = "index.adoc", at = "api.adoc#api-list", word = "api", to = "doc/chapters/api.adoc:5" })
  jump({ label = "AsciiDoc 見出しの自動ID へ", dir = "doc", file = "index.adoc", at = "_全体_構成", word = "_", to = "doc/index.adoc:11" })
  jump({ label = "Markdown リンク先の見出しへ", dir = "doc", file = "guide.md", at = "setup.md#", word = "setup", lsp = "marksman", to = "doc/setup.md:3", via = "LSP" })
  for _, f in ipairs({ "index.adoc", "guide.md" }) do
    vim.cmd("silent! %bwipeout!")
    vim.cmd.edit(W .. "/doc/" .. f)
    if f == "guide.md" then vim.api.nvim_buf_set_lines(0, -1, -1, false, { "", "これは弱い表現かもしれないと思います" }) end
    wait(10000, function() return #vim.lsp.get_clients({ bufnr = 0, name = "efm" }) > 0 end)
    vim.cmd("silent write")
    local d
    wait(20000, function()
      d = vim.tbl_filter(function(x) return x.source == "textlint" end, vim.diagnostic.get(0))
      return #d > 0
    end)
    report(#d > 0, "textlint の指摘 (" .. f .. ")", d[1] and ("%d件: %s"):format(#d, vim.split(d[1].message, "\n")[1]) or "なし")
  end
end
function T.complete()
  for _, t in ipairs({
    { "cpp/src/main.cpp", "clangd", "  geo::tot", "total_area" },
    { "py/main.py", "basedpyright", "g.gre", "greet" },
    { "rs/src/util.rs", "rust-analyzer", "fn z(){ Counter::ne", "new" },
    { "rb/main.rb", "ruby_lsp", "Greet", "Greeter" },
    { "lua/main.lua", "lua_ls", "util.dou", "double" },
    { "sh/main.sh", "bashls", "greet", "greet_user" },
  }) do
    vim.cmd("silent! %bwipeout!")
    vim.cmd.edit(W .. "/" .. t[1])
    wait(60000, function()
      local c = vim.lsp.get_clients({ bufnr = 0, name = t[2] })[1]
      return c and c.initialized
    end)
    local cmp, hit = nil, nil
    wait(40000, function()
      vim.api.nvim_buf_set_lines(0, -1, -1, false, { t[3] })
      vim.api.nvim_win_set_cursor(0, { vim.api.nvim_buf_line_count(0), #t[3] })
      if t[1]:match("main.cpp$") then -- 関数の中で補完する
        vim.api.nvim_buf_set_lines(0, -2, -1, false, {})
        vim.api.nvim_buf_set_lines(0, 3, 3, false, { t[3] })
        vim.api.nvim_win_set_cursor(0, { 4, #t[3] })
      end
      local c = vim.lsp.get_clients({ bufnr = 0, name = t[2] })[1]
      if not c then return false end
      local p = vim.lsp.util.make_position_params(0, c.offset_encoding)
      p.position.character = #t[3]
      vim.wait(400)
      local r = c:request_sync("textDocument/completion", p, 5000, 0)
      for _, it in ipairs(r and r.result and (r.result.items or r.result) or {}) do
        if (it.label .. (it.filterText or "")):find(t[4], 1, true) then hit = it.label end
      end
      return hit ~= nil
    end)
    report(hit ~= nil, "補完 " .. t[2], hit and vim.trim(hit) or "候補なし")
  end
  require("lazy").load({ plugins = { "nvim-cmp" } })
  local names = vim.tbl_map(function(s) return s.name end, require("cmp").get_config().sources)
  report(vim.tbl_contains(names, "nvim_lsp"), "nvim-cmp の候補元", table.concat(names, ", "))
end

local AI = {}
function AI.copilot()
  vim.cmd("silent! %bwipeout!")
  vim.cmd.edit(W .. "/py/main.py")
  -- GitHub からの通知（利用権がない場合など）は選択画面になり、入力待ちで止まる。答えずに文面だけ控える
  local notice
  vim.lsp.handlers["window/showMessageRequest"] = function(_, params)
    notice = params.message
    return vim.NIL
  end
  require("lazy").load({ plugins = { "copilot.lua" } })
  local client, started
  started = wait(60000, function()
    client = vim.lsp.get_clients({ bufnr = 0, name = "copilot" })[1]
    return client ~= nil and require("copilot.client").initialized -- 接続先の設定を送り終えるまで待つ
  end)
  -- サインイン済みなら GitHub に問い合わせるため、社内のプロキシ経由などでは時間がかかることがある
  local r = started and client:request_sync("checkStatus", vim.empty_dict(), 60000, 0) or nil
  local status = vim.tbl_get(r or {}, "result", "status")
  local signed_in = status == "OK"
  local detail = not started and "起動しません（:checkhealth copilot で確認）"
    or not r and "起動したが、60秒待っても応答なし（通信を確認して再実行）"
    or signed_in and "サインイン済み"
    or status == "NotSignedIn" and "未サインイン（:Copilot auth）"
    or status == "NotAuthorized" and "サインイン済みだが、このアカウントでは Copilot を使えない"
    or status or vim.tbl_get(r, "err", "message") or "不明な応答"
  local host = require("configs.copilot_host").host() or "github.com"
  report(status ~= nil and status ~= "NotAuthorized", "Copilot の言語サーバー", host .. " " .. detail)
  if notice then say("     GitHub からの通知: " .. notice) end
  if signed_in then -- 実際に候補が返るかは、サインイン後だけ確かめられる
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "def fibonacci(n):", "    " })
    vim.wo.virtualedit = "onemore" -- 挿入モードと同じく、カーソルを行末の先に置く
    vim.api.nvim_win_set_cursor(0, { 2, 4 })
    local text, reason
    wait(30000, function()
      vim.wait(300) -- 変更がサーバーに届くのを待つ
      local done
      require("copilot.api").get_completions(client, require("copilot.util").get_doc_params(), function(err, data)
        text, done = vim.tbl_get(data or {}, "completions", 1, "displayText"), true
        reason = type(err) == "table" and err.message or err
      end)
      vim.wait(10000, function() return done end, 50)
      return text ~= nil
    end)
    report(text ~= nil, "Copilot の補完", text and vim.split(text, "\n")[1] or reason or "候補なし")
    -- チャット用の認証だけを確かめる（モデルは呼ばないため、AI クレジットは消費しない）
    local chat = require("codecompanion.adapters.http.copilot.token").fetch({ force = true })
    report(chat.copilot_token ~= nil, "Copilot のチャット", vim.tbl_get(chat, "endpoints", "api") or "認証できません")
  end
  local cli = require("configs.agent").has_cli()
  local name = cli and "copilot_acp" or "copilot"
  local ok, adapter = pcall(function() return require("codecompanion.adapters").resolve(name) end)
  report(ok and adapter ~= nil and adapter.name == name, "Copilot のエージェント", cli and "Copilot CLI" or "CodeCompanion の内蔵ツール")
end

-- Claude は、API を呼ばずに確かめられる範囲だけを調べる（料金がかからないように）
function AI.claude()
  require("lazy").load({ plugins = { "claudecode.nvim", "nvim-cmp" } })
  local port
  wait(10000, function()
    port = require("claudecode").state.port
    return port ~= nil
  end)
  local cmd = vim.fn.exepath("claude")
  report(port ~= nil and cmd ~= "", "Claude Code の接続待ち", port and cmd ~= "" and cmd or port and "claude コマンドが見つかりません" or "起動しません")
  local key = vim.env.ANTHROPIC_API_KEY and "" or "（ANTHROPIC_API_KEY が未設定）"
  local ok, adapter = pcall(function() return require("codecompanion.adapters").resolve("anthropic") end)
  report(ok and adapter ~= nil and adapter.name == "anthropic", "Claude のチャット", "CodeCompanion" .. key)
  local names = vim.tbl_map(function(x) return x.name end, require("cmp").get_config().sources)
  report(vim.tbl_contains(names, "minuet"), "Claude の補完", "minuet" .. key)
end

-- 止めているほうは、プラグインが読み込まれていないことを確かめる
local function check_off(label, var, plugins)
  local loaded = vim.tbl_filter(function(p) return require("lazy.core.config").plugins[p] ~= nil end, plugins)
  report(#loaded == 0, label .. " は停止中", #loaded == 0 and var .. "=off" or "読み込まれています: " .. table.concat(loaded, ", "))
end

function T.ai()
  local ai = require("configs.ai_switch")
  if ai.claude then AI.claude() else check_off("Claude", "NVIM_CLAUDE", { "claudecode.nvim", "minuet-ai.nvim" }) end
  if ai.copilot then AI.copilot() else check_off("GitHub Copilot", "NVIM_COPILOT", { "copilot.lua" }) end
  if ai.any then
    local want = ai.claude and "anthropic" or "copilot"
    local got = require("codecompanion.config").interactions.chat.adapter
    report(got == want, "チャットの既定", tostring(type(got) == "table" and got.name or got))
    local A = require("codecompanion.config").adapters
    local listed = (A.http.anthropic ~= nil) == ai.claude and (A.acp.claude_code ~= nil) == ai.claude
      and (A.http.copilot ~= nil) == ai.copilot and (A.acp.copilot_acp ~= nil) == ai.copilot
    report(listed, "チャットの接続先の一覧", listed and "使うものだけ" or "On/Off と一致しません")
  end
end

local v = vim.version()
say(("Neovim %d.%d.%d"):format(v.major, v.minor, v.patch))
for _, name in ipairs({ "cpp", "cnodb", "py", "rs", "rb", "lua", "sh", "doc", "complete", "ai" }) do
  if #only == 0 or vim.tbl_contains(only, name) then
    say("[" .. name .. "]")
    if name == "cnodb" then
      vim.cmd.edit(W .. "/cnodb/src/app.c")
      if not wait_tags("cnodb") then report(false, "ctags 自動生成", "") end
    end
    if name == "sh" then
      vim.cmd.edit(W .. "/sh/main.sh")
      if not wait_tags("sh") then report(false, "ctags 自動生成", "") end
    end
    local ok, err = xpcall(T[name], debug.traceback)
    if not ok then report(false, name, err) end
  end
end
say(("結果: %d 件成功 / %d 件失敗"):format(pass, fail))
stop_lsp()
vim.cmd(fail == 0 and "qall!" or "cquit 1")
