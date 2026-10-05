-- biome does formatting, linting and import sorting in one pass, but only inside
-- a project that has a biome.json; conform's `biome-check` config keys its cwd
-- off that file. prettier is the fallback everywhere else. `stop_after_first`
-- means the first formatter actually available for the buffer wins, so a repo
-- with biome gets biome and a repo without it still gets formatted.
--
-- The *linting* half of "biome as formatter and linter" comes from the biome
-- language server, configured in lsp.lua -- conform only formats.
local web = { 'biome-check', 'prettierd', 'prettier', stop_after_first = true }

-- monomagic's ruff config does not exclude these paths (Black-formatted or byte-identical
-- exports); only its lint scripts read this file, using the same matching rules as here.
local function ruff_format_opted_out(bufnr)
  local root = vim.fs.root(bufnr, 'RUFF_FORMAT_OPT_OUT')
  if not root then
    return false
  end
  local path = vim.fs.relpath(root, vim.api.nvim_buf_get_name(bufnr))
  for line in io.lines(root .. '/RUFF_FORMAT_OPT_OUT') do
    if line ~= '' and not vim.startswith(line, '#') and (path == line or (vim.endswith(line, '/') and vim.startswith(path, line))) then
      return true
    end
  end
  return false
end

local function formatting_disabled(bufnr)
  local disable_filetypes = { c = true, cpp = true }
  return disable_filetypes[vim.bo[bufnr].filetype] or ruff_format_opted_out(bufnr)
end

return {
  'stevearc/conform.nvim',
  event = { 'BufWritePre' },
  cmd = { 'ConformInfo' },
  keys = {
    {
      '<leader>f',
      function()
        if ruff_format_opted_out(0) then
          return vim.notify('Path is in RUFF_FORMAT_OPT_OUT, not formatting', vim.log.levels.WARN)
        end
        require('conform').format { async = true, lsp_format = 'prefer' }
      end,
      mode = '',
      desc = '[F]ormat buffer',
    },
  },
  opts = {
    notify_on_error = true,
    format_on_save = function(bufnr)
      if formatting_disabled(bufnr) then
        return nil
      end
      return {
        timeout_ms = 500,
        lsp_format = 'fallback',
      }
    end,
    formatters = {
      -- Without this, biome-check runs even where no biome.json exists (cwd is
      -- only a hint unless required), so it would win in every web project and
      -- the prettier fallback would never be reached.
      ['biome-check'] = { require_cwd = true },
    },
    formatters_by_ft = {
      lua = { 'stylua' },
      python = { 'ruff_organize_imports', 'ruff_format' },
      javascript = web,
      javascriptreact = web,
      typescript = web,
      typescriptreact = web,
      json = web,
      jsonc = web,
      css = web,
      html = web,
      graphql = web,
      -- biome does not handle markdown or yaml
      markdown = { 'prettierd', 'prettier', stop_after_first = true },
      yaml = { 'prettierd', 'prettier', stop_after_first = true },
    },
  },
}

-- vim: ts=2 sts=2 sw=2 et
