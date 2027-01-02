-- lua/configs/copilot_host.lua
-- 会社の GitHub（<会社名>.ghe.com）のアカウントで Copilot を使うための設定。
-- 接続先は環境変数 COPILOT_GH_HOST（無ければ GH_HOST）で決める。変数と優先順位は Copilot CLI と同じ。
-- 未設定なら github.com を使い、このファイルは何もしない。
local M = {}

---@return string? ghe.com のホスト名（例: octocorp.ghe.com）
function M.host()
  local value = vim.env.COPILOT_GH_HOST or vim.env.GH_HOST or ""
  return value:lower():gsub("^https?://", ""):match("^([%w-]+%.ghe%.com)/?$")
end

---copilot.lua の auth_provider_url に渡す URL
function M.url()
  local host = M.host()
  return host and ("https://%s/"):format(host)
end

---:Copilot auth で保存されたサインイン情報を読む
local function read_token(host)
  local db = vim.fs.joinpath(vim.env.XDG_CONFIG_HOME or vim.fs.normalize("~/.config"), "github-copilot", "auth.db")
  if not vim.uv.fs_stat(db) or vim.fn.executable("sqlite3") == 0 then return end
  local sql = ("SELECT token_ciphertext FROM oauth_tokens WHERE auth_authority = '%s' ORDER BY last_used_at DESC LIMIT 1")
  local out = vim.system({ "sqlite3", "-readonly", db, sql:format(host) }, { text = true }):wait()
  local token = vim.trim(out.stdout or "")
  return token ~= "" and token or nil
end

---CodeCompanion の copilot アダプターは接続先が github.com に固定されているため、ghe.com に向け直す。
---CodeCompanion を更新して動かなくなったら、まず次の2つのファイルを確認する。
---  adapters/http/copilot/token.lua（_oauth_token、_copilot_token、init）、utils/curl.lua（request、request_sync）
function M.patch_codecompanion()
  local host = M.host()
  if not host then return end
  local token = require("codecompanion.adapters.http.copilot.token")
  local curl = require("codecompanion.utils.curl")

  -- サインイン情報を ghe.com のものにする。無いときに github.com のものを代わりに送らないよう、ここで止める
  local init = token.init
  token.init = function(adapter)
    token._oauth_token = token._oauth_token or read_token(host)
    if not token._oauth_token then
      vim.notify(host .. " のサインイン情報がありません。:Copilot auth を実行してください", vim.log.levels.ERROR)
      return false
    end
    return init(adapter)
  end

  local function rewrite(opts)
    local url = opts.url
    if vim.startswith(url, "https://api.github.com/copilot_internal/") then
      url = url:gsub("^https://api%.github%.com", "https://api." .. host)
    elseif vim.startswith(url, "https://api.githubcopilot.com/") then
      local api = vim.tbl_get(token, "_copilot_token", "endpoints", "api") or ("https://copilot-api." .. host)
      url = api .. url:sub(#"https://api.githubcopilot.com" + 1)
    end
    return vim.tbl_extend("force", opts, { url = url })
  end
  for _, name in ipairs({ "request", "request_sync" }) do
    local original = curl[name]
    curl[name] = function(opts) return original(rewrite(opts)) end
  end
end

return M
