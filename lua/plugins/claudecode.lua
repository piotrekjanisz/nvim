-- Claude runs in a tmux pane (see `startreview`) and connects with `claude --ide`;
-- the plugin only serves the selection and open files to it.
return {
  'coder/claudecode.nvim',
  dependencies = { 'folke/snacks.nvim' },
  lazy = false,
  opts = {
    terminal = { provider = 'none' },
  },
  keys = {
    { '<leader>as', '<cmd>ClaudeCodeSend<cr>', mode = 'v', desc = 'Claude: Send selection' },
    { '<leader>ab', '<cmd>ClaudeCodeAdd %<cr>', desc = 'Claude: Add buffer' },
  },
  config = function(_, opts)
    require('claudecode').setup(opts)
    vim.api.nvim_create_autocmd('User', {
      pattern = 'ClaudeCodeSendComplete',
      callback = function()
        if vim.env.TMUX then
          vim.system { 'tmux', 'select-pane', '-R' }
        end
      end,
    })
  end,
}
