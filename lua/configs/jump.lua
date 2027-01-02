-- 定義ジャンプの統合。
--   1段目 LSP     : 型・スコープを理解した正確な答え
--   2段目 ctags   : LSP 未対応／ビルド情報なし／索引中でも名前で見つける
--   3段目 ripgrep : 最後の手段。プロジェクト全文から単語検索
-- どの段で見つけたかを必ず表示する。戻るのは従来どおり <C-t>（または <C-o>）。
local tags = require("configs.tags")
local M = {}

local LSP_TIMEOUT = 3000 -- ms。索引中の clangd などを待ち続けないための上限
local HEADER = { h = true, hh = true, hpp = true, hxx = true, inl = true }

-- ctags の言語名 ←→ filetype。別言語の同名シンボルに飛ばないための絞り込み
local LANG_OF = {
  c = { "C", "C++" }, cpp = { "C", "C++" }, python = { "Python" }, rust = { "Rust" },
  ruby = { "Ruby" }, lua = { "Lua" }, sh = { "Sh" }, make = { "Make" },
  asciidoc = { "Asciidoc" }, markdown = { "Markdown" },
}

---@class devenv.Item
---@field filename string
---@field lnum integer 1始まり
---@field col integer 1始まり
---@field text string|nil
---@field via string "LSP" | "ctags" | "rg"

local function ext(path) return (path:match("%.([%w]+)$") or ""):lower() end

local function same_place(a, b) return a.filename == b.filename and a.lnum == b.lnum end

local function here()
  return { filename = vim.api.nvim_buf_get_name(0), lnum = vim.fn.line("."), col = vim.fn.col(".") }
end

local function line_text(filename, lnum)
  local buf = vim.fn.bufnr(filename)
  if buf ~= -1 and vim.api.nvim_buf_is_loaded(buf) then
    return vim.trim(vim.api.nvim_buf_get_lines(buf, lnum - 1, lnum, false)[1] or "")
  end
  if vim.fn.filereadable(filename) == 0 then return "" end
  return vim.trim(vim.fn.readfile(filename, "", lnum)[lnum] or "")
end

local function dedupe(items)
  local seen, out = {}, {}
  for _, it in ipairs(items) do
    local key = it.filename .. ":" .. it.lnum
    if not seen[key] then
      seen[key] = true
      out[#out + 1] = it
    end
  end
  return out
end

---ctags から完全一致の定義を引く
---@return devenv.Item[]
function M.ctags(name, bufnr)
  bufnr = bufnr or 0
  if name == "" then return {} end
  -- LSP が設定する tagfunc を外さないと taglist() が LSP に問い合わせてしまう
  local tagfunc = vim.bo[bufnr].tagfunc
  vim.bo[bufnr].tagfunc = ""
  local ok, list = pcall(vim.api.nvim_buf_call, bufnr, function()
    return vim.fn.taglist("^" .. name:gsub("[%^%$%.%*%[%]~\\/]", "\\%0") .. "$", vim.api.nvim_buf_get_name(bufnr))
  end)
  vim.bo[bufnr].tagfunc = tagfunc
  if not ok then return {} end

  local langs = LANG_OF[vim.bo[bufnr].filetype]
  local items = {}
  for _, t in ipairs(list) do
    local lang_ok = not langs or not t.language or vim.tbl_contains(langs, t.language)
    local lnum = tonumber(t.line)
    if lang_ok and lnum then
      items[#items + 1] = {
        filename = vim.fs.normalize(t.filename), lnum = lnum, col = 1,
        text = ("[%s] %s"):format(t.kind or "?", line_text(t.filename, lnum)),
        kind = t.kind, via = "ctags",
      }
    end
  end
  return dedupe(items)
end

---タグスタックに現在位置を積む（<C-t> で戻れるようにする）
local function push_tagstack(name)
  local pos = vim.fn.getcurpos()
  pos[1] = vim.api.nvim_get_current_buf()
  vim.cmd("normal! m'")
  vim.fn.settagstack(vim.api.nvim_get_current_win(), { items = { { tagname = name, from = pos } } }, "t")
end

local function open(item, name)
  push_tagstack(name)
  if vim.fs.normalize(vim.api.nvim_buf_get_name(0)) ~= item.filename then
    vim.cmd.edit(vim.fn.fnameescape(item.filename))
  end
  local last = vim.api.nvim_buf_line_count(0)
  local lnum = math.min(item.lnum, last)
  local col = item.col
  if item.via ~= "LSP" then -- 行内のシンボル位置に合わせる
    local s = (vim.api.nvim_buf_get_lines(0, lnum - 1, lnum, false)[1] or ""):find(name, 1, true)
    col = s or 1
  end
  pcall(vim.api.nvim_win_set_cursor, 0, { lnum, math.max(col - 1, 0) })
  vim.cmd("normal! zvzz")
end

local function present(items, name, title)
  M.last = { via = items[1].via, name = name, count = #items }
  if #items == 1 then
    open(items[1], name)
    vim.api.nvim_echo({ { ("%s: %s"):format(items[1].via, name) } }, false, {})
    return
  end
  -- 候補が複数なら quickfix にも残し、Telescope があればプレビュー付きで選ぶ
  push_tagstack(name)
  vim.fn.setqflist({}, " ", { title = title .. ": " .. name, items = vim.tbl_map(function(it)
    return { filename = it.filename, lnum = it.lnum, col = it.col, text = ("%s %s"):format(it.via, it.text or "") }
  end, items) })
  local ok, builtin = pcall(require, "telescope.builtin")
  if ok then
    builtin.quickfix({ prompt_title = title .. ": " .. name })
  else
    vim.cmd("botright copen")
  end
end

---ripgrep で単語検索（非同期）
function M.grep(name, title)
  if name == "" then return end
  local root = tags.root(0) or vim.fn.getcwd()
  vim.system({ "rg", "--vimgrep", "--word-regexp", "--fixed-strings", "--max-columns=300", "--", name, root }, { text = true }, function(res)
    vim.schedule(function()
      local items, cur = {}, here()
      for line in vim.gsplit(res.stdout or "", "\n", { trimempty = true }) do
        local f, l, c, txt = line:match("^(.-):(%d+):(%d+):(.*)$")
        if f then
          local it = { filename = vim.fs.normalize(f), lnum = tonumber(l), col = tonumber(c), text = vim.trim(txt), via = "rg" }
          if not same_place(it, cur) then items[#items + 1] = it end
        end
      end
      items = dedupe(items)
      if #items == 0 then
        vim.notify("見つかりません: " .. name .. "（:JumpInfo で状態を確認できます）", vim.log.levels.WARN)
      else
        present(items, name, title or "全文検索")
      end
    end)
  end)
end

---LSP に問い合わせ、全クライアントの結果をまとめて返す（非同期・タイムアウト付き）
local function lsp_locations(method, cb)
  local bufnr = vim.api.nvim_get_current_buf()
  local clients = vim.lsp.get_clients({ bufnr = bufnr, method = method })
  if #clients == 0 then return cb({}, false) end
  local win, done = vim.api.nvim_get_current_win(), false
  local function finish(items, timed_out)
    if done then return end
    done = true
    cb(items, true, timed_out)
  end
  local cancel = vim.lsp.buf_request_all(bufnr, method, function(client)
    local p = vim.lsp.util.make_position_params(win, client.offset_encoding)
    if method == "textDocument/references" then
      p.context = { includeDeclaration = false }
    end
    return p
  end, function(results)
    local items = {}
    for id, r in pairs(results) do
      local client = vim.lsp.get_client_by_id(id)
      local res = r.result
      if client and res and not vim.tbl_isempty(res) then
        if not vim.islist(res) then res = { res } end
        for _, it in ipairs(vim.lsp.util.locations_to_items(res, client.offset_encoding)) do
          items[#items + 1] = {
            filename = vim.fs.normalize(it.filename), lnum = it.lnum, col = it.col,
            text = vim.trim(it.text or ""), via = "LSP",
          }
        end
      end
    end
    finish(dedupe(items))
  end)
  vim.defer_fn(function()
    if not done then
      pcall(cancel)
      finish({}, true)
    end
  end, LSP_TIMEOUT)
end

---C/C++: clangd が実装の .c/.cpp を知らず「ヘッダの宣言」までしか答えられない場合、
---ctags が知っている実装を優先する。
local function prefer_implementation(items, name, ft)
  if ft ~= "c" and ft ~= "cpp" then return items end
  if #items ~= 1 or not HEADER[ext(items[1].filename)] then return items end
  local bodies = {}
  for _, t in ipairs(M.ctags(name)) do
    if same_place(t, items[1]) then return items end -- ヘッダ側が定義そのもの（inline/型/マクロ）
    if (t.kind == "function" or t.kind == "f") and not HEADER[ext(t.filename)] then bodies[#bodies + 1] = t end
  end
  if #bodies == 0 then return items end
  local cur = here()
  bodies = vim.tbl_filter(function(b) return not same_place(b, cur) end, bodies)
  -- 実装の上でジャンプしたときは宣言へ（clangd と同じ「行き来」の挙動）
  return #bodies == 0 and items or bodies
end

---定義へジャンプ（gd / <C-]>）
function M.definition()
  local name = vim.fn.expand("<cword>")
  local bufnr, ft = vim.api.nvim_get_current_buf(), vim.bo.filetype
  if ft == "asciidoc" and require("configs.asciidoc").jump() then return end

  lsp_locations("textDocument/definition", function(items, _, timed_out)
    if vim.api.nvim_get_current_buf() ~= bufnr then return end
    items = prefer_implementation(items, name, ft)
    local cur = here()
    if #items == 1 and same_place(items[1], cur) then
      -- LSP が「今いる場所が定義」と答えた。本当に定義なら使われている場所を出す。
      -- ただし #include 漏れの C では、呼び出し箇所そのものを（暗黙の宣言として）返してくるため、
      -- ctags が別の場所に定義を知っていればそちらへ飛ぶ。
      local defs = M.ctags(name)
      local at_def = vim.iter(defs):any(function(t) return same_place(t, cur) end)
      if at_def or #defs == 0 then return M.references() end
      return present(defs, name, "定義(ctags)")
    end
    if #items > 0 then return present(items, name, "定義") end

    if timed_out then vim.notify("LSP 応答なし → ctags で検索します", vim.log.levels.INFO) end
    local found = vim.tbl_filter(function(t) return not same_place(t, cur) end, M.ctags(name))
    if #found > 0 then return present(found, name, "定義(ctags)") end
    M.grep(name, "定義が見つからず全文検索")
  end)
end

---参照の一覧（grr）
function M.references()
  local name = vim.fn.expand("<cword>")
  lsp_locations("textDocument/references", function(items)
    local cur = here()
    items = vim.tbl_filter(function(t) return not same_place(t, cur) end, items)
    if #items > 0 then return present(items, name, "参照") end
    M.grep(name, "参照(全文検索)")
  end)
end

---定義を移動せずフロートで覗く（<leader>p）。q か <Esc> で閉じる
function M.peek()
  local name = vim.fn.expand("<cword>")
  local ft = vim.bo.filetype
  lsp_locations("textDocument/definition", function(items)
    items = prefer_implementation(items, name, ft)
    if #items == 0 then items = M.ctags(name) end
    local it = items[1]
    if not it then return vim.notify("見つかりません: " .. name, vim.log.levels.WARN) end
    local lines = vim.fn.readfile(it.filename)
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].bufhidden, vim.bo[buf].modifiable = "wipe", false
    local pft = vim.filetype.match({ filename = it.filename, contents = lines })
    if pft and not pcall(vim.treesitter.start, buf, vim.treesitter.language.get_lang(pft) or pft) then
      vim.bo[buf].syntax = pft
    end
    local win = vim.api.nvim_open_win(buf, true, {
      relative = "cursor", row = 1, col = 0, border = "rounded",
      width = math.min(100, math.floor(vim.o.columns * 0.8)), height = math.min(20, math.floor(vim.o.lines * 0.5)),
      title = (" %s:%d [%s] "):format(vim.fn.fnamemodify(it.filename, ":~:."), it.lnum, it.via),
    })
    vim.wo[win].number, vim.wo[win].cursorline = true, true
    pcall(vim.api.nvim_win_set_cursor, win, { it.lnum, 0 })
    vim.cmd("normal! zt")
    for _, k in ipairs({ "q", "<Esc>" }) do
      vim.keymap.set("n", k, "<cmd>close<cr>", { buffer = buf, nowait = true })
    end
  end)
end

---「なぜ飛べないのか」を表示する
function M.info()
  local bufnr = vim.api.nvim_get_current_buf()
  local file, ft = vim.api.nvim_buf_get_name(bufnr), vim.bo.filetype
  local out = { "ファイル種別 : " .. (ft ~= "" and ft or "(なし)") }
  local function add(s) out[#out + 1] = s end

  local clients = vim.tbl_filter(function(c)
    return c:supports_method("textDocument/definition")
  end, vim.lsp.get_clients({ bufnr = bufnr }))
  if #clients == 0 then
    add("1段目 LSP    : × 定義ジャンプに対応するサーバーが未接続（:checkhealth vim.lsp）")
    for _, name in ipairs(require("configs.lsp").servers) do
      local cfg = vim.lsp.config[name]
      if vim.tbl_contains(cfg.filetypes or {}, ft) and vim.fn.executable(cfg.cmd[1]) == 0 then
        add("               " .. cfg.cmd[1] .. " が未導入です（setup/install.sh で導入）")
      end
    end
  end
  for _, c in ipairs(clients) do
    add(("1段目 LSP    : ○ %s  root=%s"):format(c.name, c.root_dir or "(単独ファイル)"))
  end

  if ft == "c" or ft == "cpp" then
    local dir = vim.fs.dirname(file)
    local db
    for d in vim.fs.parents(file) do
      for _, rel in ipairs({ "compile_commands.json", "build/compile_commands.json", "compile_flags.txt" }) do
        if vim.uv.fs_stat(d .. "/" .. rel) then db = d .. "/" .. rel break end
      end
      if db then break end
    end
    local dotclangd = vim.fs.find(".clangd", { path = dir, upward = true })[1]
    if db then
      add("  ビルド情報 : ○ " .. db)
    elseif dotclangd then
      add("  ビルド情報 : △ .clangd のみ " .. dotclangd)
    else
      add("  ビルド情報 : × compile_commands.json がありません。clangd は別ファイルの定義や")
      add("               include パスを知らないため、精度が大きく落ちます。")
      add("               作り方: CMake → (mkdir -p build && cd build && cmake .. -DCMAKE_EXPORT_COMPILE_COMMANDS=ON)")
      add("                       Make  → bear -- make")
    end
  end

  local root = tags.root(bufnr)
  if ft == "ruby" and root and vim.uv.fs_stat(root .. "/Gemfile") and not vim.uv.fs_stat(root .. "/Gemfile.lock") then
    add("  Gemfile.lock: × ないため ruby-lsp が起動できません。bundle install を実行してください")
  end
  if ft == "ruby" and #clients == 0 and vim.fn.executable("ruby-lsp") == 1 then
    local r = vim.system({ "ruby-lsp", "--version" }, { cwd = root or vim.fs.dirname(file), text = true }):wait(5000)
    if r.code ~= 0 then
      add("  rbenv      : × このプロジェクトの Ruby に ruby-lsp がありません")
      add("               setup/install.sh --only ruby で、導入済みの全ての版に入ります")
    end
  end
  if ft == "python" then
    for _, c in ipairs(clients) do
      local py = vim.tbl_get(c.config, "settings", "python", "pythonPath")
      if py then add("  Python     : " .. py) end
    end
  end
  if ft == "rust" and not vim.fs.root(bufnr, "Cargo.toml") then
    add("  Cargo.toml : × 見つからないため rust-analyzer は単独ファイルとしてしか解析できません")
  end

  local tagfile = root and tags.path(root)
  local st = tagfile and vim.uv.fs_stat(tagfile)
  if st then
    add(("2段目 ctags  : ○ %s（%.1f MB, %s）"):format(tagfile, st.size / 1048576, os.date("%m/%d %H:%M", st.mtime.sec)))
  else
    add("2段目 ctags  : × 未生成（:TagsUpdate で作成" .. (root and "）" or "。git 管理外のため自動生成の対象外）"))
  end
  add("3段目 rg     : " .. (vim.fn.executable("rg") == 1 and "○" or "× ripgrep がありません"))
  vim.notify(table.concat(out, "\n"))
  return out
end

function M.setup()
  vim.o.tagcase = "match"
  vim.api.nvim_create_user_command("JumpInfo", M.info, { desc = "定義ジャンプの状態を診断" })
end

return M
