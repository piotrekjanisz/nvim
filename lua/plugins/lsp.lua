return {
  'neovim/nvim-lspconfig',
  dependencies = {
    { 'williamboman/mason.nvim', opts = {} },
    'williamboman/mason-lspconfig.nvim',
    'WhoIsSethDaniel/mason-tool-installer.nvim',
    { 'j-hui/fidget.nvim', opts = {} },
    'hrsh7th/cmp-nvim-lsp',
  },
  config = function()
    -- basedpyright >= 1.39.6 gained auto-import of *project* symbols, but it builds the
    -- workspace-wide index lazily, on the first completion / 'add import' request. On a
    -- big monorepo that is a one-off ~9s stall exactly when you ask for an import.
    -- Pay it up front in the background, on a throwaway in-memory document, so it lands
    -- while you are still reading code. Retries because the index is only buildable once
    -- the server has finished its initial workspace enumeration.
    local warmed_clients = {}

    -- The first go-to-implementation is slow (~20s in ros_nodes) because basedpyright then
    -- analyses most of the workspace; later ones take about a second, whatever the symbol.
    -- It only looks at files that mention the queried name, so a class named `self` makes it
    -- visit nearly every file. Measured: the first real gI drops from ~20s to ~6s.
    local function warm_implementations(client)
      if client:is_stopped() then
        return
      end
      local uri = vim.uri_from_fname(client.root_dir .. '/__lsp_implementation_warmup__.py')
      client:notify('textDocument/didOpen', {
        textDocument = { uri = uri, languageId = 'python', version = 1, text = 'class self: ...\n' },
      })
      client:request('textDocument/implementation', {
        textDocument = { uri = uri },
        position = { line = 0, character = 6 },
      }, function()
        client:notify('textDocument/didClose', { textDocument = { uri = uri } })
      end)
    end

    local function warm_auto_import_index(client)
      if warmed_clients[client.id] then
        return
      end
      warmed_clients[client.id] = true
      local uri = vim.uri_from_fname(client.root_dir .. '/__lsp_autoimport_warmup__.py')
      local attempts = 0
      local function __warm()
        if client:is_stopped() then
          return
        end
        attempts = attempts + 1
        local started = vim.uv.hrtime()
        client:notify('textDocument/didOpen', {
          textDocument = { uri = uri, languageId = 'python', version = attempts, text = 'Zz\n' },
        })
        client:request('textDocument/completion', {
          textDocument = { uri = uri },
          position = { line = 0, character = 2 },
        }, function()
          client:notify('textDocument/didClose', { textDocument = { uri = uri } })
          -- A fast reply means the index was not built yet (server still enumerating);
          -- a slow one means we just paid for the build. Only retry in the former case.
          -- The implementation warm-up waits for this one so the two don't compete.
          if (vim.uv.hrtime() - started) / 1e9 < 1.5 and attempts < 8 then
            vim.defer_fn(__warm, 4000)
          else
            warm_implementations(client)
          end
        end)
      end
      vim.defer_fn(__warm, 1000)
    end

    -- pyrightconfig.json is gitignored, so linked worktrees start without one. A symlink to the
    -- main checkout's config works: basedpyright resolves its relative paths next to the link.
    local function link_main_checkout_pyrightconfig(bufnr)
      local toplevel = vim.fs.root(bufnr, '.git')
      if not toplevel or vim.uv.fs_lstat(toplevel .. '/pyrightconfig.json') then
        return
      end
      local out = vim.system({ 'git', 'rev-parse', '--path-format=absolute', '--git-common-dir' }, { cwd = toplevel, text = true }):wait()
      if out.code ~= 0 then
        return
      end
      local main_config = vim.fs.dirname(vim.trim(out.stdout)) .. '/pyrightconfig.json'
      if vim.uv.fs_stat(main_config) then
        vim.uv.fs_symlink(main_config, toplevel .. '/pyrightconfig.json')
      end
    end

    -- ty reads no pyrightconfig.json, so monomagic's environment lives here, built from each
    -- checkout's own toplevel so that every worktree resolves its own nomagiclib.
    local monomagic_ros_nodes = 'gripper-ros/nomagic_source/ros_nodes'
    local monomagic_extra_paths = {
      monomagic_ros_nodes,
      'gripper-ros/nomagic_ur_driver/ros_nodes',
      'gripper-ros/rosrunner',
      'gripper-ros/nomagic_msgs/src',
      'nomagiclib/algorithms/src',
      'nomagiclib/api/src',
      'nomagiclib/asos/src',
      'nomagiclib/common/src',
      'nomagiclib/data-formats/src',
      'nomagiclib/gcs/src',
      'nomagiclib/grip-ai-common/src',
      'nomagiclib/gripper-ros-common/src',
      'nomagiclib/hilda/src',
      'nomagiclib/logging/src',
      'nomagiclib/ml-clients/src',
      'nomagiclib/nomagic-events-client/src',
      'nomagiclib/notify-operator/src',
      'nomagiclib/place-ai-common/src',
      'nomagiclib/rosutils/src',
      'nomagiclib/state/src',
      'nomagiclib/station-orchestrator/src',
      'nomagiclib/watchmen-client/src',
      'nomagiclib/windows-agent-client/src',
    }

    local function is_monomagic(dir)
      return dir and vim.uv.fs_stat(dir .. '/' .. monomagic_ros_nodes) ~= nil
    end

    local function monomagic_ty_configuration(toplevel)
      return {
        environment = {
          python = vim.env.HOME .. '/.virtualenvs/ros_nodes',
          ['python-version'] = '3.10',
          ['python-platform'] = 'linux',
          ['extra-paths'] = vim.tbl_map(function(path)
            return toplevel .. '/' .. path
          end, monomagic_extra_paths),
        },
        src = {
          include = { toplevel .. '/' .. monomagic_ros_nodes },
          exclude = { '**/build', '**/devel', '**/third_party' },
        },
        rules = { ['possibly-unresolved-reference'] = 'error' },
      }
    end

    vim.api.nvim_create_autocmd('LspAttach', {
      group = vim.api.nvim_create_augroup('kickstart-lsp-attach', { clear = true }),
      callback = function(event)
        local map = function(keys, func, desc, mode)
          mode = mode or 'n'
          vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
        end
        -- Snacks.picker LSP equivalents
        map('gd', function()
          Snacks.picker.lsp_definitions()
        end, '[G]oto [D]efinition')
        map('gr', function()
          Snacks.picker.lsp_references()
        end, '[G]oto [R]eferences')
        map('gI', function()
          Snacks.picker.lsp_implementations()
        end, '[G]oto [I]mplementation')
        map('<leader>D', function()
          Snacks.picker.lsp_type_definitions()
        end, 'Type [D]efinition')
        map('<leader>ds', function()
          Snacks.picker.lsp_symbols()
        end, '[D]ocument [S]ymbols')
        map('<leader>ws', function()
          Snacks.picker.lsp_workspace_symbols()
        end, '[W]orkspace [S]ymbols')
        -- map('gd', require('telescope.builtin').lsp_definitions, '[G]oto [D]efinition')
        -- map('gr', require('telescope.builtin').lsp_references, '[G]oto [R]eferences')
        -- map('gI', require('telescope.builtin').lsp_implementations, '[G]oto [I]mplementation')
        -- map('<leader>D', require('telescope.builtin').lsp_type_definitions, 'Type [D]efinition')
        -- map('<leader>ds', require('telescope.builtin').lsp_document_symbols, '[D]ocument [S]ymbols')
        -- map('<leader>ws', require('telescope.builtin').lsp_dynamic_workspace_symbols, '[W]orkspace [S]ymbols')
        map('<leader>rn', vim.lsp.buf.rename, '[R]e[n]ame')
        map('<leader>ca', vim.lsp.buf.code_action, '[C]ode [A]ction', { 'n', 'x' })

        map('gD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')

        ---@param client vim.lsp.Client
        ---@param method vim.lsp.protocol.Method
        ---@param bufnr? integer some lsp support methods only in specific files
        ---@return boolean
        local function client_supports_method(client, method, bufnr)
          if vim.fn.has 'nvim-0.11' == 1 then
            return client:supports_method(method, bufnr)
          else
            return client.supports_method(method, { bufnr = bufnr })
          end
        end

        local client = vim.lsp.get_client_by_id(event.data.client_id)
        if client and client.name == 'basedpyright' then
          warm_auto_import_index(client)
        end

        if client and client_supports_method(client, vim.lsp.protocol.Methods.textDocument_documentHighlight, event.buf) then
          local highlight_augroup = vim.api.nvim_create_augroup('kickstart-lsp-highlight', { clear = false })
          vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
            buffer = event.buf,
            group = highlight_augroup,
            callback = vim.lsp.buf.document_highlight,
          })

          vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
            buffer = event.buf,
            group = highlight_augroup,
            callback = vim.lsp.buf.clear_references,
          })

          vim.api.nvim_create_autocmd('LspDetach', {
            group = vim.api.nvim_create_augroup('kickstart-lsp-detach', { clear = true }),
            callback = function(event2)
              vim.lsp.buf.clear_references()
              vim.api.nvim_clear_autocmds { group = 'kickstart-lsp-highlight', buffer = event2.buf }
            end,
          })
        end

        if client and client_supports_method(client, vim.lsp.protocol.Methods.textDocument_inlayHint, event.buf) then
          map('<leader>th', function()
            vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = event.buf })
          end, '[T]oggle Inlay [H]ints')
        end
      end,
    })

    -- Diagnostic Config
    vim.diagnostic.config {
      severity_sort = true,
      float = { border = 'rounded', source = 'if_many' },
      underline = { severity = vim.diagnostic.severity.ERROR },
      signs = vim.g.have_nerd_font and {
        text = {
          [vim.diagnostic.severity.ERROR] = '󰅚 ',
          [vim.diagnostic.severity.WARN] = '󰀪 ',
          [vim.diagnostic.severity.INFO] = '󰋽 ',
          [vim.diagnostic.severity.HINT] = '󰌶 ',
        },
      } or {},
      virtual_text = {
        source = 'if_many',
        spacing = 2,
      },
    }

    local ruff_on_attach = function(client)
      client.server_capabilities.hoverProvider = false
      client.server_capabilities.definitionProvider = false
      client.server_capabilities.semanticTokensProvider = nil
    end

    local capabilities = vim.lsp.protocol.make_client_capabilities()
    capabilities = vim.tbl_deep_extend('force', capabilities, require('cmp_nvim_lsp').default_capabilities())

    local servers = {
      basedpyright = {
        -- Link before resolving the root: otherwise the first file opened in a worktree roots a
        -- client at its nearest pyproject.toml, the next one at the link, and gd lists both.
        root_dir = function(bufnr, on_dir)
          link_main_checkout_pyrightconfig(bufnr)
          on_dir(vim.fs.root(bufnr, vim.lsp.config.basedpyright.root_markers))
        end,
        on_attach = function(client, bufnr)
          client.server_capabilities.semanticTokensProvider = nil
        end,
        -- nvim does not offer file watching on Linux, so basedpyright never heard about files
        -- agents or git changed on disk. This makes nvim watch them with inotifywait.
        capabilities = {
          workspace = { didChangeWatchedFiles = { dynamicRegistration = true } },
        },
        settings = {
          basedpyright = {
            analysis = {
              typeCheckingMode = 'standard',
              fileEnumerationTimeout = 60,
              diagnosticMode = 'openFilesOnly',
            },
            disableOrganizeImports = true,
          },
        },
      },

      ty = {
        -- In monomagic, root at the toplevel: the default markers would root a nomagiclib file
        -- opened by gd at its package's pyproject.toml, a second client without the paths.
        root_dir = function(bufnr, on_dir)
          local toplevel = vim.fs.root(bufnr, '.git')
          on_dir(is_monomagic(toplevel) and toplevel or vim.fs.root(bufnr, vim.lsp.config.ty.root_markers))
        end,
        before_init = function(_, config)
          if is_monomagic(config.root_dir) then
            config.settings.ty.configuration = monomagic_ty_configuration(config.root_dir)
          end
        end,
        -- Keep treesitter's colours; ty's semantic tokens would repaint decorators and names.
        on_attach = function(client)
          client.server_capabilities.semanticTokensProvider = nil
        end,
        capabilities = {
          workspace = { didChangeWatchedFiles = { dynamicRegistration = true } },
        },
        settings = {
          ty = { diagnosticMode = 'openFilesOnly' },
        },
      },

      ruff = {
        on_attach = ruff_on_attach,
        init_options = {
          settings = {
            lint = {
              enable = false,
            },
          },
        },
      },
      gopls = {},

      vtsls = {
        settings = {
          typescript = {
            inlayHints = {
              parameterNames = { enabled = 'literals' },
              parameterTypes = { enabled = true },
              variableTypes = { enabled = false },
              propertyDeclarationTypes = { enabled = true },
              functionLikeReturnTypes = { enabled = true },
              enumMemberValues = { enabled = true },
            },
          },
          javascript = {
            inlayHints = {
              parameterNames = { enabled = 'literals' },
              parameterTypes = { enabled = true },
              variableTypes = { enabled = false },
              propertyDeclarationTypes = { enabled = true },
              functionLikeReturnTypes = { enabled = true },
              enumMemberValues = { enabled = true },
            },
          },
        },
      },

      eslint = {},

      biome = {},

      lua_ls = {
        settings = {
          Lua = {
            completion = {
              callSnippet = 'Replace',
            },
          },
        },
      },
    }

    local ensure_installed = vim.tbl_keys(servers or {})
    vim.list_extend(ensure_installed, {
      'stylua',
      'prettierd',
      'prettier',
    })
    require('mason-tool-installer').setup { ensure_installed = ensure_installed }

    for name, opts in pairs(servers) do
      opts.capabilities = vim.tbl_deep_extend('force', {}, capabilities, opts.capabilities or {})
      vim.lsp.config(name, opts)
    end

    -- Trying ty instead of basedpyright; drop the exclude to switch back.
    require('mason-lspconfig').setup { automatic_enable = { exclude = { 'basedpyright' } } }
  end,
}

-- vim: ts=2 sts=2 sw=2 et
