-- Archinum Neovim configuration.
--
-- Startup is deliberately cheap: lazy.nvim loads everything on demand, the
-- Tree-sitter parser set is small, and no language provider shells out at
-- startup. The colour scheme comes from ~/.config/archinum/theme/neovim.lua.

vim.loader.enable()

local fn = vim.fn
local opt = vim.opt

vim.g.mapleader = " "
vim.g.maplocalleader = " "
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0

-- Wayland clipboard through wl-clipboard. No X11 tools are required.
vim.g.clipboard = {
    name = "wl-clipboard",
    copy = {
        ["+"] = "wl-copy --trim-newline",
        ["*"] = "wl-copy --primary --trim-newline",
    },
    paste = {
        ["+"] = "wl-paste --no-newline",
        ["*"] = "wl-paste --primary --no-newline",
    },
    cache_enabled = 1,
}

opt.compatible = false
opt.termguicolors = true
opt.background = "dark"
opt.mouse = "a"
opt.clipboard = "unnamedplus"
opt.number = true
opt.relativenumber = true
opt.signcolumn = "auto"
opt.cursorline = true
opt.wrap = false
opt.scrolloff = 4
opt.sidescrolloff = 8
opt.splitbelow = true
opt.splitright = true
opt.laststatus = 3
opt.showmode = false
opt.ruler = false
opt.showcmd = false
opt.cmdheight = 1
opt.pumheight = 10
opt.updatetime = 250
opt.timeoutlen = 400
opt.ttimeoutlen = 10
opt.confirm = true
opt.undofile = true
opt.swapfile = false
opt.backup = false
opt.writebackup = false
opt.history = 2000
opt.expandtab = true
opt.shiftwidth = 4
opt.tabstop = 4
opt.softtabstop = 4
opt.smartindent = true
opt.ignorecase = true
opt.smartcase = true
opt.incsearch = true
opt.hlsearch = true
opt.fileignorecase = true
opt.wildmode = "longest:full,full"
opt.completeopt = { "menuone", "noselect" }
opt.fillchars = { eob = " ", fold = " ", vert = "│" }
opt.list = false
opt.sessionoptions = "curbuffers,curdir,folds,help,tabpages,winsize,terminal"

local state = fn.stdpath("state")
local undodir = state .. "/undo"
if fn.isdirectory(undodir) == 0 then
    fn.mkdir(undodir, "p")
end
opt.undodir = undodir

local function load_theme()
    local ok = pcall(vim.cmd.colorscheme, "archinum")
    if not ok then
        pcall(vim.cmd.colorscheme, "habamax")
    end
end

load_theme()

-- Track the generated theme file so returning to Neovim picks up a switch made
-- from the desktop while the editor was in the background.
local theme_path = fn.expand("~/.config/archinum/theme/neovim.lua")
local theme_mtime = fn.getftime(theme_path)
local theme_group = vim.api.nvim_create_augroup("ArchinumTheme", { clear = true })
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter" }, {
    group = theme_group,
    callback = function()
        local mtime = fn.getftime(theme_path)
        if mtime ~= theme_mtime then
            theme_mtime = mtime
            load_theme()
        end
    end,
})

local function map(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { silent = true, desc = desc })
end

map("n", "<leader>w", "<cmd>write<cr>", "Write buffer")
map("n", "<leader>q", "<cmd>quit<cr>", "Quit window")
map("n", "<leader>Q", "<cmd>qa!<cr>", "Quit Neovim")
map("n", "<Esc>", "<cmd>nohlsearch<cr>", "Clear search highlight")
map("n", "<C-h>", "<C-w>h", "Focus left split")
map("n", "<C-j>", "<C-w>j", "Focus lower split")
map("n", "<C-k>", "<C-w>k", "Focus upper split")
map("n", "<C-l>", "<C-w>l", "Focus right split")
map("n", "<C-Up>", "<cmd>resize +2<cr>", "Resize split up")
map("n", "<C-Down>", "<cmd>resize -2<cr>", "Resize split down")
map("n", "<C-Left>", "<cmd>vertical resize -2<cr>", "Resize split left")
map("n", "<C-Right>", "<cmd>vertical resize +2<cr>", "Resize split right")
map("n", "<A-j>", "<cmd>m .+1<cr>==", "Move line down")
map("n", "<A-k>", "<cmd>m .-2<cr>==", "Move line up")
map("v", "<A-j>", ":m '>+1<cr>gv=gv", "Move selection down")
map("v", "<A-k>", ":m '<-2<cr>gv=gv", "Move selection up")
map("v", "<", "<gv", "Outdent selection")
map("v", ">", ">gv", "Indent selection")
map("t", "<Esc><Esc>", "<C-\\><C-n>", "Leave terminal mode")

vim.api.nvim_create_autocmd("TextYankPost", {
    group = vim.api.nvim_create_augroup("ArchinumYank", { clear = true }),
    callback = function()
        vim.highlight.on_yank({ higroup = "IncSearch", timeout = 120 })
    end,
})

-- Two-space indentation for the languages that expect it.
vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("ArchinumIndent", { clear = true }),
    pattern = { "lua", "javascript", "javascriptreact", "typescript", "typescriptreact", "json", "yaml", "html", "css", "scss", "xml" },
    callback = function()
        opt.shiftwidth = 2
        opt.tabstop = 2
        opt.softtabstop = 2
    end,
})

-- Prose wraps; code does not.
vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("ArchinumProse", { clear = true }),
    pattern = { "markdown", "text", "gitcommit" },
    callback = function()
        opt.wrap = true
        opt.spell = true
    end,
})

-- Lazy.nvim bootstrap. A missing network connection leaves Neovim fully usable
-- with the built-in editor and the generated colourscheme.
local lazy_path = fn.stdpath("data") .. "/lazy/lazy.nvim"
if fn.isdirectory(lazy_path) == 0 then
    local clone = {
        "git",
        "clone",
        "--filter=blob:none",
        "--branch=stable",
        "https://github.com/folke/lazy.nvim.git",
        lazy_path,
    }
    vim.notify("Archinum: installing lazy.nvim (one-time)", vim.log.levels.INFO)
    fn.system(clone)
end
opt.rtp:prepend(lazy_path)

local lazy_ok, lazy = pcall(require, "lazy")
if not lazy_ok then
    vim.notify("Archinum: lazy.nvim is unavailable; using built-in features", vim.log.levels.WARN)
    vim.api.nvim_create_autocmd("VimEnter", {
        once = true,
        callback = function()
            vim.notify("Install plugins later with: git clone --filter=blob:none --branch=stable https://github.com/folke/lazy.nvim.git " .. lazy_path, vim.log.levels.INFO)
        end,
    })
    return
end

local plugins = {
    {
        "nvim-treesitter/nvim-treesitter",
        branch = "master",
        build = ":TSUpdate",
        event = { "BufReadPost", "BufNewFile" },
        config = function()
            local ok, configs = pcall(require, "nvim-treesitter.configs")
            if not ok then
                return
            end
            configs.setup({
                ensure_installed = {
                    "bash",
                    "c",
                    "json",
                    "lua",
                    "markdown",
                    "python",
                    "toml",
                    "vim",
                    "vimdoc",
                    "yaml",
                },
                auto_install = false,
                sync_install = false,
                ignore_install = {},
                highlight = { enable = true, additional_vim_regex_highlighting = false },
                indent = { enable = true },
                incremental_selection = {
                    enable = true,
                    keymaps = {
                        init_selection = "<C-space>",
                        node_incremental = "<C-space>",
                        scope_incremental = false,
                        node_decremental = "<bs>",
                    },
                },
            })
        end,
    },
    { "nvim-tree/nvim-web-devicons", lazy = true },
    {
        "ibhagwan/fzf-lua",
        cmd = "FzfLua",
        keys = {
            { "<leader>ff", function() require("fzf-lua").files() end, desc = "Find files" },
            { "<leader>fg", function() require("fzf-lua").live_grep() end, desc = "Live grep" },
            { "<leader>fb", function() require("fzf-lua").buffers() end, desc = "Buffers" },
            { "<leader>fr", function() require("fzf-lua").oldfiles() end, desc = "Recent files" },
            { "<leader>fh", function() require("fzf-lua").help_tags() end, desc = "Help tags" },
            { "<leader>fd", function() require("fzf-lua").diagnostics_document() end, desc = "Document diagnostics" },
            { "<leader>fc", function() require("fzf-lua").commands() end, desc = "Commands" },
            { "<leader>fk", function() require("fzf-lua").keymaps() end, desc = "Keymaps" },
        },
        config = function()
            require("fzf-lua").setup({
                "default-title",
                fzf_colors = true,
                winopts = { height = 0.78, width = 0.82, row = 0.35, col = 0.5 },
            })
        end,
    },
    {
        "lewis6991/gitsigns.nvim",
        event = { "BufReadPre", "BufNewFile" },
        config = function()
            require("gitsigns").setup({
                signs = {
                    add = { text = "+" },
                    change = { text = "~" },
                    delete = { text = "_" },
                    topdelete = { text = "‾" },
                    changedelete = { text = "~" },
                },
                current_line_blame = false,
                update_debounce = 200,
            })
        end,
    },
    {
        "numToStr/Comment.nvim",
        event = { "BufReadPost", "BufNewFile" },
        config = function()
            require("Comment").setup()
        end,
    },
    {
        "windwp/nvim-autopairs",
        event = "InsertEnter",
        config = function()
            require("nvim-autopairs").setup({ check_ts = true, fast_wrap = {} })
        end,
    },
    {
        "folke/which-key.nvim",
        event = "VeryLazy",
        config = function()
            require("which-key").setup({
                delay = 400,
                icons = { separator = "->" },
            })
        end,
    },
    {
        "nvim-lualine/lualine.nvim",
        event = "VeryLazy",
        config = function()
            local c = vim.g.archinum_colors or {
                bg = "#1a1b26",
                fg = "#c0caf5",
                surface = "#24283b",
                accent = "#7aa2f7",
                green = "#9ece6a",
                yellow = "#e0af68",
                red = "#f7768e",
                muted = "#565f89",
            }
            local theme = {
                normal = {
                    a = { fg = c.bg, bg = c.accent, gui = "bold" },
                    b = { fg = c.fg, bg = c.surface },
                    c = { fg = c.muted, bg = c.bg },
                },
                insert = {
                    a = { fg = c.bg, bg = c.green, gui = "bold" },
                    b = { fg = c.fg, bg = c.surface },
                    c = { fg = c.muted, bg = c.bg },
                },
                visual = {
                    a = { fg = c.bg, bg = c.yellow, gui = "bold" },
                    b = { fg = c.fg, bg = c.surface },
                    c = { fg = c.muted, bg = c.bg },
                },
                replace = {
                    a = { fg = c.bg, bg = c.red, gui = "bold" },
                    b = { fg = c.fg, bg = c.surface },
                    c = { fg = c.muted, bg = c.bg },
                },
                inactive = {
                    a = { fg = c.muted, bg = c.bg },
                    b = { fg = c.muted, bg = c.bg },
                    c = { fg = c.muted, bg = c.bg },
                },
            }
            require("lualine").setup({
                options = {
                    theme = theme,
                    icons_enabled = false,
                    section_separators = "",
                    component_separators = "|",
                    globalstatus = true,
                    refresh = { statusline = 1000 },
                },
                sections = {
                    lualine_a = { "mode" },
                    lualine_b = { "branch", "diff", "diagnostics" },
                    lualine_c = { { "filename", path = 1 } },
                    lualine_x = { "encoding", "fileformat", "filetype" },
                    lualine_y = { "progress" },
                    lualine_z = { "location" },
                },
            })
        end,
    },
    {
        "neovim/nvim-lspconfig",
        event = { "BufReadPre", "BufNewFile" },
        config = function()
            local capabilities = vim.lsp.protocol.make_client_capabilities()

            vim.lsp.config("lua_ls", {
                capabilities = capabilities,
                settings = {
                    Lua = {
                        runtime = { version = "LuaJIT" },
                        diagnostics = { globals = { "vim" } },
                        workspace = {
                            checkThirdParty = false,
                            library = vim.api.nvim_get_runtime_file("", true),
                        },
                        telemetry = { enable = false },
                    },
                },
            })
            vim.lsp.config("clangd", { capabilities = capabilities })
            vim.lsp.config("pyright", { capabilities = capabilities })
            vim.lsp.config("bashls", { capabilities = capabilities })
            vim.lsp.enable({ "lua_ls", "clangd", "pyright", "bashls" })

            vim.api.nvim_create_autocmd("LspAttach", {
                group = vim.api.nvim_create_augroup("ArchinumLsp", { clear = true }),
                callback = function(event)
                    local opts = { buffer = event.buf, silent = true }
                    vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
                    vim.keymap.set("n", "gD", vim.lsp.buf.declaration, opts)
                    vim.keymap.set("n", "gr", vim.lsp.buf.references, opts)
                    vim.keymap.set("n", "gi", vim.lsp.buf.implementation, opts)
                    vim.keymap.set("n", "K", vim.lsp.buf.hover, opts)
                    vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, opts)
                    vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, opts)
                    vim.keymap.set("n", "[d", function() vim.diagnostic.jump({ count = -1 }) end, opts)
                    vim.keymap.set("n", "]d", function() vim.diagnostic.jump({ count = 1 }) end, opts)
                end,
            })
        end,
    },
}

require("lazy").setup(plugins, {
    checker = { enabled = false },
    change_detection = { notify = false, enabled = true },
    install = { colorscheme = { "habamax" } },
    ui = { border = "rounded" },
    performance = { rtp = { reset = false } },
    rocks = { enabled = false },
})

vim.diagnostic.config({
    virtual_text = { spacing = 2, prefix = "●" },
    signs = true,
    underline = true,
    update_in_insert = false,
    severity_sort = true,
    float = { border = "rounded", source = true },
})
