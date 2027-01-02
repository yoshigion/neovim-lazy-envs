# 開発環境のセットアップと使い方

C/C++・Python・Rust・Ruby・Lua・bash スクリプトの開発とコードリーディング、AsciiDoc・Markdown の文書作成、Claude / Claude Code と GitHub Copilot の利用を、WSL2 と Ubuntu PC で同じ設定にするための手順です。

## 前提

| 対象 | 管理方法 |
|---|---|
| Neovim | `/opt/neovim/` に tarball を展開（`/opt/neovim/nvim-linux-x86_64`） |
| Ruby / Node.js / Python | rbenv / nvm / pyenv |
| Rust | rustup（無ければ `install.sh` が導入） |

使う版は `setup/versions.env` に書いてあります。`install.sh` は、足りない版だけを rbenv・nvm・pyenv で導入します。既定の版（global / default）は、未設定のときだけ設定し、設定済みなら変更しません。

## 導入

先に、次の「Claude と GitHub Copilot の On/Off」で、その PC で使わないほうを off にします。

```bash
cd ~/.config/nvim
setup/install.sh          # apt と /opt/neovim の更新では sudo を使う
test/run.sh               # 6言語のジャンプ・補完、文書の校正、Claude と Copilot の設定を自動で確認
```

`install.sh` は何度実行しても安全です。一部だけ実行するときは `setup/install.sh --only clangd,ctags` のように指定します。

### Claude と GitHub Copilot の On/Off

使うものは PC ごとに、`~/.bashrc` の環境変数で決めます。off にしたほうは、補完・チャット・エージェントのどれも読み込まず、チャットの接続先の一覧にも出しません。どちらの変数も無ければ、両方を使います。

| 使うもの | `~/.bashrc` に書く行 |
|---|---|
| Claude だけ | `export NVIM_COPILOT=off` |
| GitHub Copilot だけ（オフィスなど） | `export NVIM_CLAUDE=off` |
| 両方 | なし |
| どちらも使わない | 上の2行 |

書いた後は、端末を開き直します。1回だけ切り替えるなら、`NVIM_CLAUDE=off nvim` のように起動します。

`setup/install.sh` と `test/run.sh` も、同じ変数に従います。off のほうの Claude Code や Copilot CLI、プラグインは、新しく導入しません。導入済みのものとサインイン情報は消さないため、アカウントが使えない間だけ止めることもできます。

on に戻すには、行を消して端末を開き直します。off のまま導入した PC では、続けて `setup/install.sh` を実行し、足りないものを導入します。

この変数で変わるのは Neovim と、この2つのスクリプトの動作だけです。端末で `claude` や `copilot` を直接起動することは止めません。

### Claude の準備

| 対象 | 操作 |
|---|---|
| 補完・チャット・インライン編集 | `~/.bashrc` に `export ANTHROPIC_API_KEY=<API キー>` と書く（API の従量課金） |
| Claude Code | 端末で `claude` を起動し、画面の案内に従ってログインする |

### Copilot へのサインイン

会社の GitHub が `<会社名>.ghe.com` の場合は、先に接続先を `~/.bashrc` に書き、端末を開き直します。github.com のアカウントで使う場合は、何も設定しません。

```bash
export COPILOT_GH_HOST=<会社名>.ghe.com
```

補完、チャット、エージェントのすべてがこの設定に従います。このリポジトリは公開されているため、会社名は設定ファイルに書かず、環境変数で渡します。

サインインは、端末ごとに1回ずつ、2か所で行います。どちらも、画面の案内に従ってブラウザーで承認します。

| 対象 | 操作 |
|---|---|
| 補完・チャット・インライン編集 | nvim で `:Copilot auth` |
| エージェント（Copilot CLI） | 端末で `copilot login`。ブラウザーが開かないときは `copilot login --device-code` |

WSL2 には認証情報の保管庫が無いことが多く、`copilot login` が「平文のファイルに保存してよいか」を確認してきます。保存先は `~/.copilot/` です。

サインインの後で `test/run.sh ai` を実行すると、接続先と、補完の候補が実際に返るか、チャットの認証が通るかを確認できます。

### 社内ネットワークで使う場合

プロキシを経由する環境では、`~/.bashrc` に次を設定してから `install.sh` を実行します。Neovim のプラグイン、Copilot の言語サーバー、Copilot CLI は、いずれもこの設定に従います。

```bash
export https_proxy=http://<プロキシ>:<ポート> HTTPS_PROXY=http://<プロキシ>:<ポート>
export no_proxy=localhost,127.0.0.1 NO_PROXY=localhost,127.0.0.1
```

`apt` のプロキシは、`/etc/apt/apt.conf.d/` で別に設定します。

プロキシが HTTPS の中身を検査する環境では、会社の認証局の証明書も必要です。

```bash
sudo cp <会社の証明書>.crt /usr/local/share/ca-certificates/ && sudo update-ca-certificates
export NODE_EXTRA_CA_CERTS=/etc/ssl/certs/ca-certificates.crt   # ~/.bashrc にも追加する
```

Copilot の通信先は、GitHub の [Copilot allowlist reference](https://docs.github.com/en/copilot/reference/copilot-allowlist-reference) にまとまっています。`<会社名>.ghe.com` を使う場合は、`<会社名>.ghe.com` と `*.<会社名>.ghe.com` への通信が必要です。このほか、導入時は `github.com`、`registry.npmjs.org`、`pypi.org`、`rubygems.org`、`static.rust-lang.org` などからダウンロードします。

社内のプロキシのアドレスなども、commit せずに `~/.bashrc` に書いてください。

### 2台目（Ubuntu PC）

rbenv・nvm・pyenv が入っていなければ、先に導入します。

```bash
# nvm / rbenv / pyenv
curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.42.0/install.sh | bash
git clone https://github.com/rbenv/rbenv.git ~/.rbenv
git clone https://github.com/rbenv/ruby-build.git ~/.rbenv/plugins/ruby-build
git clone https://github.com/pyenv/pyenv.git ~/.pyenv

cat >> ~/.bashrc <<'RC'
export PATH="/opt/neovim/nvim-linux-x86_64/bin:$HOME/.local/bin:$HOME/.rbenv/bin:$HOME/.pyenv/bin:$PATH"
eval "$(rbenv init - bash)"
eval "$(pyenv init - bash)"
[ -f ~/.cargo/env ] && . ~/.cargo/env
RC
```

端末を開き直してから、次を実行します。Ruby と Python のビルドがあるため、初回は10分以上かかることがあります。

```bash
git clone <このリポジトリのURL> ~/.config/nvim
cd ~/.config/nvim && setup/install.sh && test/run.sh
```

### 2台の版を揃えて更新する

プラグインの版は `lazy-lock.json`、ツールの版は `setup/versions.env` で固定しています。

1. 一方で `:Lazy update` または `versions.env` の書き換えと `setup/install.sh` を実行し、`test/run.sh` で確認して commit する。
2. もう一方で `git pull && setup/install.sh` を実行する。

Neovim は、`versions.env` の版のほうが新しいときだけ入れ替えます。前の版は `/opt/neovim/nvim-linux-x86_64.v<版>` に残します。

## 定義ジャンプ

`gd` と `<C-]>` は、次の順に答えを探します。どこで見つけたかは画面下に表示されます。

| 段 | 仕組み | 担当する場面 |
|---|---|---|
| 1 | LSP | 型とスコープを解析した正確なジャンプ |
| 2 | ctags | LSP が答えられないとき。タグは自動生成し、`~/.cache/nvim/tags` に置く |
| 3 | ripgrep | どちらにも無いとき。プロジェクト全体を単語検索する |

C/C++ では、ビルド情報が無いと clangd はヘッダの宣言までしか案内できません。その場合は ctags が知っている実装（.c / .cpp）を優先します。

| キー | 動作 |
|---|---|
| `gd` / `<C-]>` | 定義へ。定義の上で押すと、使われている場所の一覧 |
| `<C-t>` / `<C-o>` | 元の場所へ戻る |
| `<leader>p` | 定義をその場で覗く（`q` で閉じる） |
| `grr` / `gri` / `grt` | 参照の一覧 / 実装へ / 型の定義へ |
| `grc` / `gro` | 呼び出し元 / 呼び出し先 |
| `grh` | 派生クラスの一覧 |
| `gO` / `<leader>fs` | ファイル内のシンボル / プロジェクト全体のシンボル |
| `<leader>h` | ヘッダ ⇔ ソース（C/C++） |
| `<leader>i` | `:JumpInfo`。ジャンプできない原因の診断 |
| `<leader>=` / `<leader>ca` / `grn` | 整形 / コードアクション / 名前の変更 |

### C/C++ のビルド情報を用意する

参照の一覧、呼び出し階層、マクロの解釈を正確にするには、`compile_commands.json` が必要です。

```bash
# CMake の場合
(mkdir -p build && cd build && cmake .. -DCMAKE_EXPORT_COMPILE_COMMANDS=ON)
# Make の場合（make clean の後に実行する）
bear -- make
```

`/opt` 以下のクロスコンパイラ（`arm-none-eabi-gcc` など）は、include パスの問い合わせ先として登録済みです。別の場所にある場合は `lsp/clangd.lua` の `--query-driver` に追加します。

#### Buildroot でビルドする TF-A の場合

`qemu_aarch64_sbsa_defconfig` に `BR2_TARGET_ARM_TRUSTED_FIRMWARE_BL31=y` を加えた構成で、BL31 を中心に読むための手順です。フォルダ名の `v2.12` は、Buildroot でビルドする TF-A の版に合わせます。

まず、ツールチェーンなどの依存パッケージを通常どおりビルドし、TF-A 本体のビルドだけを `bear` で記録します。最初から `bear -- make` を実行すると、TF-A 以外のビルドも記録され、途中のファイルが数百 MB を超えることがあります。

```bash
cd <Buildroot のフォルダ>
make arm-trusted-firmware-configure     # 依存パッケージのビルドと TF-A の展開（初回は時間がかかる）
bear --output output/build/arm-trusted-firmware-v2.12/compile_commands.json -- make arm-trusted-firmware-build
```

TF-A をビルド済みのときや、設定を変えて作り直すときは、先に `make arm-trusted-firmware-dirclean` を実行します。`bear` は、実際にコンパイルしたファイルしか記録しないためです。このコマンドは TF-A のフォルダごと削除するので、その中で編集した内容も消えます。

次に、BL31 の設定が先頭に来るように並べ替えます。BL1・BL2・BL31 で共用するファイルは設定ごとに記録され、clangd はそのうち先頭のものを使います。並べ替えないと、共用のファイルが BL1 などの設定で解析されることがあります。

```bash
cd output/build/arm-trusted-firmware-v2.12
python3 - <<'EOF'
import json
p = "compile_commands.json"
d = json.load(open(p))
d.sort(key=lambda e: "-DIMAGE_BL31" not in e["arguments"])
json.dump(d, open(p, "w"), indent=1)
EOF
```

最後に、TF-A のフォルダで Neovim を起動します。`:JumpInfo` の「ビルド情報」が `○` なら準備は完了です。

```bash
nvim bl31/bl31_main.c
```

Buildroot のフォルダで起動すると、`output/` が `.gitignore` の対象なので、`<leader>fg` と `<leader>fw` で TF-A のファイルが見つかりません。

アセンブラ（`.S`）で書かれた関数は、`gd` ではヘッダの宣言までしか移動できません。関数名の上で `<leader>fw` を押すか、`<leader>fg` の入力欄に関数名を入れて、`func 関数名` の行を探します。`<leader>fw` で機種ごとの同名の関数が並ぶときは、続けて `qemu` と入力して絞り込みます。たとえば `plat_my_core_pos` の定義は、`plat/qemu/common/aarch64/plat_helpers.S` にあります。

### bash スクリプト

補完、ジャンプ、参照の一覧、名前の変更は bash-language-server、診断は ShellCheck、整形は shfmt が受け持ちます。対象は `.sh` と `.bash` のほか、1行目が `#!/usr/bin/env bash` や `#!/bin/sh` のファイルです。

bash-language-server は、`source` で読み込んだファイルの関数と変数を、補完とジャンプの対象にします。`source "$HERE/lib/util.sh"` のように、先頭だけが変数のパスも読み取ります。それ以外の書き方で読み込み先が分からないときは、直前の行で教えます。

```bash
# shellcheck source=lib/util.sh
source "$(find_lib util)"
```

ループなどで動的に読み込む関数には、ctags でジャンプします。

ShellCheck の指摘のうち `SC2086` などは、`<leader>ca` で修正できます。意図した書き方なら、直前の行に `# shellcheck disable=SC2086` と書くと、指摘が消えます。プロジェクト全体の設定は `.shellcheckrc` に書きます。

`<leader>=` の字下げは空白4つです（`ftplugin/sh.lua`）。プロジェクトに `.editorconfig` があれば、その字下げに従います。整形の対象はファイル全体だけで、選択範囲だけの整形はできません。

## 検索

`<leader>ff` ファイル、`fg` 全文、`fw` カーソル下の単語、`fb` 開いているファイル、`fr` 直前の検索の再表示、`fk` キー割り当て。

## AsciiDoc・Markdown

- `gd`: `include::`、`image::`、`xref:`、`<<id>>`、Markdown のリンクの参照先へ移動します。
- `<leader>ap`: AsciiDoc はブラウザでプレビュー、Markdown は画面内の装飾表示を切り替えます。
- 保存すると textlint が日本語を校正します。`~/.textlintrc.json` が無い場合だけ、`setup/textlintrc.json` をコピーします。

## AI（`<leader>a`）

キーは Claude と GitHub Copilot で共通です。Claude を使う PC では Claude が、`NVIM_CLAUDE=off` の PC では Copilot が受け持ちます。

| キー | Claude を使うとき | Copilot だけのとき |
|---|---|---|
| `<leader>aa` / `at` / `ai` / `as` | CodeCompanion（Claude）: 新しいチャット / 直前の画面の開閉 / インライン編集 / 選択範囲をチャットへ | 同じ操作を Copilot で行う |
| `<leader>ac` / `af` | Claude Code: 開閉 / フォーカス | Copilot のエージェント: 開閉 / フォーカス |
| `<leader>av`（選択中） / `ab` | Claude Code: 選択範囲を渡す / このファイルを渡す（NvimTree では `av` でファイルを渡す） | Copilot のエージェントに、同じ操作で渡す |
| `<leader>ay` / `an` | 変更案を採用 / 却下（Claude Code とインライン編集で共通） | 変更案を採用 / 却下（エージェントとインライン編集で共通） |
| `<leader>aC` / `ar` | Claude Code: 直前の会話を継続 / 過去の会話を選ぶ | Copilot のエージェント: 直前の会話を継続 / 過去の会話を選ぶ |
| `<C-j>`（挿入モード） | Claude の補完を呼び出す | 補完の候補（薄い文字）を採用。出ていなければ呼び出す |

次のキーは、Copilot を使う PC だけで働きます。

| キー | 動作 |
|---|---|
| `<C-l>` / `<M-]>` / `<M-[>` / `<C-]>`（挿入モード） | Copilot の候補を1行だけ採用 / 次の候補 / 前の候補 / 消す |
| `<leader>ad` | Copilot のエージェントが行った変更をまとめて確認。`ga` で採用、`gr` で元に戻す |
| `<leader>al` | Copilot CLI を端末の画面のまま開閉 |

両方を使うときは、上の「Claude を使うとき」のキーに、Copilot だけのキーと自動で出る Copilot の補完が加わります。`<C-j>` は、Copilot の候補が出ていればそれを採用し、出ていなければ Claude の補完を呼び出します。チャットは、画面で `ga` を押すと Copilot に切り替えられます。

### Claude Code

変更案は左右の差分で表示されます。右側をその場で手直ししてから `<leader>ay` で採用すると、手直しした内容が保存されます。

Claude Code の画面から編集画面へ戻るには、`<Esc>` を素早く2回押してから `<C-w>h` を押します。

tmux の別ペインで動かす場合は、同じプロジェクトで `claude` を起動し、`/ide` を実行すると Neovim に接続されます。複数の作業を並行して任せるときは、作業ごとに git worktree を分けます。

```bash
claude -w parser-fix --tmux   # 専用の worktree と tmux セッションを作って開始
claude agents                 # バックグラウンドの作業を一覧
```

MCP サーバーは Claude Code に直接登録します。

```bash
claude mcp add --scope user <名前> -- <起動コマンド> <引数>
claude mcp list
```

`install.sh` は、Claude Code にも同じ言語サーバーをプラグインとして登録します。編集直後の型エラーの検知と、シンボル単位の検索に使われます。bash には公式のプラグインが無いため、`setup/claude-plugins` に置いたものを登録します。不要なら `setup/install.sh --skip claude` で飛ばせます。

### GitHub Copilot

補完の候補は、入力の手を止めると自動で出ます。補完メニューが開いている間は隠れるので、見たいときは `<C-j>`（Claude と両方を使うときは、メニューを閉じる `<C-e>`）を押します。`.env` や秘密鍵のファイルでは、補完は動きません。

Copilot のエージェントの画面では、挿入モードで依頼を書いて `<C-s>` で送ります。変更案は差分の画面で開き、採用するまでファイルは変わりません。差分の画面では手直しできないため、採用してから直すか、却下して依頼し直します。編集画面から `<leader>ay` を押したときは、先にエージェントの画面へ移るので、確認してもう一度押します。

チャットやエージェントの画面では、`ga` でモデルを、`gty` で承認の方法を変えられます。

`<leader>al` の画面から編集画面へ戻るには、`<C-\><C-n>` を押してから `<C-w>h` を押します。この画面での変更案は、Copilot CLI の中で確認して承認します。

複数の作業を並行して任せるときは、tmux の別ペインで `copilot` を起動し、`/new worktree` を実行します。作業ごとに git worktree が分かれます。

MCP サーバーは Copilot CLI に直接登録します。

```bash
copilot mcp add <名前> -- <起動コマンド> <引数>
copilot mcp list
```

`install.sh` は、Neovim と同じ言語サーバーを Copilot CLI にも登録します（`~/.copilot/lsp-config.json`）。登録の状態は、Copilot CLI の中で `/lsp` を実行すると確認できます。

#### Copilot のモデル

使えるモデルは、組織の設定で決まります。Copilot のモデルには、OpenAI のほかに Anthropic の Claude なども含まれます。社内の規程で使えるモデルが限られている場合は、次のように固定してください。

| 対象 | 既定 | 固定する方法 |
|---|---|---|
| チャット・インライン編集 | auto（自動で選択） | `lua/plugins/codecompanion.lua` で `adapter = { name = adapter, model = "<モデル名>" }` と書く |
| エージェント（Copilot CLI） | Copilot CLI の設定 | `~/.bashrc` に `export COPILOT_MODEL=<モデル名>` と書く |

モデル名は、チャットの画面で `ga` を押すか、Copilot CLI の中で `/model` を実行すると確認できます。

#### Copilot の料金

補完は、有料プランでは回数の制限がなく、AI クレジットを消費しません。チャット、インライン編集、エージェントは AI クレジットを消費します。

#### Copilot CLI を使えない場合

Copilot CLI は、組織の管理者が有効にしていないと使えません。その場合は `setup/install.sh --skip copilot` で導入してください。`copilot` コマンドが無いと、エージェントは CodeCompanion 内蔵のツールで動きます。`<leader>ac`・`af`・`av`・`ab`・`ay`・`an` の操作は同じです。`aC`・`ar`・`al` は使えません。

Copilot CLI を導入した後で、内蔵のツールに切り替えるには、`npm uninstall -g @github/copilot` を実行します。

## うまく動かないとき

| 症状 | 確認すること |
|---|---|
| ジャンプできない | `:JumpInfo`、`:checkhealth vim.lsp` |
| Ruby で LSP が動かない | `Gemfile` があって `Gemfile.lock` が無いと ruby-lsp は起動しない。`bundle install` を実行する |
| rbenv に Ruby の版を追加した | `setup/install.sh --only ruby`（gem は版ごとに入るため、全ての版に ruby-lsp を入れる） |
| nvm の既定の版を変えた | `setup/install.sh --only node,copilot`（textlint、bash-language-server、Copilot CLI を入れ直す。Claude Code は nvm と無関係なので不要） |
| Python のパッケージに飛べない | `:JumpInfo` の「Python」が、そのプロジェクトの環境か確認する。`.venv`、`.python-version` の順に使う |
| AI のキーで「停止中です」と出る | `echo "$NVIM_CLAUDE / $NVIM_COPILOT"`。`off` のほうは読み込まれない |
| Claude の補完が出ない、チャットがエラーになる | `ANTHROPIC_API_KEY` が設定されているか |
| Copilot の補完が出ない | `:Copilot status`。未サインインなら `:Copilot auth` |
| 「〜.ghe.com のサインイン情報がありません」と出る | `:Copilot auth` を実行する。`COPILOT_GH_HOST` を設定する前のサインインは github.com のものなので、使われない |
| 「does not appear to originate from GitHub」と出る | 社内のプロキシが応答を差し替えている可能性がある。管理者に、Copilot の通信先を検査の対象から外せるか相談する |
| CodeCompanion を更新したら、ghe.com でチャットだけ動かない | `lua/configs/copilot_host.lua` を確認する（CodeCompanion は ghe.com に対応していないため、このファイルで接続先を変えている） |
| チャットで「No token found」と出る | `:Copilot auth` を実行する。サインイン済みなら `sqlite3` の有無を確認する（サインイン情報の読み取りに使う） |
| エージェントが応答しない | 端末で `copilot` を起動してエラーを確認する。未サインインなら `copilot login`。組織で許可されていない場合は「Copilot CLI を使えない場合」を参照 |
| 導入漏れ・版のずれの確認 | `setup/install.sh --check` |
