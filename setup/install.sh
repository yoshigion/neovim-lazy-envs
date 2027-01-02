#!/usr/bin/env bash
# Neovim 開発環境のセットアップ（WSL2 Ubuntu / Ubuntu PC 共通）
#   setup/install.sh                 すべて導入
#   setup/install.sh --only a,b      指定した手順だけ実行
#   setup/install.sh --skip a,b      指定した手順を飛ばす
#   setup/install.sh --check         導入状況の確認だけ
# 手順: apt nvim ctags clangd lua bash docs node python rust ruby claude copilot config plugins
# ~/.bashrc の NVIM_CLAUDE=off / NVIM_COPILOT=off で使わないことにしたほうは、導入も確認も飛ばす。
# 前提: Ruby は rbenv、Node.js は nvm、Python は pyenv で管理し、Neovim は /opt/neovim に置く。
#       rbenv / nvm / pyenv 本体の導入手順は setup/README.md を参照。
# 何度実行しても安全。導入済みで版が合っているものは飛ばす。
set -Eeuo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(dirname "$HERE")"
# shellcheck source=versions.env
source "$HERE/versions.env"

BIN="$HOME/.local/bin"
OPT="$HOME/.local/opt/devenv"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
NVIM_ROOT=/opt/neovim
NVIM_DIR="$NVIM_ROOT/nvim-linux-x86_64"
ALL_STEPS=(apt nvim ctags clangd lua bash docs node python rust ruby claude copilot config plugins)
PATH_ORIG="$PATH"
export PATH="$NVIM_DIR/bin:$BIN:$HOME/.cargo/bin:$PATH"

if [ -t 1 ]; then B=$'\e[1m'; G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; N=$'\e[0m'; else B=; G=; Y=; R=; N=; fi
step() { printf '\n%s== %s%s\n' "$B" "$*" "$N"; }
ok()   { printf '  %s✓%s %s\n' "$G" "$N" "$*"; }
warn() { printf '  %s!%s %s\n' "$Y" "$N" "$*"; WARNINGS+=("$*"); }
die()  { printf '%s✗ %s%s\n' "$R" "$*" "$N" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
WARNINGS=()

is_wsl() { [ -n "${WSL_DISTRO_NAME:-}" ] || grep -qi microsoft /proc/version 2>/dev/null; }

case "$(uname -m)" in
  x86_64) ;;
  *) die "このスクリプトは x86_64 用です（$(uname -m) を検出）" ;;
esac

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
on_err() { printf '%s✗ 失敗: %s 行目: %s%s\n' "$R" "$1" "$2" "$N" >&2; }
trap 'on_err "$LINENO" "$BASH_COMMAND"' ERR
fetch() { curl -fsSL --retry 3 -o "$2" "$1" || die "ダウンロード失敗: $1（社内プロキシなら https_proxy を確認）"; }

# ~/.local/bin にリンクを張る。自分が作ったもの以外は上書きしない
link() { # link <実体> <コマンド名>
  local target="$1" name="$BIN/$2"
  if [ -L "$name" ] && [[ "$(readlink "$name")" == "$OPT"/* ]]; then
    ln -sfn "$target" "$name"
  elif [ -e "$name" ] || [ -L "$name" ]; then
    warn "$name は既にあるため変更しません（$target を使うには手動で差し替え）"
  else
    ln -s "$target" "$name"
  fi
}
# 版つきで $OPT/<名前>-<版> に展開し、$OPT/<名前> を切り替える
done_already() { [ -e "$OPT/$1-$2/.ok" ] && ln -sfn "$OPT/$1-$2" "$OPT/$1"; }
commit_dir()   { touch "$OPT/$1-$2/.ok"; ln -sfn "$OPT/$1-$2" "$OPT/$1"; }
fresh_dir()    { rm -rf "${OPT:?}/$1-$2"; mkdir -p "$OPT/$1-$2"; }

# --- バージョン管理ツール（本体は導入済みであることが前提）
load_nvm() {
  export NVM_DIR="${NVM_DIR:-$([ -s "$CONF/nvm/nvm.sh" ] && echo "$CONF/nvm" || echo "$HOME/.nvm")}"
  [ -s "$NVM_DIR/nvm.sh" ] || return 1
  # shellcheck disable=SC1091
  nvm_run . "$NVM_DIR/nvm.sh" --no-use
}
nvm_run() { # nvm は set -eu を想定していないため、一時的に外して実行する
  local rc=0
  trap - ERR; set +eu
  "$@"; rc=$?
  set -eu; trap 'on_err "$LINENO" "$BASH_COMMAND"' ERR
  return "$rc"
}
load_rbenv() {
  if ! have rbenv && [ -x "$HOME/.rbenv/bin/rbenv" ]; then PATH="$HOME/.rbenv/bin:$PATH"; fi
  have rbenv || return 1
  PATH="$(rbenv root)/shims:$PATH"
}
load_pyenv() {
  if ! have pyenv && [ -x "$HOME/.pyenv/bin/pyenv" ]; then PATH="$HOME/.pyenv/bin:$PATH"; fi
  have pyenv || return 1
  PATH="$(pyenv root)/shims:$PATH"
}
check_managers() {
  local lacking=()
  if [[ " ${steps[*]} " == *" node "* ]]; then load_nvm || lacking+=(nvm); fi
  if [[ " ${steps[*]} " == *" ruby "* ]]; then load_rbenv || lacking+=(rbenv); fi
  if [[ " ${steps[*]} " == *" python "* ]]; then load_pyenv || lacking+=(pyenv); fi
  if [ ${#lacking[@]} -gt 0 ]; then
    die "${lacking[*]} が見つかりません。setup/README.md の「2台目」の手順で先に導入してください"
  fi
}
# Claude と GitHub Copilot の On/Off（lua/configs/ai_switch.lua と同じ変数）
claude_enabled()  { [ "${NVIM_CLAUDE:-}" != off ]; }
copilot_enabled() { [ "${NVIM_COPILOT:-}" != off ]; }
ruby_ready()   { have rbenv && [ -x "$(rbenv root)/versions/$RUBY_VERSION/bin/ruby" ]; }
python_ready() { have pyenv && [ -x "$(pyenv root)/versions/$PYTHON_VERSION/bin/python" ]; }

do_apt() {
  local pkgs=(build-essential git curl unzip xz-utils ripgrep cmake bear tmux pkg-config
    sqlite3) # sqlite3 は、CodeCompanion が Copilot のサインイン情報を読むのに使う
  if ! is_wsl; then pkgs+=(wl-clipboard xclip); fi # WSL2 は win32yank.exe を使う
  # Ruby / Python をこれからビルドする場合だけ、必要なライブラリを加える
  if ! python_ready; then
    pkgs+=(libssl-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev libncurses-dev
      tk-dev libxml2-dev libxmlsec1-dev libffi-dev liblzma-dev libzstd-dev)
  fi
  if ! ruby_ready; then
    pkgs+=(autoconf patch libssl-dev libyaml-dev libreadline-dev zlib1g-dev libgmp-dev
      libncurses-dev libffi-dev libgdbm-dev uuid-dev)
  fi
  local missing=() p
  for p in "${pkgs[@]}"; do
    [[ "$(dpkg-query -W -f='${Status}' "$p" 2>/dev/null || true)" == *"ok installed"* ]] || missing+=("$p")
  done
  if [ ${#missing[@]} -eq 0 ]; then ok "必要なパッケージは導入済み"; return; fi
  echo "  導入: ${missing[*]}（sudo のパスワードを求められます）"
  sudo apt-get update -qq
  sudo apt-get install -y "${missing[@]}"
  ok "apt パッケージ"
}

do_nvim() {
  local cur="" sudo="" bak
  if [ -x "$NVIM_DIR/bin/nvim" ]; then cur="$("$NVIM_DIR/bin/nvim" --version | sed -n '1s/^NVIM v//p')"; fi
  if [ "$cur" = "$NVIM_VERSION" ]; then
    ok "Neovim $cur（$NVIM_DIR）"
  elif [ -n "$cur" ] && [ "$(printf '%s\n' "$cur" "$NVIM_VERSION" | sort -V | tail -1)" = "$cur" ]; then
    warn "Neovim $cur は versions.env の $NVIM_VERSION より新しいため、そのまま使います（2台を揃えるなら versions.env を更新）"
  else
    fetch "https://github.com/neovim/neovim/releases/download/v$NVIM_VERSION/nvim-linux-x86_64.tar.gz" "$TMP/nvim-linux-x86_64.tar.gz"
    tar tzf "$TMP/nvim-linux-x86_64.tar.gz" >/dev/null
    if [ -d "$NVIM_ROOT" ]; then [ -w "$NVIM_ROOT" ] || sudo=sudo; else [ -w "$(dirname "$NVIM_ROOT")" ] || sudo=sudo; fi
    if [ -n "$sudo" ]; then echo "  $NVIM_ROOT への展開に sudo を使います"; fi
    $sudo mkdir -p "$NVIM_ROOT"
    if [ -n "$cur" ]; then # 前の版は残しておく
      bak="$NVIM_DIR.v$cur"
      if [ -e "$bak" ]; then bak="$bak.$(date +%Y%m%d%H%M%S)"; fi
      $sudo mv "$NVIM_DIR" "$bak"
      echo "  前の版を退避: $bak"
    fi
    $sudo tar xf "$TMP/nvim-linux-x86_64.tar.gz" --no-same-owner -C "$NVIM_ROOT"
    ok "Neovim $NVIM_VERSION を $NVIM_DIR に展開"
  fi
  case ":$PATH_ORIG:" in
    *":$NVIM_DIR/bin:"*) ;;
    *) warn "PATH に $NVIM_DIR/bin がありません。~/.bashrc に追加してください" ;;
  esac
}

do_ctags() {
  if ! done_already ctags "$CTAGS_VERSION"; then
    if ! have gcc || ! have make; then die "ctags のビルドに gcc / make が必要です（先に --only apt）"; fi
    fetch "https://github.com/universal-ctags/ctags/releases/download/v$CTAGS_VERSION/universal-ctags-$CTAGS_VERSION.tar.gz" "$TMP/ctags.tgz"
    mkdir -p "$TMP/ctags" && tar -xzf "$TMP/ctags.tgz" -C "$TMP/ctags" --strip-components=1
    fresh_dir ctags "$CTAGS_VERSION"
    echo "  ctags をビルド中（1分ほど）"
    (cd "$TMP/ctags" && ./configure --prefix="$OPT/ctags-$CTAGS_VERSION" >"$TMP/ctags.log" 2>&1 \
      && make -j"$(nproc)" >>"$TMP/ctags.log" 2>&1 && make install >>"$TMP/ctags.log" 2>&1) \
      || { tail -20 "$TMP/ctags.log"; die "ctags のビルドに失敗"; }
    commit_dir ctags "$CTAGS_VERSION"
  fi
  link "$OPT/ctags/bin/ctags" ctags
  ok "$("$OPT/ctags/bin/ctags" --version | head -1 | cut -d, -f1)"
}

do_clangd() {
  if ! done_already clangd "$CLANGD_VERSION"; then
    fetch "https://github.com/clangd/clangd/releases/download/$CLANGD_VERSION/clangd-linux-$CLANGD_VERSION.zip" "$TMP/clangd.zip"
    unzip -q "$TMP/clangd.zip" -d "$TMP"
    fresh_dir clangd "$CLANGD_VERSION"
    cp -a "$TMP/clangd_$CLANGD_VERSION/." "$OPT/clangd-$CLANGD_VERSION/"
    commit_dir clangd "$CLANGD_VERSION"
  fi
  link "$OPT/clangd/bin/clangd" clangd
  ok "$("$OPT/clangd/bin/clangd" --version | head -1)"
}

do_lua() {
  if ! done_already luals "$LUALS_VERSION"; then
    fetch "https://github.com/LuaLS/lua-language-server/releases/download/$LUALS_VERSION/lua-language-server-$LUALS_VERSION-linux-x64.tar.gz" "$TMP/luals.tgz"
    fresh_dir luals "$LUALS_VERSION"
    tar -xzf "$TMP/luals.tgz" -C "$OPT/luals-$LUALS_VERSION"
    # 実体は自分の隣の main.lua を探すため、リンクではなくラッパー経由で起動する
    printf '#!/bin/sh\nexec "%s/luals/bin/lua-language-server" "$@"\n' "$OPT" >"$OPT/luals-$LUALS_VERSION/run"
    chmod +x "$OPT/luals-$LUALS_VERSION/run"
    commit_dir luals "$LUALS_VERSION"
  fi
  link "$OPT/luals/run" lua-language-server
  ok "lua-language-server $("$OPT/luals/run" --version)"
}

# bash-language-server 本体は npm のパッケージなので do_node で入れる。ここでは診断と整形のツールを入れる
do_bash() {
  if ! done_already shellcheck "$SHELLCHECK_VERSION"; then
    fetch "https://github.com/koalaman/shellcheck/releases/download/v$SHELLCHECK_VERSION/shellcheck-v$SHELLCHECK_VERSION.linux.x86_64.tar.xz" "$TMP/shellcheck.txz"
    fresh_dir shellcheck "$SHELLCHECK_VERSION"
    tar -xJf "$TMP/shellcheck.txz" -C "$OPT/shellcheck-$SHELLCHECK_VERSION" --strip-components=1
    commit_dir shellcheck "$SHELLCHECK_VERSION"
  fi
  link "$OPT/shellcheck/shellcheck" shellcheck
  if ! done_already shfmt "$SHFMT_VERSION"; then
    fresh_dir shfmt "$SHFMT_VERSION"
    fetch "https://github.com/mvdan/sh/releases/download/v$SHFMT_VERSION/shfmt_v${SHFMT_VERSION}_linux_amd64" "$OPT/shfmt-$SHFMT_VERSION/shfmt"
    chmod +x "$OPT/shfmt-$SHFMT_VERSION/shfmt"
    commit_dir shfmt "$SHFMT_VERSION"
  fi
  link "$OPT/shfmt/shfmt" shfmt
  ok "shellcheck $("$OPT/shellcheck/shellcheck" --version | sed -n 's/^version: //p') / shfmt $("$OPT/shfmt/shfmt" --version)"
}

do_docs() {
  if ! done_already marksman "$MARKSMAN_VERSION"; then
    fresh_dir marksman "$MARKSMAN_VERSION"
    fetch "https://github.com/artempyanykh/marksman/releases/download/$MARKSMAN_VERSION/marksman-linux-x64" "$OPT/marksman-$MARKSMAN_VERSION/marksman"
    chmod +x "$OPT/marksman-$MARKSMAN_VERSION/marksman"
    commit_dir marksman "$MARKSMAN_VERSION"
  fi
  link "$OPT/marksman/marksman" marksman
  if have efm-langserver && [[ "$(command -v efm-langserver)" != "$BIN/efm-langserver" ]]; then
    ok "既存の efm-langserver を使用（$(command -v efm-langserver)）"
  elif ! done_already efm "$EFM_VERSION"; then
    fetch "https://github.com/mattn/efm-langserver/releases/download/v$EFM_VERSION/efm-langserver_v${EFM_VERSION}_linux_amd64.tar.gz" "$TMP/efm.tgz"
    fresh_dir efm "$EFM_VERSION"
    tar -xzf "$TMP/efm.tgz" -C "$OPT/efm-$EFM_VERSION" --strip-components=1
    commit_dir efm "$EFM_VERSION"
  fi
  if [ -e "$OPT/efm" ]; then link "$OPT/efm/efm-langserver" efm-langserver; fi
  # 空の config.yaml があると efm が EOF エラーで起動しない（以前 Mason が作成した事例）
  local y="$CONF/efm-langserver/config.yaml"
  if [ -e "$y" ] && [ ! -s "$y" ]; then mv "$y" "$y.empty.bak"; warn "空の $y を退避しました（efm の起動失敗の原因になるため）"; fi
  if [ -e "$HOME/.textlintrc.json" ]; then
    ok ".textlintrc.json は既存のものを使用"
  else
    cp "$HERE/textlintrc.json" "$HOME/.textlintrc.json"
  fi
  ok "marksman / efm-langserver"
}

do_node() {
  load_nvm
  if [ "$(nvm_run nvm version "$NODE_VERSION" || true)" = "N/A" ]; then nvm_run nvm install "$NODE_VERSION"; fi
  if [ "$(nvm_run nvm version default || true)" = "N/A" ]; then nvm_run nvm alias default "$NODE_VERSION" >/dev/null; fi
  nvm_run nvm use default >/dev/null
  if [ "$(node -v)" != "v$NODE_VERSION" ]; then
    warn "nvm の既定は $(node -v)、versions.env は v$NODE_VERSION です（揃えるなら nvm alias default $NODE_VERSION）"
  fi
  local root pkgs=()
  root="$(npm root -g)"
  [ -d "$root/textlint" ] || pkgs+=("textlint@$TEXTLINT_VERSION")
  [ -d "$root/textlint-plugin-asciidoctor" ] || pkgs+=("textlint-plugin-asciidoctor@$TEXTLINT_ASCIIDOCTOR_VERSION")
  [ -d "$root/textlint-rule-preset-ja-technical-writing" ] || pkgs+=("textlint-rule-preset-ja-technical-writing@$TEXTLINT_JA_VERSION")
  [ -d "$root/bash-language-server" ] || pkgs+=("bash-language-server@$BASHLS_VERSION")
  if claude_enabled && [ ! -d "$root/pyright" ]; then pkgs+=(pyright); fi # Claude Code の Python プラグインが使う
  if [ ${#pkgs[@]} -gt 0 ]; then npm install -g --loglevel=error --no-fund --no-audit "${pkgs[@]}"; fi
  ok "node $(node -v) / textlint $(textlint --version) / bash-language-server $(bash-language-server --version)"
}

do_python() {
  load_pyenv
  local py ver
  py="$(pyenv root)/versions/$PYTHON_VERSION/bin/python"
  if ! python_ready; then
    echo "  Python $PYTHON_VERSION をビルド中（数分かかります）"
    pyenv install "$PYTHON_VERSION"
  fi
  if [ "$(pyenv global)" = system ]; then pyenv global "$PYTHON_VERSION"; fi
  if ! "$py" -c 'import pynvim' 2>/dev/null; then "$py" -m pip install -q --disable-pip-version-check pynvim; fi
  # 言語サーバーは専用の venv に入れ、プロジェクトの Python とは分ける
  if [ "$(basedpyright --version 2>/dev/null | sed -n '1s/^basedpyright //p')" != "$BASEDPYRIGHT_VERSION" ] \
    || [ "$(ruff --version 2>/dev/null)" != "ruff $RUFF_VERSION" ]; then
    ver="$BASEDPYRIGHT_VERSION-$RUFF_VERSION-py$PYTHON_VERSION"
    if ! done_already pytools "$ver"; then
      fresh_dir pytools "$ver"
      "$py" -m venv "$OPT/pytools-$ver"
      "$OPT/pytools-$ver/bin/pip" install -q --disable-pip-version-check "basedpyright==$BASEDPYRIGHT_VERSION" "ruff==$RUFF_VERSION"
      commit_dir pytools "$ver"
    fi
    link "$OPT/pytools/bin/basedpyright" basedpyright
    link "$OPT/pytools/bin/basedpyright-langserver" basedpyright-langserver
    link "$OPT/pytools/bin/ruff" ruff
  fi
  ok "Python $PYTHON_VERSION / $(basedpyright --version | head -1) / $(ruff --version)"
}

do_rust() {
  if ! have rustup; then
    fetch https://sh.rustup.rs "$TMP/rustup.sh"
    sh "$TMP/rustup.sh" -y --no-modify-path --profile default >/dev/null
    if ! grep -q "cargo/" "$HOME/.bashrc" 2>/dev/null; then warn "Rust を新規導入しました。~/.bashrc に  . \"\$HOME/.cargo/env\"  を追加してください"; fi
  fi
  rustup component add rust-analyzer rust-src clippy rustfmt >/dev/null 2>&1
  ok "$(rust-analyzer --version)"
}

do_ruby() {
  load_rbenv
  local root v bin
  root="$(rbenv root)"
  if ! ruby_ready; then
    echo "  Ruby $RUBY_VERSION をビルド中（数分かかります）"
    rbenv install "$RUBY_VERSION"
  fi
  if [ "$(rbenv global)" = system ]; then rbenv global "$RUBY_VERSION"; fi
  # gem は Ruby の版ごとに入る。どのプロジェクトでも動くよう、導入済みの全ての版に入れる
  while read -r v; do
    bin="$root/versions/$v/bin"
    if ! "$bin/ruby" -e 'exit(RUBY_VERSION >= "3.0" ? 0 : 1)' 2>/dev/null; then
      warn "Ruby $v は対象外（ruby-lsp には 3.0 以上が必要）"
      continue
    fi
    if ! "$bin/gem" list -i '^ruby-lsp$' -v "$RUBY_LSP_VERSION" >/dev/null 2>&1; then
      "$bin/gem" install --silent --no-document ruby-lsp -v "$RUBY_LSP_VERSION" || { warn "Ruby $v に ruby-lsp を導入できませんでした"; continue; }
    fi
    ok "Ruby $v / ruby-lsp $RUBY_LSP_VERSION"
  done < <(rbenv versions --bare)
  bin="$root/versions/$RUBY_VERSION/bin"
  if ! "$bin/gem" list -i '^neovim$' >/dev/null 2>&1; then "$bin/gem" install --silent --no-document neovim; fi
  rbenv rehash
}

do_claude() {
  if ! claude_enabled; then ok "Claude は停止中のため飛ばします（NVIM_CLAUDE=off）"; return 0; fi
  if ! have claude; then
    fetch https://claude.ai/install.sh "$TMP/claude.sh"
    bash "$TMP/claude.sh" >/dev/null
  fi
  ok "Claude Code $(claude --version)"
  # Claude Code にも同じ LSP を使わせる（編集直後の型エラー検知・シンボル検索）
  local market=claude-plugins-official p installed
  if [[ "$(claude plugin marketplace list 2>/dev/null || true)" != *"$market"* ]]; then
    claude plugin marketplace add "anthropics/$market" >/dev/null 2>&1 || { warn "Claude Code のプラグイン一覧を取得できません"; return 0; }
  fi
  installed="$(claude plugin list 2>/dev/null || true)"
  for p in clangd-lsp pyright-lsp rust-analyzer-lsp ruby-lsp lua-lsp; do
    if ! grep -q "$p@$market" <<<"$installed"; then
      claude plugin install "$p@$market" >/dev/null 2>&1 || warn "Claude Code プラグイン $p を導入できませんでした"
    fi
  done
  # bash は公式のプラグインが無いため、このリポジトリに置いたもの（setup/claude-plugins）を登録する
  local own=nvim-devenv
  if [[ "$(claude plugin marketplace list 2>/dev/null || true)" != *"$own"* ]]; then
    claude plugin marketplace add "$HERE/claude-plugins" >/dev/null 2>&1 || warn "$HERE/claude-plugins を Claude Code に登録できませんでした"
  fi
  if ! grep -q "bash-lsp@$own" <<<"$installed"; then
    claude plugin install "bash-lsp@$own" >/dev/null 2>&1 || warn "Claude Code プラグイン bash-lsp を導入できませんでした"
  fi
  ok "Claude Code 用 LSP プラグイン（C/C++, Python, Rust, Ruby, Lua, bash）"
}

# WSL2 では Windows 側の copilot も PATH に見えるため、Linux 側のものだけを数える
have_copilot() { [[ "$(command -v copilot || true)" == /* && "$(command -v copilot)" != /mnt/* ]]; }
# Copilot の接続先。会社の GitHub（<会社名>.ghe.com）を使うときは COPILOT_GH_HOST で指定する
copilot_host() {
  local h="${COPILOT_GH_HOST:-${GH_HOST:-}}"
  h="${h,,}"; h="${h#http*://}"; h="${h%/}"
  if [[ "$h" =~ ^[a-z0-9-]+\.ghe\.com$ ]]; then echo "$h"; else echo github.com; fi
}
# 補完とチャットのサインイン（:Copilot auth）が済んでいるか
copilot_signed_in() {
  local d="$CONF/github-copilot" h
  h="$(copilot_host)"
  if [ "$h" = github.com ] && { [ -s "$d/apps.json" ] || [ -s "$d/hosts.json" ]; }; then return 0; fi
  [ -s "$d/auth.db" ] && [ "$(sqlite3 "$d/auth.db" "SELECT count(*) FROM oauth_tokens WHERE auth_authority = '$h'" 2>/dev/null || echo 0)" -gt 0 ]
}

do_copilot() {
  if ! copilot_enabled; then ok "GitHub Copilot は停止中のため飛ばします（NVIM_COPILOT=off）"; return 0; fi
  load_nvm || die "Copilot CLI の導入には nvm の Node.js が必要です（先に --only node）"
  nvm_run nvm use default >/dev/null
  # 版は固定しない（Copilot CLI は自動で更新される）
  if ! have_copilot; then npm install -g --loglevel=error --no-fund --no-audit @github/copilot; hash -r; fi
  ok "$(copilot --version | head -1)"
  # Copilot CLI にも同じ言語サーバーを使わせる。既にある設定は変えず、足りないものだけ加える
  local dst="${COPILOT_HOME:-$HOME/.copilot}/lsp-config.json" added
  added="$(node - "$HERE/copilot-lsp.json" "$dst" <<'JS'
const fs = require("fs"), path = require("path");
const [src, dst] = process.argv.slice(2);
const want = JSON.parse(fs.readFileSync(src, "utf8")).lspServers;
const conf = fs.existsSync(dst) ? JSON.parse(fs.readFileSync(dst, "utf8")) : {};
conf.lspServers = conf.lspServers || {};
const used = new Set(Object.values(conf.lspServers).flatMap((s) => Object.keys(s.fileExtensions || {})));
const added = Object.keys(want).filter(
  (n) => !conf.lspServers[n] && !Object.keys(want[n].fileExtensions).some((e) => used.has(e)));
for (const n of added) conf.lspServers[n] = want[n];
if (added.length) {
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.writeFileSync(dst, JSON.stringify(conf, null, 2) + "\n");
}
process.stdout.write(added.join(", "));
JS
)" || { warn "$dst を読めないため、言語サーバーを登録できませんでした"; return 0; }
  ok "Copilot CLI 用の言語サーバー（${added:-登録済み}）"
}

do_config() {
  local dst="$CONF/nvim"
  if [ "$(readlink -f "$dst" 2>/dev/null || true)" = "$(readlink -f "$REPO")" ]; then
    ok "$dst"
  elif [ ! -e "$dst" ]; then
    mkdir -p "$CONF" && ln -s "$REPO" "$dst"
    ok "$dst → $REPO"
  else
    warn "$dst には別の設定があります。このリポジトリを使うには $dst に置いてください"
  fi
  if [ ! -e "$HOME/.tmux.conf" ] && [ ! -e "$CONF/tmux/tmux.conf" ]; then
    cp "$HERE/tmux.conf" "$HOME/.tmux.conf"
    ok "tmux.conf を配置"
  else
    ok "tmux の設定は既存のものを使用（推奨項目は setup/tmux.conf）"
  fi
}

do_plugins() {
  local log="$TMP/lazy.log" n
  export XDG_CONFIG_HOME NVIM_APPNAME
  XDG_CONFIG_HOME="$(dirname "$REPO")" NVIM_APPNAME="$(basename "$REPO")"
  nvim --headless "+Lazy! restore" +qa >"$log" 2>&1 || true
  # 結果は標準エラーと混ざるため、印を付けて取り出す
  n="$(nvim --headless '+lua local n=0; for _,p in ipairs(require("lazy").plugins()) do if not p._.installed then n=n+1 end end; io.stdout:write("MISSING="..n.."\n")' +qa 2>/dev/null | grep -o 'MISSING=[0-9]*' || true)"
  if [ "$n" != "MISSING=0" ]; then tail -20 "$log"; die "プラグインの取得に失敗しました（${n:-起動エラー}）"; fi
  ok "プラグイン（版は lazy-lock.json のとおり）"
  if ! copilot_enabled; then return 0; fi
  # Copilot の言語サーバーを先に取得しておく（初回の補完を待たせず、社内プロキシの問題にもここで気づける）
  n="$(timeout 300 nvim --headless '+lua require("lazy").load({ plugins = { "copilot.lua" } }); local e, done; require("copilot.lsp.installer").ensure("binary", function(err) e, done = err, true end); vim.wait(280000, function() return done end, 100); io.stdout:write("LS=" .. ((done and not e) and "ok" or "ng:" .. tostring(e)) .. "\n")' +qa 2>/dev/null | grep -o 'LS=.*' || true)"
  if [ "$n" = "LS=ok" ]; then ok "Copilot の言語サーバー"; else warn "Copilot の言語サーバーを取得できませんでした（${n:-応答なし}）。https_proxy の設定を確認してください"; fi
  copilot_signed_in || warn "Copilot（$(copilot_host)）にサインインしていません。nvim で :Copilot auth を実行してください（Copilot CLI は別に copilot login）"
}

do_check() {
  load_nvm && { nvm_run nvm use default >/dev/null || true; } || true
  load_rbenv || true
  load_pyenv || true
  step "導入状況（$(is_wsl && echo WSL2 || echo Ubuntu)）"
  local c path
  for c in nvim ctags clangd lua-language-server bash-language-server shellcheck shfmt marksman efm-langserver textlint basedpyright-langserver ruff rust-analyzer ruby-lsp rg node tmux bear sqlite3; do
    if path="$(command -v "$c")"; then ok "$(printf '%-26s %s' "$c" "$path")"; else warn "$(printf '%-26s 見つかりません' "$c")"; fi
  done
  local got
  for c in "nvim:$NVIM_VERSION:$(nvim --version 2>/dev/null | sed -n '1s/^NVIM v//p')" \
    "node (nvm):$NODE_VERSION:$(node -v 2>/dev/null | tr -d v)" \
    "ruby (rbenv):$RUBY_VERSION:$(rbenv global 2>/dev/null | head -1)" \
    "python (pyenv):$PYTHON_VERSION:$(pyenv global 2>/dev/null | head -1)"; do
    IFS=: read -r c path got <<<"$c"
    if [ "$got" = "$path" ]; then ok "$c $got"; else warn "$c は ${got:-なし}、versions.env は $path"; fi
  done
  if ! claude_enabled; then ok "Claude は停止中（NVIM_CLAUDE=off）"
  else
    if have claude; then ok "$(printf '%-26s %s' claude "$(command -v claude)")"; else warn "claude（Claude Code）が見つかりません"; fi
    if [ -n "${ANTHROPIC_API_KEY:-}" ]; then ok "ANTHROPIC_API_KEY は設定済み（補完・チャット）"; else warn "ANTHROPIC_API_KEY がありません（Claude の補完・チャットに必要。Claude Code だけなら不要）"; fi
  fi
  if ! copilot_enabled; then ok "GitHub Copilot は停止中（NVIM_COPILOT=off）"
  else
    if have_copilot; then ok "$(printf '%-26s %s' copilot "$(command -v copilot)")"; else warn "copilot（Copilot CLI）が見つかりません。Copilot のエージェントは CodeCompanion の内蔵ツールで動きます"; fi
    if copilot_signed_in; then ok "Copilot（$(copilot_host)）にサインイン済み（補完・チャット）"; else warn "Copilot（$(copilot_host)）にサインインしていません。nvim で :Copilot auth を実行してください"; fi
  fi
  if is_wsl && ! have win32yank.exe; then warn "win32yank.exe が見つかりません（Windows とのクリップボード共有に必要）"; fi
  if have ctags && [[ "$(ctags --version)" != *Universal* ]]; then warn "ctags が Universal Ctags ではありません"; fi
  case "$REPO" in /mnt/*) warn "リポジトリが Windows 側（$REPO）にあります。~/ 以下に置くと大幅に速くなります" ;; esac
}

mkdir -p "$BIN" "$OPT"
# 以前の版のこのスクリプトが作ったリンクのうち、使わなくなったものを消す
for old in nvim ruby-lsp; do
  if [ -L "$BIN/$old" ] && [[ "$(readlink "$BIN/$old")" == "$OPT"/* ]]; then rm "$BIN/$old"; fi
done
steps=("${ALL_STEPS[@]}")
case "${1:-}" in
  "") ;;
  --only) IFS=, read -ra steps <<<"${2:?手順名を指定してください}" ;;
  --skip)
    steps=()
    for s in "${ALL_STEPS[@]}"; do [[ ",${2:?手順名を指定してください}," == *",$s,"* ]] || steps+=("$s"); done ;;
  --check) do_check; exit 0 ;;
  *) sed -n '2,9p' "${BASH_SOURCE[0]}"; exit 1 ;;
esac

check_managers
for s in "${steps[@]}"; do
  declare -F "do_$s" >/dev/null || die "不明な手順: $s（使えるもの: ${ALL_STEPS[*]}）"
  step "$s"
  "do_$s"
done

step "完了"
case ":$PATH_ORIG:" in *":$BIN:"*) ;; *) warn "PATH に $BIN がありません。新しい端末を開くか、~/.bashrc に  export PATH=\"\$HOME/.local/bin:\$PATH\"  を追加してください" ;; esac
if [ ${#WARNINGS[@]} -gt 0 ]; then
  echo "  確認してください:"
  printf '   - %s\n' "${WARNINGS[@]}"
fi
echo "  動作確認: test/run.sh    導入状況: setup/install.sh --check"
