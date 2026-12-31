-- IA local bajo demanda: <A-i> en modo inserción pide una sugerencia (texto gris) a
-- llama-server (:8082). <A-y> la acepta entera, <A-l> solo la primera línea; seguir
-- escribiendo la descarta. El menú del LSP no se toca.
local servidor = vim.env.LLAMA_HOST or "http://127.0.0.1:8082"
local estado_al_pedir

local function estado_actual()
  return { vim.api.nvim_win_get_cursor(0), vim.b.changedtick }
end

local function descartar()
  vim.g.ia_pidiendo = false -- aviso en la barra inferior (ui.lua)
  vim.fn["llama#fim_hide"]()
end

local function pedir_sugerencia()
  if vim.fn["llama#is_fim_hint_shown"]() then
    descartar()
    return
  end
  -- Con el servidor caído la petición lanza un error que pide Enter
  local resultado = vim.system({ "curl", "-sf", "--max-time", "1", servidor .. "/health" }):wait()
  if resultado.code ~= 0 then
    -- schedule: si no, el redibujado de la primera carga del plugin borra el mensaje
    vim.schedule(function()
      vim.notify("IA: llama-server no responde en " .. servidor, vim.log.levels.WARN)
    end)
    return
  end
  require("blink.cmp").hide()
  estado_al_pedir = estado_actual()
  vim.g.ia_pidiendo = true
  require("lualine").refresh()
  vim.fn["llama#fim_inline"](false, false)
end

return {
  "ggml-org/llama.vim",
  keys = { { "<A-i>", pedir_sugerencia, mode = "i", desc = "IA: pedir sugerencia" } },
  init = function()
    vim.g.llama_config = {
      endpoint_fim = servidor .. "/infill",
      enable_at_startup = false, -- se activa en config(), al pulsar <A-i> por primera vez
      auto_fim = false,
      -- Contexto corto a propósito: en CPU, 32/8 líneas tardan 7-9 s y 16/4 unos 4 s.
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
    vim.fn["llama#enable"]()
    -- Sin auto_fim el plugin no retira la sugerencia al escribir
    vim.api.nvim_create_autocmd({ "CursorMovedI", "InsertLeave" }, {
      group = vim.api.nvim_create_augroup("ia_descartar", { clear = true }),
      callback = function(ev)
        -- Neovim puede lanzar CursorMovedI con retraso, sin que nada haya cambiado
        if ev.event == "InsertLeave" or not vim.deep_equal(estado_al_pedir, estado_actual()) then
          descartar()
        end
      end,
    })
  end,
}
