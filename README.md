# neovim-lazy-envs
Neovim Lazy setup environment files for myself with Claude / Claude Code

  Reference
    claudecode.nvim:    https://github.com/coder/claudecode.nvim
    codecompanion.nvim: https://github.com/olimorris/codecompanion.nvim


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
│   ├── clangd.lua
│   ├── efm.lua
│   ├── lua_ls.lua
│   ├── marksman.lua
│   ├── ruby_lsp.lua
│   └── ruff.lua
├── lua
│   ├── configs-setup.lua
│   ├── configs
│   │   ├── asciidoc.lua
│   │   ├── autocmds.lua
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
│   ├── install.sh
│   ├── textlintrc.json
│   ├── tmux.conf
│   └── versions.env
└── test
    ├── fixtures
    ├── run.lua
    └── run.sh
