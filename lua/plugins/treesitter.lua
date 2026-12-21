local parsers = {
  'bash',
  'c',
  'diff',
  'html',
  'lua',
  'luadoc',
  'markdown',
  'markdown_inline',
  'query',
  'vim',
  'vimdoc',
  'python',
  'rust',
  'go',
  -- React 19 / TypeScript
  'javascript',
  'typescript',
  'tsx',
  'css',
  'jsdoc',
  'json',
}

local function start(buf, lang)
  if not vim.api.nvim_buf_is_valid(buf) or not vim.treesitter.language.add(lang) then
    return
  end
  vim.treesitter.start(buf, lang)
  vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"

  -- Calls vim.treesitter.select because mini.ai takes over the built-in an/in.
  local function select_node(direction)
    return function()
      vim.treesitter.select(direction, vim.v.count1)
    end
  end
  vim.keymap.set('n', '<C-i>', 'v<C-i>', { buffer = buf, remap = true, desc = 'Select treesitter node' })
  vim.keymap.set('x', '<C-i>', select_node 'parent', { buffer = buf, desc = 'Expand to parent node' })
  vim.keymap.set('x', '<C-o>', select_node 'child', { buffer = buf, desc = 'Shrink to child node' })
end

return {
  'nvim-treesitter/nvim-treesitter',
  branch = 'main',
  lazy = false,
  build = ':TSUpdate',
  config = function()
    local ts = require 'nvim-treesitter'
    ts.install(parsers)

    vim.api.nvim_create_autocmd('FileType', {
      group = vim.api.nvim_create_augroup('treesitter-start', { clear = true }),
      callback = function(args)
        local lang = vim.treesitter.language.get_lang(args.match)
        if not lang then
          return
        end
        -- Installs a parser the first time its filetype is opened, as master's auto_install did.
        if vim.list_contains(ts.get_available(), lang) and not vim.list_contains(ts.get_installed 'parsers', lang) then
          ts.install(lang):await(vim.schedule_wrap(function()
            start(args.buf, lang)
          end))
          return
        end
        start(args.buf, lang)
      end,
    })
  end,
}

-- vim: ts=2 sts=2 sw=2 et
