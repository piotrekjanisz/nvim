return {
  'sindrets/diffview.nvim',
  dependencies = 'nvim-tree/nvim-web-devicons',
  cmd = { 'DiffviewOpen', 'DiffviewClose', 'DiffviewFileHistory' },
  keys = {
    { '<leader>gv', '<cmd>DiffviewOpen<cr>', desc = 'Diff uncommitted changes' },
    { '<leader>gV', '<cmd>DiffviewOpen origin/HEAD...HEAD<cr>', desc = 'Diff branch against origin' },
    { '<leader>gq', '<cmd>DiffviewClose<cr>', desc = 'Close diff' },
  },
  opts = {
    enhanced_diff_hl = true,
    view = { merge_tool = { layout = 'diff3_mixed' } },
    hooks = {
      diff_buf_read = function()
        vim.opt_local.wrap = false
        vim.opt_local.list = false
        -- Absolute numbers line up across both panes.
        vim.opt_local.relativenumber = false
      end,
    },
  },
}
