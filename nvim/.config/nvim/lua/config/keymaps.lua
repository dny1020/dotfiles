-- Atajos — los mismos que tenías en ~/.vimrc (los de LSP están en lua/plugins/lsp.lua).
-- Explorer (<leader>e) lives in plugins/explorer.lua; grep moved to <leader>/ (plugins/picker.lua)
-- so <leader>g can be the git prefix. :grep still works and fills the quickfix list.
local map = vim.keymap.set

map("n", "<leader>w", "<cmd>w<CR>", { desc = "Guardar" })
map("n", "<leader>h", "<cmd>nohlsearch<CR>", { desc = "Quitar resaltado de búsqueda" })

-- Menú de completado: Tab/S-Tab recorren (o saltan entre campos del snippet),
-- Enter acepta solo si hay algo seleccionado, C-Space lo abre a mano.
local function pum(key, snippet_dir)
  return function()
    if vim.fn.pumvisible() == 1 then
      return key
    elseif vim.snippet.active({ direction = snippet_dir }) then
      return ("<Cmd>lua vim.snippet.jump(%d)<CR>"):format(snippet_dir)
    end
    return snippet_dir == 1 and "<Tab>" or "<S-Tab>"
  end
end

map({ "i", "s" }, "<Tab>", pum("<C-n>", 1), { expr = true, desc = "Completado: siguiente" })
map({ "i", "s" }, "<S-Tab>", pum("<C-p>", -1), { expr = true, desc = "Completado: anterior" })
map("i", "<CR>", function()
  return vim.fn.complete_info({ "selected" }).selected ~= -1 and "<C-y>" or "<CR>"
end, { expr = true, desc = "Completado: aceptar" })
map("i", "<C-Space>", "<C-x><C-o>", { desc = "Completado: LSP" })
