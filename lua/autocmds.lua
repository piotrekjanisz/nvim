-- [[ Basic Autocommands ]]
--  See `:help lua-guide-autocommands`

-- Highlight when yanking (copying) text
--  Try it with `yap` in normal mode
--  See `:help vim.highlight.on_yank()`
vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight when yanking (copying) text',
  group = vim.api.nvim_create_augroup('kickstart-highlight-yank', { clear = true }),
  callback = function()
    vim.highlight.on_yank()
  end,
})

-- ZelliJ open scrollback fix
vim.api.nvim_create_autocmd('BufReadPost', {
  pattern = '/tmp/*.dump',
  callback = function()
    local pane_id = os.getenv 'ZELLIJ_PANE_ID'
    if pane_id then
      local cwd_file = '/tmp/zj-cwd-' .. pane_id
      local f = io.open(cwd_file, 'r')
      if f then
        local actual_cwd = f:read '*l'
        f:close()
        if actual_cwd and vim.fn.isdirectory(actual_cwd) == 1 then
          vim.cmd('cd ' .. actual_cwd)
        end
      end
    end
  end,
})

-- Agents edit files behind our back; pick their changes up without a manual :e.
local reload_group = vim.api.nvim_create_augroup('reload-changed-files', { clear = true })
local function checktime()
  if vim.fn.getcmdwintype() == '' and not vim.fn.mode():match '[ciR]' then
    vim.cmd 'checktime'
  end
end
vim.api.nvim_create_autocmd({ 'FocusGained', 'BufEnter', 'CursorHold', 'CursorHoldI', 'TermLeave' }, {
  group = reload_group,
  callback = checktime,
})
-- Events only fire on interaction; the timer covers reading code while an agent writes it.
vim.uv.new_timer():start(1000, 1000, vim.schedule_wrap(checktime))
vim.api.nvim_create_autocmd('FileChangedShellPost', {
  group = reload_group,
  callback = function(event)
    vim.notify('Reloaded ' .. vim.fn.fnamemodify(event.file, ':~:.'))
  end,
})

-- Closing a worktree tab frees its buffers and basedpyright instance.
vim.api.nvim_create_autocmd('TabClosed', {
  group = vim.api.nvim_create_augroup('prune-closed-worktrees', { clear = true }),
  callback = vim.schedule_wrap(function()
    require('worktrees').prune { quiet = true }
  end),
})

-- vim: ts=2 sts=2 sw=2 et
