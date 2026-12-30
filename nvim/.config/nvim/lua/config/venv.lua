-- Ruta de un binario dentro del .venv del proyecto, o nil si no lo tiene.
return function(nombre, ruta)
  local venv = vim.fs.find(".venv", { path = ruta, upward = true, type = "directory" })[1]
  local binario = venv and venv .. "/bin/" .. nombre
  return binario and vim.fn.executable(binario) == 1 and binario or nil
end
