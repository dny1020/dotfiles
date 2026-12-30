-- Pestañas de los archivos abiertos, como en VS Code. Clic para cambiar, × para cerrar.

-- :bdelete cierra también la ventana; aquí se conserva y pasa a otro archivo.
local function cerrar_archivo(buf)
  if vim.bo[buf].modified then
    vim.notify("Archivo sin guardar: guarda con <leader>w o descarta con :bd!", vim.log.levels.WARN)
    return
  end
  for _, ventana in ipairs(vim.fn.win_findbuf(buf)) do
    vim.api.nvim_win_call(ventana, function()
      vim.cmd.bprevious()
      if vim.api.nvim_get_current_buf() == buf then
        vim.cmd.enew()
      end
    end)
  end
  vim.cmd.bdelete(buf)
end

return {
  "akinsho/bufferline.nvim",
  event = "VeryLazy",
  keys = {
    { "<C-PageDown>", "<cmd>BufferLineCycleNext<CR>", desc = "Pestaña siguiente" },
    { "<C-PageUp>", "<cmd>BufferLineCyclePrev<CR>", desc = "Pestaña anterior" },
    {
      "<leader>x",
      function()
        if vim.bo.buflisted then
          cerrar_archivo(vim.api.nvim_get_current_buf())
        end
      end,
      desc = "Cerrar pestaña",
    },
  },
  opts = {
    options = {
      show_buffer_icons = false,
      buffer_close_icon = "×",
      close_icon = "×",
      close_command = cerrar_archivo,
      right_mouse_command = cerrar_archivo,
      diagnostics = "nvim_lsp",
      offsets = { { filetype = "NvimTree", text = "Explorador", separator = true } },
    },
  },
}
