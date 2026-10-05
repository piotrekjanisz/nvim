return {
  'folke/snacks.nvim',
  opts = {
    picker = {
      enabled = true,
      -- Equivalent to telescope-ui-select
      ui_select = true,
    },
    notifier = {},
    lazygit = {},
    terminal = {},
  },
  keys = {
    -- Basic Pickers
    {
      '<leader>sh',
      function()
        Snacks.picker.help()
      end,
      desc = 'Search Help',
    },
    {
      '<leader>sk',
      function()
        Snacks.picker.keymaps()
      end,
      desc = 'Search Keymaps',
    },
    {
      '<leader>sf',
      function()
        Snacks.picker.files()
      end,
      desc = 'Search Files',
    },
    {
      '<leader>sw',
      function()
        Snacks.picker.grep_word()
      end,
      desc = 'Visual Selection or Word',
      mode = { 'n', 'x' },
    },
    {
      '<leader>sg',
      function()
        Snacks.picker.grep()
      end,
      desc = 'Grep',
    },

    -- Grep restricted to a file-name pattern. The grep picker passes `glob`
    -- straight through to ripgrep's -g, so anything rg accepts works here, and
    -- several patterns can be given space-separated. Defaults to the current
    -- file's extension. Note the live picker also parses trailing args itself,
    -- so typing `needle -- -g=*.py` in the input box does the same ad hoc.
    {
      '<leader>sG',
      function()
        local ext = vim.fn.expand '%:e'
        vim.ui.input({ prompt = 'Grep in files matching: ', default = ext ~= '' and ('*.' .. ext) or '' }, function(input)
          if not input or vim.trim(input) == '' then
            return
          end
          Snacks.picker.grep { glob = vim.split(vim.trim(input), '%s+', { trimempty = true }) }
        end)
      end,
      desc = 'Grep (file pattern)',
    },
    {
      '<leader>sT',
      function()
        local ft = vim.bo.filetype
        if ft == '' then
          return vim.notify('No filetype for this buffer', vim.log.levels.WARN)
        end
        Snacks.picker.grep { ft = ft }
      end,
      desc = 'Grep (current filetype)',
    },
    {
      '<leader>sd',
      function()
        Snacks.picker.diagnostics()
      end,
      desc = 'Diagnostics',
    },
    {
      '<leader>sr',
      function()
        Snacks.picker.resume()
      end,
      desc = 'Resume',
    },
    {
      '<leader>s.',
      function()
        Snacks.picker.recent()
      end,
      desc = 'Recent',
    },
    {
      '<leader><leader>',
      function()
        Snacks.picker.buffers { filter = { cwd = true } }
      end,
      desc = 'Buffers (this worktree)',
    },
    {
      '<leader>sB',
      function()
        Snacks.picker.buffers()
      end,
      desc = 'Buffers (all)',
    },

    -- Fuzzily search in current buffer (Your <leader>/)
    {
      '<leader>/',
      function()
        Snacks.picker.lines()
      end,
      desc = 'Buffer Lines',
    },

    -- Grep in Open Files (Your <leader>s/)
    {
      '<leader>s/',
      function()
        Snacks.picker.grep_buffers()
      end,
      desc = 'Grep Open Files',
    },

    -- Search Neovim Config (Your <leader>sn)
    {
      '<leader>sn',
      function()
        Snacks.picker.files { cwd = vim.fn.stdpath 'config' }
      end,
      desc = 'Search Config',
    },

    -- Git
    {
      '<leader>gf',
      function()
        Snacks.picker.git_log { follow = true, current_file = true }
      end,
      desc = 'Git File History',
    },
    {
      '<leader>gS',
      function()
        Snacks.picker.git_status()
      end,
      desc = 'Git Status (picker)',
    },
    {
      '<leader>gW',
      function()
        require('worktrees').pick()
      end,
      desc = 'Worktrees',
    },
    {
      '<leader>st',
      function()
        require('worktrees').pick_tab()
      end,
      desc = 'Tabs',
    },
    {
      '<leader>gX',
      function()
        require('worktrees').prune()
      end,
      desc = 'Prune buffers/LSP of closed worktrees',
    },
    {
      '<leader>gl',
      function()
        Snacks.lazygit()
      end,
      desc = 'Open lazygit',
    },
    {
      '<leader>sq',
      function()
        Snacks.picker.qflist()
      end,
      desc = 'Quickfix List',
    },
    {
      '<leader>sp',
      function()
        Snacks.picker.smart()
      end,
      desc = 'Smart Search (Files/Buffers/Recent)',
    },
    {
      '<C-_>',
      function()
        Snacks.terminal.toggle()
      end,
      desc = 'Toggle Terminal',
      mode = { 'n', 't' },
    },
    {
      '<leader>fT',
      function()
        Snacks.terminal.toggle()
      end,
      desc = 'Terminal (Root Dir)',
    },
    {
      '<leader>gw',
      function()
        local word = vim.fn.expand '<cword>'
        Snacks.picker.grep { search = '\\<' .. word .. '\\>' }
      end,
      desc = 'Grep word',
    },
    {
      '<leader>gc',
      function()
        local word = vim.fn.expand '<cword>'
        Snacks.picker.grep { search = 'class ' .. word .. '\\>' }
      end,
      desc = 'Grep class definition',
    },
    {
      '<leader>gi',
      function()
        local word = vim.fn.expand '<cword>'
        Snacks.picker.grep { search = '\\<' .. word .. '\\(' }
      end,
      desc = 'Grep instantiation',
    },
    {
      '<leader>gd',
      function()
        local word = vim.fn.expand '<cword>'
        Snacks.picker.grep { search = 'def ' .. word .. '\\>' }
      end,
      desc = 'Grep definition',
    },
  },
}
