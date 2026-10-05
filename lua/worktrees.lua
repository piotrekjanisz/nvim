-- Git worktrees as tabs: each tab gets a tab-local cwd (:tcd) pointing at one worktree.
local M = {}

---@class Worktree
---@field path string
---@field head string
---@field branch? string nil when HEAD is detached

---@return Worktree[]
function M.list()
  local out = vim.system({ 'git', 'worktree', 'list', '--porcelain' }, { text = true, cwd = vim.fn.getcwd() }):wait()
  if out.code ~= 0 then
    return {}
  end
  local worktrees = {}
  local current
  for line in vim.gsplit(out.stdout, '\n') do
    local key, value = line:match '^(%S+) ?(.*)$'
    if key == 'worktree' then
      current = { path = value }
      table.insert(worktrees, current)
    elseif key == 'HEAD' then
      current.head = value
    elseif key == 'branch' then
      current.branch = (value:gsub('^refs/heads/', ''))
    end
  end
  return vim.tbl_filter(function(worktree)
    return worktree.head ~= nil and vim.fn.isdirectory(worktree.path) == 1
  end, worktrees)
end

---@param heads string[]
---@return table<string, {age: string, subject: string}>
local function last_commits(heads)
  local cmd = { 'git', 'log', '--no-walk=unsorted', '--format=%H%x09%cr%x09%s' }
  local out = vim.system(vim.list_extend(cmd, heads), { text = true, cwd = vim.fn.getcwd() }):wait()
  local commits = {}
  for line in vim.gsplit(out.stdout or '', '\n', { trimempty = true }) do
    local sha, age, subject = line:match '^(%x+)\t([^\t]*)\t(.*)$'
    if sha then
      commits[sha] = { age = age, subject = subject }
    end
  end
  return commits
end

---@return table<string, integer> tab-local cwd -> tabpage handle
local function tabs_by_cwd()
  local tabs = {}
  for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
    tabs[vim.fn.getcwd(-1, vim.api.nvim_tabpage_get_number(tab))] = tab
  end
  return tabs
end

--- Switches to the tab for `path`, creating it when there is none.
---@param path string
---@return boolean created
function M.open(path)
  local tab = tabs_by_cwd()[path]
  if tab then
    vim.api.nvim_set_current_tabpage(tab)
    return false
  end
  vim.cmd.tabnew()
  vim.cmd.tcd(vim.fn.fnameescape(path))
  return true
end

function M.pick()
  local worktrees = M.list()
  local commits = last_commits(vim.tbl_map(function(worktree)
    return worktree.head
  end, worktrees))
  local open = tabs_by_cwd()
  local items = vim.tbl_map(function(worktree)
    local name = vim.fs.basename(worktree.path)
    return { text = name .. ' ' .. (worktree.branch or ''), worktree = worktree, name = name, commit = commits[worktree.head] }
  end, worktrees)

  Snacks.picker.pick {
    title = 'Worktrees',
    items = items,
    layout = { preset = 'select' },
    format = function(item)
      local commit = item.commit or { age = '', subject = '' }
      return {
        { open[item.worktree.path] and '● ' or '  ', 'Special' },
        { ('%-42s'):format(item.name), 'Title' },
        { ('%-16s'):format(commit.age), 'Comment' },
        { commit.subject },
      }
    end,
    confirm = function(picker, item)
      picker:close()
      if item and M.open(item.worktree.path) then
        Snacks.picker.files()
      end
    end,
    actions = {
      review_branch = function(picker, item)
        picker:close()
        if item then
          M.open(item.worktree.path)
          vim.cmd 'DiffviewOpen origin/HEAD...HEAD'
        end
      end,
    },
    win = { input = { keys = { ['<C-d>'] = { 'review_branch', mode = { 'n', 'i' }, desc = 'Review branch' } } } },
  }
end

---@param origin_win integer the window the picker opened from; the current tab's active window is the picker itself
local function tab_items(origin_win)
  local current = vim.api.nvim_get_current_tabpage()
  return vim.tbl_map(function(tab)
    local tabnr = vim.api.nvim_tabpage_get_number(tab)
    local cwd = vim.fn.getcwd(-1, tabnr)
    local buf = vim.api.nvim_win_get_buf(tab == current and origin_win or vim.api.nvim_tabpage_get_win(tab))
    local path = vim.api.nvim_buf_get_name(buf)
    local shown = path == '' and '[No Name]' or vim.fs.relpath(cwd, path) or vim.fn.fnamemodify(path, ':~')
    local name = vim.fs.basename(cwd)
    return { text = name .. ' ' .. shown, tab = tab, tabnr = tabnr, name = name, shown = shown, buf = buf, current = tab == current }
  end, vim.api.nvim_list_tabpages())
end

--- Picks an open tab, showing its worktree and the file in its active window; <C-x> closes it.
function M.pick_tab()
  local origin_win = vim.api.nvim_get_current_win()
  Snacks.picker.pick {
    title = 'Tabs',
    finder = function()
      return tab_items(origin_win)
    end,
    preview = 'file',
    format = function(item)
      return {
        { item.current and '● ' or '  ', 'Special' },
        { ('%-3d'):format(item.tabnr), 'Number' },
        { ('%-42s'):format(item.name), 'Title' },
        { item.shown, 'Comment' },
      }
    end,
    confirm = function(picker, item)
      picker:close()
      if item then
        vim.api.nvim_set_current_tabpage(item.tab)
      end
    end,
    actions = {
      close_tab = function(picker, item)
        if not item then
          return
        end
        if #vim.api.nvim_list_tabpages() == 1 then
          return vim.notify('Cannot close the last tab', vim.log.levels.WARN)
        end
        -- The picker's windows live in the current tab, so closing that tab takes them with it.
        if item.current then
          picker:close()
        end
        vim.cmd.tabclose(item.tabnr)
        if not item.current then
          picker:find()
        end
      end,
    },
    win = { input = { keys = { ['<C-x>'] = { 'close_tab', mode = { 'n', 'i' }, desc = 'Close tab' } } } },
  }
end

--- Wipes unmodified buffers and stops LSP clients that belong to worktrees with no open tab.
---@param opts? {quiet?: boolean} quiet: notify only when something was pruned
function M.prune(opts)
  local open = tabs_by_cwd()
  local closed = vim.tbl_filter(function(worktree)
    return not open[worktree.path]
  end, M.list())
  local function __in_closed_worktree(path)
    return vim.iter(closed):any(function(worktree)
      return vim.fs.relpath(worktree.path, path) ~= nil
    end)
  end

  local wiped = 0
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local path = vim.api.nvim_buf_get_name(buf)
    if vim.bo[buf].buflisted and not vim.bo[buf].modified and path ~= '' and #vim.fn.win_findbuf(buf) == 0 and __in_closed_worktree(path) then
      vim.api.nvim_buf_delete(buf, {})
      wiped = wiped + 1
    end
  end

  local stopped = 0
  for _, client in ipairs(vim.lsp.get_clients()) do
    if client.root_dir and __in_closed_worktree(client.root_dir) then
      client:stop()
      stopped = stopped + 1
    end
  end
  if opts and opts.quiet and wiped + stopped == 0 then
    return
  end
  vim.notify(('Wiped %d buffers, stopped %d LSP clients'):format(wiped, stopped))
end

function M.tabline()
  local parts = {}
  for tabnr = 1, vim.fn.tabpagenr '$' do
    local hl = tabnr == vim.fn.tabpagenr() and '%#TabLineSel#' or '%#TabLine#'
    table.insert(parts, ('%s%%%dT %d %s '):format(hl, tabnr, tabnr, vim.fs.basename(vim.fn.getcwd(-1, tabnr))))
  end
  return table.concat(parts) .. '%#TabLineFill#%T'
end

return M

-- vim: ts=2 sts=2 sw=2 et
