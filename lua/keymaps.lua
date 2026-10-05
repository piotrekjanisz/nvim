-- [[ Basic Keymaps ]]
--  See `:help vim.keymap.set()`

-- Clear highlights on search when pressing <Esc> in normal mode
--  See `:help hlsearch`
vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>')

-- Diagnostic keymaps
vim.keymap.set('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Open diagnostic [Q]uickfix list' })

-- Exit terminal mode in the builtin terminal with a shortcut that is a bit easier
-- for people to discover. Otherwise, you normally need to press <C-\><C-n>, which
-- is not what someone will guess without a bit more experience.
--
-- NOTE: This won't work in all terminal emulators/tmux/etc. Try your own mapping
-- or just use <C-\><C-n> to exit terminal mode
vim.keymap.set('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })
vim.keymap.set('t', '<C-w>h', '<C-\\><C-N><C-w>h')
vim.keymap.set('t', '<C-w>j', '<C-\\><C-N><C-w>j')
vim.keymap.set('t', '<C-w>k', '<C-\\><C-N><C-w>k')
vim.keymap.set('t', '<C-w>l', '<C-\\><C-N><C-w>l')

-- Keybinds to make split navigation easier.
--  Use CTRL+<hjkl> to switch between windows
--
--  See `:help wincmd` for a list of all window commands
vim.keymap.set('n', '<C-h>', '<C-w><C-h>', { desc = 'Move focus to the left window' })
vim.keymap.set('n', '<C-l>', '<C-w><C-l>', { desc = 'Move focus to the right window' })
vim.keymap.set('n', '<C-j>', '<C-w><C-j>', { desc = 'Move focus to the lower window' })
vim.keymap.set('n', '<C-k>', '<C-w><C-k>', { desc = 'Move focus to the upper window' })

vim.keymap.set('v', 'p', '"_dP')

-- vim.keymap.set('n', ';', ':')

vim.keymap.set('n', '<leader>cp', function()
  local path = vim.fn.expand '%:.'
  vim.fn.setreg('+', path)
  vim.notify('Copied path to clipboard: ' .. path)
end, { desc = 'Copy relative path to clipboard' })

vim.keymap.set('n', '<leader>cP', function()
  local location = vim.fn.expand '%:.' .. ':' .. vim.fn.line '.'
  vim.fn.setreg('+', location)
  vim.notify('Copied location to clipboard: ' .. location)
end, { desc = 'Copy relative path:line to clipboard' })

--- Names of the enclosing classes and functions at `row`, outermost first, e.g. `Foo.bar`.
---@param row integer 0-based
local function scope_at(row)
  local parser = vim.treesitter.get_parser(0, nil, { error = false })
  if not parser then
    return ''
  end
  -- get_node only sees an already parsed tree, and nothing may have parsed this buffer yet.
  parser:parse()
  local node = vim.treesitter.get_node { pos = { row, vim.fn.indent(row + 1) } }
  local names = {}
  while node do
    local type = node:type()
    local name = node:field('name')[1]
    if name and (type:find 'class' or type:find 'function' or type:find 'method') then
      table.insert(names, 1, vim.treesitter.get_node_text(name, 0))
    end
    node = node:parent()
  end
  return table.concat(names, '.')
end

vim.keymap.set({ 'n', 'x' }, '<leader>cs', function()
  local first, last = vim.fn.line 'v', vim.fn.line '.'
  if first > last then
    first, last = last, first
  end
  local lines = first == last and tostring(first) or ('%d-%d'):format(first, last)
  local reference = vim.fn.expand '%:.' .. ':' .. lines
  local scope = scope_at(first - 1)
  if scope ~= '' then
    reference = reference .. ' ' .. scope
  end
  vim.fn.setreg('+', reference)
  vim.notify('Copied reference to clipboard: ' .. reference)
end, { desc = 'Copy path:line with enclosing class/function' })

-- vim: ts=2 sts=2 sw=2 et
