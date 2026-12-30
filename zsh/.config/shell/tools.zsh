# ~/.config/shell/tools.zsh
# Herramientas modernas expuestas como ALIAS sobre el comando de siempre:
# no hay nada nuevo que aprender, y si el binario no está, el alias no se crea.
# (Versionado en el repo dotfiles; sourceado desde ~/.zshrc.)

# --- bat reemplaza a cat / fd reemplaza a find -------------------------------
# En Debian los binarios son batcat / fdfind.
# cat → bat con syntax highlight, SIN números ni pager (se comporta como cat).
if command -v batcat >/dev/null; then
  alias bat='batcat'
  alias cat='batcat --style=plain --paging=never'
  # less → bat CON pager (numera + colores); el pager real es `less -RF`
  # (-R respeta colores ANSI, -F sale solo si cabe en una pantalla). Sin recursión:
  # bat lanza el BINARIO `less`, no el alias (los alias no aplican a subprocesos).
  alias less='batcat --style=numbers --paging=always --pager="less -RF"'
fi
command -v fdfind >/dev/null && alias fd='fdfind'
# Same Dracula as nvim and herdr
export BAT_THEME="Dracula"

# --- eza: reemplaza a ls (mismos ls/ll/la), con iconos Nerd Font y git --------
# ¿Demasiados iconos/color? quita --icons o añade --color=never a los alias.
if command -v eza >/dev/null; then
  # Permisos (rwx) en monocromático; el resto (nombres, git, fecha) en Dracula.
  () {
    local morado='38;2;189;147;249' verde='38;2;80;250;123' cian='38;2;139;233;253'
    local amarillo='38;2;241;250;140' naranja='38;2;255;184;108' rosa='38;2;255;121;198'
    local rojo='38;2;255;85;85' gris='38;2;98;114;164'
    local permisos="ur=0:uw=0:ux=0:ue=0:gr=0:gw=0:gx=0:tr=0:tw=0:tx=0:su=0:sf=0:xa=0:xx=0"
    local nombres="di=1;${morado}:ex=1;${verde}:ln=${cian}:lp=${cian}:or=${rojo}:bO=4;${rojo}:pi=${amarillo}:so=${rosa}:bd=${naranja}:cd=${naranja}"
    local tipos="im=${rosa}:vi=${rosa}:mu=${cian}:lo=${cian}:do=${verde}:co=${rojo}:cr=${verde}:tm=${gris}:cm=${naranja}:bu=1;${amarillo}:sc=${amarillo}"
    local detalles="sn=${verde}:sb=${verde}:uu=${amarillo}:un=${naranja}:gu=${amarillo}:gn=${naranja}:da=${gris}"
    local git="ga=${verde}:gm=${naranja}:gd=${rojo}:gv=${cian}:gt=${rosa}:gi=${gris}:gc=${rojo}"
    export EZA_COLORS="${permisos}:${nombres}:${tipos}:${detalles}:${git}"
  }
  alias ls='eza --icons=auto --group-directories-first'
  alias ll='eza -l  --icons=auto --git --group-directories-first --time-style=long-iso'
  alias la='eza -la --icons=auto --git --group-directories-first --time-style=long-iso'
fi

# --- zoxide vive al FINAL de ~/.zshrc (lo exige: debe iniciarse el último) ---

# --- tldr (tealdeer): ejemplos prácticos en vez de man ----------------------
# No es alias de nada (no hay equivalente), pero solo corre cuando lo llamas.
# uso: tldr tar
