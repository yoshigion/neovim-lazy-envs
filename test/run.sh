#!/usr/bin/env bash
# 5言語＋文書のジャンプ・診断・補完と、Claude・GitHub Copilot の設定が実際に動くかを、サンプルプロジェクトで確認する。
#   test/run.sh          全部
#   test/run.sh cpp rs   指定したものだけ
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/devenv-test.XXXX")"
trap 'rm -rf "$WORK"' EXIT
export PATH="/opt/neovim/nvim-linux-x86_64/bin:$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

cp -R "$HERE/fixtures/." "$WORK/"
# ビルド情報を使うのは C++ のサンプルを開くテストだけ。-S と -B は CMake 3.13 より前では使えない
case " ${*:-all} " in
  *" all "* | *" cpp "* | *" complete "*)
    mkdir "$WORK/cpp/build"
    (cd "$WORK/cpp/build" && cmake .. >/dev/null)
    ;;
esac
cp "$HERE/../setup/textlintrc.json" "$WORK/doc/.textlintrc.json"
for d in "$WORK"/*/; do
  git -C "$d" init -q
  printf 'build/\ntarget/\n.ruby-lsp/\n' >"$d/.gitignore"
  git -C "$d" add -A
done
# このリポジトリを設定として起動する（~/.config/nvim 以外に置いた場合も動く）
REPO="$(dirname "$HERE")"
export XDG_CONFIG_HOME NVIM_APPNAME
XDG_CONFIG_HOME="$(dirname "$REPO")" NVIM_APPNAME="$(basename "$REPO")"
WORK="$WORK" ONLY="$*" nvim --headless -c "luafile $HERE/run.lua" 2>&1
