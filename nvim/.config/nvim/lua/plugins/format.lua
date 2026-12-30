-- Format on save (VS Code formatOnSave + codeActionsOnSave fixAll).
-- Filetypes not listed fall back to the attached LSP server's formatter.
-- Save without formatting: :noautocmd w
local binario_venv = require("config.venv")

local function ruff_del_proyecto(_, ctx)
  return binario_venv("ruff", ctx.dirname) or "ruff"
end

return {
  "stevearc/conform.nvim",
  event = "BufWritePre",
  cmd = "ConformInfo",
  opts = {
    formatters_by_ft = {
      python = { "ruff_fix", "ruff_format" }, -- ordena imports solo si el proyecto activa la regla I
      lua = { "stylua" },
      javascript = { "prettier" },
      javascriptreact = { "prettier" },
      typescript = { "prettier" },
      typescriptreact = { "prettier" },
      css = { "prettier" },
      html = { "prettier" },
      markdown = { "prettier" },
    },
    -- Only reformat with these when the project opts in with its own config;
    -- their defaults (tabs, 80 cols) would rewrite unrelated code.
    formatters = {
      ruff_fix = {
        command = ruff_del_proyecto,
        -- Sin ruff en el proyecto no se sabe qué reglas quiere: solo se formatea
        condition = function(_, ctx)
          return binario_venv("ruff", ctx.dirname) ~= nil
        end,
      },
      ruff_format = { command = ruff_del_proyecto },
      prettier = { require_cwd = true },
      stylua = { require_cwd = true },
    },
    default_format_opts = { lsp_format = "fallback" },
    format_on_save = { timeout_ms = 2000 },
  },
}
