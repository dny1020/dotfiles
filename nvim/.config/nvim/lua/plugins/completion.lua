-- Menú de completado (LSP, rutas, buffer), firma de funciones y cierre de pares.
-- Tab/S-Tab recorren, Enter acepta solo lo seleccionado, C-Space lo abre a mano.
return {
  {
    "saghen/blink.cmp",
    version = "1.*", -- las versiones etiquetadas traen el binario ya compilado
    event = { "InsertEnter", "CmdlineEnter" },
    opts = {
      keymap = {
        preset = "enter",
        ["<Tab>"] = { "select_next", "snippet_forward", "fallback" },
        ["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
      },
      completion = {
        list = { selection = { preselect = false } },
        documentation = { auto_show = true, auto_show_delay_ms = 200 },
        menu = {
          -- Mientras la IA responde (ai.lua) el menú taparía la sugerencia
          auto_show = function()
            return not vim.g.ia_pidiendo
          end,
          draw = { columns = { { "kind_icon" }, { "label", "label_description", gap = 1 }, { "kind" } } },
        },
      },
      signature = { enabled = true },
    },
  },
  { "windwp/nvim-autopairs", event = "InsertEnter", opts = { check_ts = true } },
}
