return {
  'sindrets/diffview.nvim',
  dependencies = 'nvim-tree/nvim-web-devicons',
  cmd = { 'DiffviewOpen', 'DiffviewClose', 'DiffviewFileHistory' },
  keys = {
    { '<leader>gv', '<cmd>DiffviewOpen<cr>', desc = 'Diff uncommitted changes' },
    { '<leader>gV', '<cmd>DiffviewOpen origin/HEAD...HEAD<cr>', desc = 'Diff branch against origin' },
    { '<leader>gq', '<cmd>DiffviewClose<cr>', desc = 'Close diff' },
  },
}
