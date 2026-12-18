-- Autocompletado con IA local: texto gris en línea servido por llama-server (:8082).
-- El menú sigue siendo del LSP; la sugerencia solo se ve cuando el menú está cerrado.
local servidor = vim.env.LLAMA_HOST or "http://127.0.0.1:8082"

return {
  "ggml-org/llama.vim",
  event = "InsertEnter",
  init = function()
    vim.g.llama_config = {
      endpoint_fim = servidor .. "/infill",
      enable_at_startup = false, -- lo activa config() solo si el servidor responde
      -- Contexto corto a propósito: en CPU el sufijo se relee en cada pulsación.
      n_prefix = 32,
      n_suffix = 8,
      n_predict = 64,
      ring_n_chunks = 0,
      show_info = 0,
      keymap_fim_accept_full = "<A-y>",
      keymap_fim_accept_line = "<A-l>",
      -- Vacíos: los valores por defecto pisan <C-h>, <C-l>, <Tab> y <Esc>.
      keymap_fim_accept_word = "",
      keymap_fim_trigger = "",
      keymap_fim_next = "",
      keymap_fim_prev = "",
      keymap_inst_trigger = "",
      keymap_inst_rerun = "",
      keymap_inst_continue = "",
      keymap_inst_accept = "",
      keymap_inst_cancel = "",
      keymap_debug_toggle = "",
    }
  end,
  config = function()
    vim.api.nvim_set_hl(0, "llama_hl_fim_hint", { link = "Comment" })

    -- Con el servidor caído cada petición lanza un mensaje que, con cmdheight=0,
    -- pide Enter: se desactiva hasta que vuelva a responder.
    local activo = false
    vim.api.nvim_create_autocmd("InsertEnter", {
      group = vim.api.nvim_create_augroup("llama_si_responde", { clear = true }),
      callback = function()
        vim.system(
          { "curl", "-sf", "--max-time", "1", servidor .. "/health" },
          {},
          vim.schedule_wrap(function(resultado)
            local responde = resultado.code == 0
            if responde ~= activo then
              vim.fn[responde and "llama#enable" or "llama#disable"]()
              activo = responde
              -- Lo tecleado durante la comprobación no disparó ninguna petición.
              if responde and vim.startswith(vim.fn.mode(), "i") then
                vim.fn["llama#fim"](-1, -1, true, {}, true)
              end
            end
          end)
        )
      end,
    })
  end,
}
