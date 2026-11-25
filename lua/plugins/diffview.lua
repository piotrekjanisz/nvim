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
  config = function(_, opts)
    require('diffview').setup(opts)

    -- jb's diffview groups lose to its gray links and color the current file like
    -- every other one, so we replace them after diffview has set its own.
    local function diffview_highlights()
      vim.api.nvim_set_hl(0, 'DiffviewFilePanelSelected', { bg = '#214283', fg = '#DFE1E5', bold = true })
      vim.api.nvim_set_hl(0, 'DiffviewCursorLine', { bg = '#26282E' })
      vim.api.nvim_set_hl(0, 'DiffviewDiffAddAsDelete', { link = 'DiffDelete' })
      vim.api.nvim_set_hl(0, 'DiffviewDiffDeleteDim', { fg = '#4A4F57' })
      vim.api.nvim_set_hl(0, 'DiffviewDiffDelete', { link = 'DiffviewDiffDeleteDim' })
    end
    diffview_highlights()
    vim.api.nvim_create_autocmd('ColorScheme', { callback = diffview_highlights })
  end,
}
