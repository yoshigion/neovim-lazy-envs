# neovim-lazy-envs
Neovim Lazy setup environment files for myself with Claude / Claude Code and GitHub Copilot

  Reference
    claudecode.nvim:    https://github.com/coder/claudecode.nvim
    codecompanion.nvim: https://github.com/olimorris/codecompanion.nvim
    copilot.lua:        https://github.com/zbirenbaum/copilot.lua
    GitHub Copilot CLI: https://github.com/github/copilot-cli

  Turn off the one you do not use in ~/.bashrc
    export NVIM_CLAUDE=off
    export NVIM_COPILOT=off


* Setup and usage (Japanese): [setup/README.md](setup/README.md)

* Directory structure

.
├── LICENSE
├── README.md
├── after
│   └── ftplugin
│       ├── asciidoc.lua
│       └── markdown.lua
├── ftplugin
│   ├── json.lua
│   ├── lua.lua
│   ├── markdown.lua
│   ├── python.lua
│   ├── rust.lua
│   └── sh.lua
├── init.lua
├── lazy-lock.json
├── lsp
│   ├── basedpyright.lua
│   ├── bashls.lua
│   ├── clangd.lua
│   ├── efm.lua
│   ├── lua_ls.lua
│   ├── marksman.lua
│   ├── ruby_lsp.lua
│   └── ruff.lua
├── lua
│   ├── configs-setup.lua
│   ├── configs
│   │   ├── agent.lua
│   │   ├── ai_switch.lua
│   │   ├── asciidoc.lua
│   │   ├── autocmds.lua
│   │   ├── copilot_host.lua
│   │   ├── jump.lua
│   │   ├── keymaps.lua
│   │   ├── lsp.lua
│   │   ├── options.lua
│   │   └── tags.lua
│   ├── plugins-setup.lua
│   └── plugins
│       ├── asciidoc-preview.lua
│       ├── claudecode.lua
│       ├── cmp.lua
│       ├── codecompanion.lua
│       ├── copilot.lua
│       ├── lsp.lua
│       ├── lualine.lua
│       ├── minuet.lua
│       ├── none-ls.lua
│       ├── nvim-tree.lua
│       ├── nvim-treesitter.lua
│       ├── onedark.lua
│       ├── render-markdown.lua
│       ├── rustaceanvim.lua
│       ├── telescope.lua
│       └── which-key.lua
├── setup
│   ├── README.md
│   ├── claude-plugins
│   ├── copilot-lsp.json
│   ├── install.sh
│   ├── textlintrc.json
│   ├── tmux.conf
│   └── versions.env
└── test
    ├── fixtures
    ├── run.lua
    └── run.sh
