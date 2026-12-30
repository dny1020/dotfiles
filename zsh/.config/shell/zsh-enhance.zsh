# ~/.config/shell/zsh-enhance.zsh
# Autosuggestions + syntax highlighting + fzf + historial.
# Sourceado AL FINAL de .zshrc (syntax-highlighting debe ir el último).
# Cada bloque va con guardia: si el paquete no está, no falla.

# --- Historial (mejoras sobre lo que ya tienes en .zshrc) -------------------
setopt HIST_FIND_NO_DUPS      # al buscar, no repite entradas iguales
setopt HIST_REDUCE_BLANKS     # normaliza espacios al guardar
setopt HIST_VERIFY            # al expandir !! deja editar antes de ejecutar
setopt EXTENDED_HISTORY       # guarda timestamp por comando

# --- ↑/↓ buscan por prefijo --------------------------------------------------
# Escribe "curl" y pulsa ↑ -> recorre SOLO comandos que empiezan por "curl".
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search    # flecha arriba
bindkey '^[[B' down-line-or-beginning-search  # flecha abajo
bindkey '^[OA' up-line-or-beginning-search    # variante (terminal en modo app)
bindkey '^[OB' down-line-or-beginning-search

# Plugins de apt en /usr/share/<plugin>/
_plugin_source() {
  [[ -f "/usr/share/$1/$1.zsh" ]] && source "/usr/share/$1/$1.zsh"
}

# --- fzf-tab: Tab abre una lista filtrable (ramas, carpetas, opciones...) -----
# Va tras compinit y antes de los plugins que envuelven widgets. No está en apt:
# lo clona setup_debian.sh. `**<Tab>` de fzf sigue funcionando.
if command -v fzf >/dev/null && [[ -f ~/.local/share/zsh/fzf-tab/fzf-tab.plugin.zsh ]]; then
  source ~/.local/share/zsh/fzf-tab/fzf-tab.plugin.zsh
  zstyle ':completion:*' menu no                       # el menú lo pone fzf-tab
  zstyle ':completion:*:descriptions' format '[%d]'    # agrupa por tipo; < y > cambian de grupo
  zstyle ':fzf-tab:*' switch-group '<' '>'
  zstyle ':fzf-tab:complete:(cd|__zoxide_z):*' fzf-preview 'eza -1 --color=always $realpath'
fi

# --- zsh-autosuggestions (la sugerencia gris desde historial) ---------------
if _plugin_source zsh-autosuggestions; then
  ZSH_AUTOSUGGEST_STRATEGY=(history completion)  # historial y, si no, completado
  ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'         # gris tenue
  bindkey '^ '  autosuggest-accept               # Ctrl+Espacio acepta entero
  bindkey '^[[C' forward-char                    # -> avanza/acepta letra a letra
fi

# --- fzf: Ctrl-R historial fuzzy, Ctrl-T archivos, Alt-C cd ------------------
if command -v fzf >/dev/null; then
  # Ctrl-T over ripgrep: respects .gitignore, skips .git/node_modules on big repos
  if command -v rg >/dev/null; then
    export FZF_DEFAULT_COMMAND='rg --files --hidden --glob "!.git"'
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
  fi
  source <(fzf --zsh)
fi

# --- zsh-syntax-highlighting (SIEMPRE el último que se sourcea) -------------
_plugin_source zsh-syntax-highlighting

unfunction _plugin_source
