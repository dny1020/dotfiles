# ~/.config/shell/ai.zsh
# Copiloto local con llama.cpp. Son funciones (coste de arranque ~0).
# Un solo servidor: qwen2.5-coder-1.5b-instruct (puerto 8082). Hace FIM nativo
# (llama-vscode) y de instruct para los shortcuts de shell (ai/cmd/why/gitai)
# y apps locales de prueba.
# Cambia con export AI_MODEL=otro-modelo o export LLAMA_HOST=otro-puerto.
# (Versionado en el repo dotfiles; sourceado desde ~/.zshrc.)

: ${AI_MODEL:=qwen2.5-coder-1.5b}
# El llama-server directo en WSL2 no escucha en loopback; se usa la IP real.
# Fuera de WSL escucha solo en 127.0.0.1 (ver llama-server.service).
if [[ -n "$WSL_DISTRO_NAME" ]]; then
  : ${LLAMA_HOST:=http://$(hostname -I | awk '{print $1}'):8082}
  # Si alguien exportó 127.0.0.1 manualmente, lo corregimos:
  [[ "$LLAMA_HOST" == *127.0.0.1* ]] && LLAMA_HOST="http://$(hostname -I | awk '{print $1}'):8082"
else
  : ${LLAMA_HOST:=http://127.0.0.1:8082}
fi

if [[ -x "$HOME/llama.cpp/build/bin/llama-server" ]] || curl -s --max-time 3 "$LLAMA_HOST/v1/models" >/dev/null 2>&1; then

  # --- helper interno: manda un prompt al modelo y devuelve solo la respuesta -
  #     Usa la API OpenAI-compatible de llama.cpp (chat/completions para instruct models).
  #     jq extrae choices[0].message.content.
  #     2º arg opcional = temperatura (baja = más determinista, para comandos).
  #     3º arg opcional = max_tokens (default 150; en CPU un budget alto tarda
  #     demasiado para un comando de shell).
  #     4º arg opcional = mensajes previos en JSON; sustituyen al system prompt.
  #     System prompt fijo: sin él el modelo responde en modo "tutorial"
  #     (headers markdown, listas por SO) e ignora instrucciones de brevedad
  #     en el mensaje de usuario, cortándose a medias (finish_reason "length")
  #     antes de llegar al punto.
  _ai_system="Eres un asistente de terminal en Linux (WSL Debian). Respondes en texto plano, sin markdown ni listas numeradas, en máximo 3-4 líneas. Directo y práctico, sin rodeos."

  # _ai_mensajes <system> [ejemplos "petición => respuesta", uno por línea]
  _ai_mensajes() {
    jq -nc --arg s "$1" --arg e "$2" '[{role:"system",content:$s}]
      + [$e | split("\n")[] | select(. != "") | split(" => ") | {role:"user",content:.[0]}, {role:"assistant",content:(.[1] | gsub("\\\\n"; "\n"))}]'
  }

  _ai() {
    local temp=${2:-0.4}
    local tokens=${3:-150}
    local previos=${4:-$(_ai_mensajes "$_ai_system")}
    curl -s --max-time 60 "$LLAMA_HOST/v1/chat/completions" \
      -H "Content-Type: application/json" \
      -d "$(jq -n --arg m "$AI_MODEL" --argjson previos "$previos" --arg p "$1" --argjson t "$temp" --argjson mx "$tokens" \
            '{model:$m, messages:($previos + [{role:"user",content:$p}]), stream:false, temperature:$t, max_tokens:$mx}')" \
      | jq -r '.choices[0].message.content // empty'
  }

  # limpia la respuesta del modelo a UNA línea de comando (quita fences/backticks)
  _ai_oneline() { sed '/^[[:space:]]*```/d; s/`//g; /^[[:space:]]*$/d' | head -1; }

  # --- registro ligero para `why` (una asignación por comando) ----------------
  autoload -Uz add-zsh-hook
  __ai_prev() { __AI_PREV_CMD=$__AI_THIS_CMD; __AI_THIS_CMD=$1 }
  # captura $? y lo RE-PROPAGA con return, para no romper a quien lo lea después (Starship)
  __ai_status() { __AI_LAST_STATUS=$?; return $__AI_LAST_STATUS }
  add-zsh-hook preexec __ai_prev
  precmd_functions=(__ai_status $precmd_functions)  # debe correr ANTES que vcs_info/starship

  # --- ai: pregunta general en la terminal ------------------------------------
  ai() { [[ -n "$*" ]] && _ai "$*" || echo "uso: ai <pregunta>"; }

  # --- explain: explica qué hace un comando (no lo ejecuta) -------------------
  explain() {
    [[ -z "$*" ]] && { echo "uso: explain '<comando>'"; return 1; }
    _ai "En 1-2 oraciones y en prosa (sin listas ni pasos numerados), explica qué hace este comando: $*" 0.3 120
  }

  # genera UNA línea de comando a partir de una descripción en lenguaje natural.
  # Los ejemplos pesan más que las instrucciones en un modelo tan pequeño: si falla
  # en algo que pides a menudo, añade una línea aquí. Pocos: en CPU cada uno se nota.
  _ai_cmd_system="Traduces peticiones a un solo comando de bash para Debian. Respondes únicamente con el comando, en una línea."
  _ai_cmd_ejemplos='archivos .log de más de 100 MB => find . -type f -name "*.log" -size +100M
carpetas que más ocupan aquí => du -h --max-depth=1 . | sort -rh | head
archivos modificados en las últimas 24 horas => find . -type f -mtime -1
qué proceso usa el puerto 5060 => sudo ss -tulpn "sport = :5060"
logs en vivo del servicio de usuario llama-server => journalctl --user -u llama-server -f
contar líneas de los archivos .go => find . -name "*.go" -print0 | xargs -0 cat | wc -l
deshacer el último commit sin perder cambios => git reset --soft HEAD~1
buscar timeout en archivos python => rg -n "timeout" -t py
entrar al contenedor api => docker exec -it api bash'
  _ai_cmdgen() {
    _ai "$*" 0 64 "$(_ai_mensajes "$_ai_cmd_system" "$_ai_cmd_ejemplos")" | _ai_oneline
  }

  # --- cmd: genera un comando y lo DEJA en el prompt para que tú lo revises ----
  #     (nunca se auto-ejecuta: aparece editable, pulsa Enter si te convence)
  cmd() {
    # Atajo compatible con "cmd why" para analizar el último fallo.
    if [[ "$1" == "why" ]]; then
      shift
      why "$@"
      return $?
    fi
    [[ -z "$*" ]] && { echo "uso: cmd '<lo que quieres hacer>' | cmd why"; return 1; }
    local out
    out=$(_ai_cmdgen "$*")
    [[ -n "$out" ]] && print -z "$out"
  }

  # --- Ctrl+X Ctrl+A: escribe en el prompt lo que quieres en lenguaje natural,
  #     pulsa el atajo y el texto se REEMPLAZA por el comando generado.
  #     Editable y nunca se auto-ejecuta: Enter solo si te convence.
  _ai_prompt_to_cmd() {
    [[ -z "$BUFFER" ]] && return
    zle -M "ai: generando comando…"
    local out
    out=$(_ai_cmdgen "$BUFFER")
    zle -M ""
    [[ -n "$out" ]] && { BUFFER=$out; CURSOR=${#BUFFER}; }
    zle redisplay
  }
  zle -N _ai_prompt_to_cmd
  bindkey '^X^A' _ai_prompt_to_cmd
  # Variante para DENTRO de herdr: su prefijo es Ctrl+A y se traga el segundo
  # golpe de ^X^A. Ctrl+X y luego la letra `a` (sin Ctrl) pasa limpio siempre.
  bindkey '^Xa' _ai_prompt_to_cmd

  # --- why: analiza por qué falló el último comando ---------------------------
  #     Sin el mensaje de error el modelo adivina la causa; pásalo siempre que puedas:
  #     why "<error>"   o   why -   (pegar el error y terminar con Ctrl+D)
  _ai_why_system="Explicas errores de terminal en Debian. Los proyectos Python usan uv, nunca pip ni apt. Respondes en español con dos líneas: Causa y Solución, con el comando exacto."
  _ai_why_ejemplos='$ systemctl restart nginx: Access denied (exit 4) => Causa: reiniciar un servicio del sistema requiere permisos de administrador.\nSolución: sudo systemctl restart nginx
$ uv run ruff check: Failed to spawn ruff, No such file or directory (exit 2) => Causa: ruff no está entre las dependencias del proyecto.\nSolución: uv add --dev ruff'
  why() {
    local code=${__AI_LAST_STATUS:-$?} error="$*" salida=""
    [[ -z "$__AI_PREV_CMD" ]] && { echo "No hay comando previo que analizar."; return 1; }
    [[ "$error" == "-" ]] && error=$(cat)
    # Solo el final: ahí suele estar la causa, y en CPU leer más tarda demasiado.
    (( ${#error} > 1500 )) && error=${error[-1500,-1]}
    [[ -n "$error" ]] && salida=$'\n'"$error"
    _ai "\$ $__AI_PREV_CMD$salida"$'\n'"(exit $code)" 0 100 "$(_ai_mensajes "$_ai_why_system" "$_ai_why_ejemplos")"
  }

  # --- gitai: mensaje de commit (Conventional Commits, en inglés) desde el diff
  #     lo deja en el prompt como `git commit -m "..."` para revisar y confirmar
  gitai() {
    local diff msg
    # Prioriza lo 'staged'; recorta el diff (un modelo pequeño se satura con diffs enormes).
    diff=$(git diff --cached --stat 2>/dev/null; git diff --cached 2>/dev/null | head -c 6000)
    [[ -z "${diff//[[:space:]]/}" ]] && diff=$(git diff --stat 2>/dev/null; git diff 2>/dev/null | head -c 6000)
    [[ -z "${diff//[[:space:]]/}" ]] && { echo "No hay cambios para describir (git diff vacío). ¿Hiciste 'git add'?"; return 1; }
    msg=$(_ai "Write a one-line Conventional Commits message in English for this diff: $diff" 0.1 32 | _ai_oneline)
    [[ -n "$msg" ]] && print -z "git commit -m \"${msg//\"/\\\"}\""
  }

fi
