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
    { '<leader>ac', '<cmd>ClaudeCode<cr>', desc = 'Claude: Toggle' },
    { '<leader>as', '<cmd>ClaudeCodeSend<cr>', mode = 'v', desc = 'Claude: Send selection' },
    { '<leader>ab', '<cmd>ClaudeCodeAdd %<cr>', desc = 'Claude: Add buffer' },
  },
}
