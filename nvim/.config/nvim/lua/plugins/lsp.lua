-- LSP completo: mason instala los servidores, nvim-lspconfig los configura.
local binario_venv = require("config.venv")

return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
      { "williamboman/mason.nvim", opts = {} },
      "williamboman/mason-lspconfig.nvim",
      "saghen/blink.cmp", -- antes que los servidores: les anuncia lo que soporta
    },
    config = function()
      -- Servidores a instalar automáticamente (acordes a tu stack en packages.txt).
      -- Para añadir más: amplía esta lista o ejecuta :Mason.
      local servers = {
        "lua_ls", -- Lua (config de Neovim)
        "bashls", -- Bash/zsh scripts
        "pyright", -- Python: types
        "ruff", -- Python: lint, imports, format (also installs the ruff CLI for conform)
        "gopls", -- Go
        "ts_ls", -- JavaScript/TypeScript
        "html",
        "cssls",
        "jsonls",
        "yamlls",
        "taplo", -- TOML
        "dockerls",
        "terraformls", -- Terraform
        "ansiblels", -- Ansible (filetype yaml.ansible, see options.lua)
        "intelephense", -- PHP
      }

      require("mason-lspconfig").setup({
        ensure_installed = servers,
        -- stylua is installed as a formatter for conform; its LSP mode would format
        -- Lua with default settings (tabs) in projects that have no stylua config
        automatic_enable = { exclude = { "stylua" } },
      })

      -- Non-LSP tools: formatters for conform and the linter bashls calls
      local registry = require("mason-registry")
      registry.refresh(function()
        for _, name in ipairs({ "stylua", "prettier", "shellcheck" }) do
          local pkg = registry.get_package(name)
          if not pkg:is_installed() then
            pkg:install()
          end
        end
      end)

      -- Ajuste para lua_ls: que reconozca el global `vim` y no se queje
      vim.lsp.config("lua_ls", {
        settings = {
          Lua = {
            diagnostics = { globals = { "vim" } },
            workspace = { checkThirdParty = false },
            format = { enable = false }, -- stylua via conform
          },
        },
      })

      vim.lsp.config("ansiblels", {
        settings = {
          ansible = { validation = { lint = { enabled = vim.fn.executable("ansible-lint") == 1 } } },
        },
      })

      -- ruff owns imports and lint; pyright only does completion, navigation and types.
      -- typeCheckingMode "off" como Pylance en VS Code; un proyecto puede subirlo en su pyproject.
      -- pyright no busca el .venv por su cuenta: sin él no conoce las librerías del proyecto
      vim.lsp.config("pyright", {
        settings = {
          pyright = { disableOrganizeImports = true },
          python = { analysis = { typeCheckingMode = "off" } },
        },
        on_init = function(client)
          local python = binario_venv("python", client.root_dir)
          if python then
            client.settings = vim.tbl_deep_extend("force", client.settings, { python = { pythonPath = python } })
          end
        end,
      })

      -- El ruff del proyecto, para ver lo mismo que `uv run ruff check`: cada versión
      -- activa reglas distintas por defecto. Sin él, el de mason solo con las clásicas.
      vim.lsp.config("ruff", {
        cmd = function(dispatchers, config)
          local ruff = binario_venv("ruff", config.root_dir) or "ruff"
          return vim.lsp.rpc.start({ ruff, "server" }, dispatchers, { cwd = config.root_dir })
        end,
        before_init = function(params, config)
          if not binario_venv("ruff", config.root_dir) then
            params.initializationOptions = {
              settings = {
                configurationPreference = "filesystemFirst",
                lint = { select = { "E4", "E7", "E9", "F" } },
              },
            }
          end
        end,
      })

      -- Diagnósticos: signos en la columna y virtual text discreto. Los hints
      -- («no se usa») solo atenúan el código, como en VS Code.
      vim.diagnostic.config({
        virtual_text = { prefix = "●", severity = { min = vim.diagnostic.severity.INFO } },
        severity_sort = true,
        signs = {
          severity = { min = vim.diagnostic.severity.INFO },
          text = {
            [vim.diagnostic.severity.ERROR] = "󰅚",
            [vim.diagnostic.severity.WARN] = "󰀪",
            [vim.diagnostic.severity.INFO] = "󰋽",
            [vim.diagnostic.severity.HINT] = "󰌶",
          },
        },
      })

      -- Atajos LSP (solo activos en buffers con un servidor adjunto). Aditivos: no
      -- pisan ninguno de tus mapeos originales.
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("lsp_attach", { clear = true }),
        callback = function(ev)
          -- terraform-ls (<=0.38.x) emite semantic tokens corruptos (deltas
          -- negativos desbordados como uint32) en archivos con heredocs <<-EOT,
          -- y Neovim se queda al 100% de CPU decodificándolos (editor congelado).
          -- Se desactivan: el resaltado de .tf lo da el parser terraform de treesitter.
          local client = vim.lsp.get_client_by_id(ev.data.client_id)
          if client and client.name == "terraformls" then
            client.server_capabilities.semanticTokensProvider = nil
          end
          if client and client.name == "ruff" then
            client.server_capabilities.hoverProvider = false -- pyright's hover is the useful one
          end

          local function m(keys, fn, desc)
            vim.keymap.set("n", keys, fn, { buffer = ev.buf, desc = "LSP: " .. desc })
          end
          -- fzf-lua: jumps directly on a single result, otherwise a filterable list
          m("gd", "<cmd>FzfLua lsp_definitions<CR>", "ir a definición")
          m("gD", vim.lsp.buf.declaration, "ir a declaración")
          m("gr", "<cmd>FzfLua lsp_references<CR>", "referencias")
          m("gi", "<cmd>FzfLua lsp_implementations<CR>", "implementación")
          m("gy", "<cmd>FzfLua lsp_typedefs<CR>", "definición de tipo")
          m("K", vim.lsp.buf.hover, "documentación flotante")
          m("<leader>rn", vim.lsp.buf.rename, "renombrar símbolo")
          m("<leader>ca", vim.lsp.buf.code_action, "acción de código")
          m("<leader>d", vim.diagnostic.open_float, "diagnóstico de la línea")
          m("[d", function()
            vim.diagnostic.jump({ count = -1 })
          end, "diagnóstico anterior")
          m("]d", function()
            vim.diagnostic.jump({ count = 1 })
          end, "diagnóstico siguiente")
          m("<leader>f", function()
            require("conform").format({ async = true })
          end, "formatear buffer")
        end,
      })
    end,
  },
}
