return {
  'coder/claudecode.nvim',
  dependencies = { 'folke/snacks.nvim' },
  lazy = false,
  opts = {
    focus_after_send = true,
    terminal = {
      provider = 'snacks',
      snacks_win_opts = { position = 'bottom', height = 0.33 },
    },
  },
  keys = {
    {
      '<C-_>',
      function()
        if require('claudecode.terminal').get_active_terminal_bufnr() then
          vim.cmd 'ClaudeCode'
        else
          Snacks.terminal.toggle()
        end
      end,
      desc = 'Toggle Claude, or a shell when Claude is not running',
      mode = { 'n', 't' },
    },
    { '<leader>as', '<cmd>ClaudeCodeSend<cr>', mode = 'v', desc = 'Claude: Send selection' },
    { '<leader>ab', '<cmd>ClaudeCodeAdd %<cr>', desc = 'Claude: Add buffer' },
  },
}
