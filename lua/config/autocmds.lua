-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name('lazyvim_wrap_spell')

---@param name string
---@return integer
local function create_augroup(name)
  return vim.api.nvim_create_augroup(name, { clear = true })
end

local create_autocmd = vim.api.nvim_create_autocmd
local set_hl = vim.api.nvim_set_hl

-- Get rid of Neovim's stupid cursor change
create_autocmd('VimLeave', {
  group = create_augroup('restore_cursor_shape_on_exit'),
  desc = 'Restore the cursor shape on exit of neovim',
  once = true,
  command = 'set guicursor=a:ver20',
})

-- Enable semantic highlighting
create_autocmd('LspTokenUpdate', {
  group = create_augroup('set_semantic_highlighting'),
  desc = 'Set semantic highlighting for LSP tokens',
  callback = function(args)
    local colors = require('catppuccin.palettes').get_palette()

    local hl_token = vim.lsp.semantic_tokens.highlight_token

    set_hl(0, '@lsp.type.typeParameter', { fg = colors.maroon, italic = true })
    set_hl(0, '@lsp.typemod.variable.defaultLibrary', { italic = true, bold = true })
    set_hl(0, '@lsp.mod.readonly', { italic = true })
    set_hl(0, '@lsp.typemod.parameter.readonly', { link = '@lsp.mod.readonly' })

    -- Nix
    set_hl(0, '@lsp.mod.escape.nix', { link = '@string.escape' })

    -- Rust
    set_hl(0, '@lsp.type.variable.rust', { fg = colors.text })
    set_hl(0, '@lsp.type.formatSpecifier.rust', { link = '@string.escape' })
    set_hl(0, '@lsp.type.const.rust', { link = '@lsp.mod.readonly' })
    set_hl(0, '@lsp.typemod.const.constant.rust', { link = 'Constant' })
    set_hl(0, '@lsp.mod.callable.rust', { link = 'Function' })

    ---@class Token
    ---@field type lsp.SemanticTokenTypes
    ---@field modifiers table<string, true>
    local token = args.data.token
    local client_id = args.data.client_id --[[@as integer]]
    local bufnr = args.buf

    if vim.bo[bufnr].filetype == 'rust' then
      ---@type lsp.SemanticTokenTypes[]
      local token_types = { 'variable', 'parameter' }
      for _, t in ipairs(token_types) do
        -- Highlight not-mutable variables
        if token.type == t and not token.modifiers.mutable then
          hl_token(token, bufnr, client_id, '@lsp.mod.readonly')
        end
      end
    end

    if vim.bo[bufnr].filetype == 'fish' then
      if token.type == 'variable' and token.modifiers.global then
        hl_token(token, bufnr, client_id, 'Constant')
      end
    end
  end,
})

-- Enable either shiftwidth or tabstop.
create_autocmd({ 'BufReadPost', 'FileType' }, {
  group = create_augroup('set_indent_size_and_style'),
  desc = 'Sets indent size and indent type',
  pattern = '*',
  callback = function(args)
    local bufnr = args.buf
    local indent_style = require('guess-indent').guess_from_buffer(bufnr)

    if indent_style == 'tabs' then
      vim.bo[bufnr].smartindent = false
      vim.bo[bufnr].autoindent = false
      vim.bo[bufnr].expandtab = false
      vim.bo[bufnr].tabstop = vim.bo[bufnr].tabstop or 4
      vim.bo[bufnr].shiftwidth = vim.bo[bufnr].shiftwidth or 4
      vim.bo[bufnr].softtabstop = vim.bo[bufnr].softtabstop or 4
    else
      vim.bo[bufnr].smartindent = true
      vim.bo[bufnr].autoindent = true
      vim.bo[bufnr].expandtab = true
      vim.bo[bufnr].tabstop = vim.bo[bufnr].tabstop or 2
      vim.bo[bufnr].shiftwidth = vim.bo[bufnr].shiftwidth or 2
      vim.bo[bufnr].softtabstop = vim.bo[bufnr].softtabstop or 2
    end
  end,
})

--- @diagnostic disable-next-line: assign-type-mismatch

-- GuessIndent
create_autocmd('FileType', {
  group = create_augroup('guess_indent_activate'),
  desc = 'Activates the cmd "GuessIndent" on FileType event',
  pattern = '*',
  callback = function(args)
    ---@diagnostic disable-next-line: param-type-mismatch
    require('guess-indent').set_from_buffer(args.buf, true, true)
  end,
})

-- Lock a buffer to a window
create_autocmd('BufEnter', {
  group = create_augroup('lock_buffer_to_window'),
  desc = 'Pin the buffer to any window that is fixed width or height',
  callback = function()
    local stickybuf = require('stickybuf')
    local winid = vim.api.nvim_get_current_win()

    local checkWindow = vim.wo.winfixwidth or vim.wo.winfixheight
    if not stickybuf.is_pinned(winid) and checkWindow then
      stickybuf.pin(winid, {})
    end
  end,
})

-- Ensure comments in Systemd files use '#'
create_autocmd({ 'BufEnter', 'BufRead' }, {
  group = create_augroup('systemd_comments'),
  callback = function(args)
    if vim.bo[args.buf].filetype == 'systemd' then
      vim.bo[args.buf].commentstring = '# %s'
    end
  end,
})

-- Ensure bun shebangs are detected as TypeScript
create_autocmd({ 'BufNewFile', 'BufReadPost' }, {
  group = create_augroup('bun_shebang'),
  callback = function(args)
    local shebang = vim.fn.getline(1)
    if shebang:match('^#!.*bun') then
      vim.bo[args.buf].filetype = 'typescript'
    end
  end,
})

-- Add rpmspec and rpmbash
create_autocmd('User', {
  group = create_augroup('add_rpmspec_and_rpmbash'),
  pattern = 'TSUpdate',
  callback = function()
    ---@diagnostic disable: missing-fields
    require('nvim-treesitter.parsers').rpmspec = {
      install_info = {
        url = 'https://github.com/kris3713/tree-sitter-rpmspec',
        branch = 'rpmls',
        location = 'rpmspec',
        queries = 'neovim/queries/rpmspec',
      },
    }

    require('nvim-treesitter.parsers').rpmbash = {
      install_info = {
        url = 'https://github.com/kris3713/tree-sitter-rpmspec',
        branch = 'rpmls',
        location = 'rpmbash',
        queries = 'neovim/queries/rpmbash',
      },
    }
    ---@diagnostic enable: missing-fields
  end,
})

-- Assign the spec file type to the rpmspec parser
create_autocmd('FileType', {
  group = create_augroup('rpmspec'),
  pattern = '*.spec',
  callback = function(args)
    local bufnr = args.buf
    vim.treesitter.start(bufnr, 'rpmspec')

    vim.bo[bufnr].commentstring = '# %s'
    vim.bo[bufnr].comments = 'b:#'
  end,
})

-- Set fsproj to msbuild
vim.api.nvim_create_autocmd('FileType', {
  group = create_augroup('fsproj_to_msbuild'),
  pattern = '*fsproj',
  callback = function(args)
    local bufnr = args.buf
    vim.bo[bufnr].filetype = 'msbuild'
  end,
})
