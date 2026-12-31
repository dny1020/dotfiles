# ~/.config/shell/ai.zsh
# Copiloto local con llama.cpp, para tareas pequeñas. Dos atajos: `ai` y `cmd`.
# Dos servidores, ambos --user:
#   llama-server (8082) qwen2.5-coder-1.5b: preguntas cortas, `cmd` y FIM de nvim.
#   llama-code   (8083) qwen3.5-4b: archivos, logs y errores. Lento pero fiable.
# Cambia con export LLAMA_HOST, LLAMA_CODE_HOST o AI_MODEL.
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
: ${LLAMA_CODE_HOST:=http://127.0.0.1:8083}

if [[ -x "$HOME/llama.cpp/build/bin/llama-server" ]] || curl -s --max-time 3 "$LLAMA_HOST/v1/models" >/dev/null 2>&1; then

  # _ai_mensajes <system> [ejemplos "petición => respuesta", uno por línea]
  _ai_mensajes() {
    jq -nc --arg s "$1" --arg e "$2" '[{role:"system",content:$s}]
      + [$e | split("\n")[] | select(. != "") | split(" => ") | map(gsub("\\\\n"; "\n")) | {role:"user",content:.[0]}, {role:"assistant",content:.[1]}]'
  }

  # _ai_stream <host> <mensajes JSON> <max_tokens> [stop]: escribe la respuesta según
  # se genera. Falla si se corta por longitud o por conexión.
  _ai_stream() {
    setopt localoptions pipefail
    if ! curl -sf --max-time 2 "$1/health" >/dev/null; then
      local servicio=llama-server
      [[ "$1" == "$LLAMA_CODE_HOST" ]] && servicio=llama-code
      echo "ai: el modelo no responde. Prueba: systemctl --user restart $servicio" >&2
      return 1
    fi
    jq -n --arg m "$AI_MODEL" --argjson mensajes "$2" --argjson mx "$3" --arg fin "$4" \
        '{model:$m, messages:$mensajes, stream:true, temperature:0.2, max_tokens:$mx, stop:[$fin | select(. != "")]}' \
      | curl -sSfN --max-time 1800 "$1/v1/chat/completions" -H "Content-Type: application/json" -d @- \
      | sed -un 's/^data: {/{/p' \
      | jq --unbuffered -j '.choices[0] | (.delta.content // empty), (select(.finish_reason == "length") | "\nRespuesta cortada por longitud.\n" | halt_error(2))'
  }

  # _ai_responder <host> <max_tokens> <mensajes previos> <petición>: a pantalla
  _ai_responder() {
    _ai_stream "$1" "$(jq -c --arg p "$4" '. + [{role:"user",content:$p}]' <<< "$3")" "$2"
    local estado=$?
    echo
    return $estado
  }

  # --- prompts: `ai` elige uno según lo que recibe -----------------------------
  _ai_system="Eres un asistente de terminal en Linux (WSL Debian) para alguien que trabaja en telefonía VoIP (SIP, SBC es Session Border Controller), backend en Python y DevOps. Respondes en texto plano, sin markdown ni listas numeradas, en máximo 3-4 líneas. Directo y práctico, sin rodeos."

  _ai_revisar_system="Ayudas con el código o texto que recibes. Respondes en español, breve y sin tablas. Te basas solo en lo que ves: si algo está bien o no lo sabes, lo dices. Si propones un cambio, citas la línea original y escribes la línea corregida; no repites el archivo entero."
  _ai_revisar_peticion="Busca errores de lógica que den fallos o resultados incorrectos: parámetros, índices, condiciones, comparaciones con la cantidad equivocada y casos límite. La comprobación automática, si aparece, ya la he visto: no la repitas. Antes de señalar algo, comprueba que el código no lo valide ya en otra línea. Da solo el error más claro, o di que no ves ninguno; no rellenes. Indica la línea original, el problema en una frase y la línea corregida."

  _ai_code_system="Eres un programador experto. Entregas un único archivo completo y funcional, en un solo bloque de código y sin explicaciones. Implementas todo lo que se pide, sin omitir partes. Código sin comentarios y con sangría de dos espacios, salvo Python, con cuatro. Para contraseñas y tokens usas un generador criptográfico (en Python, secrets), nunca random."
  # En HTML hay que repetir la regla al final de la petición: si no, el modelo enlaza
  # styles.css y script.js, que no existen.
  _ai_code_html="Un solo archivo completo: escribe todo el CSS en <style> dentro de <head> y todo el JavaScript en <script> al final de <body>."
  _ai_code_ejemplos='página html con un botón que saluda => ```html\n<!DOCTYPE html>\n<html lang="es">\n<head>\n<meta charset="UTF-8">\n<title>Saludo</title>\n<style>\nbutton { padding: 1rem; transition: transform .2s; }\nbutton:hover { transform: scale(1.05); }\n</style>\n</head>\n<body>\n<button id="saludo">Saludar</button>\n<script>\ndocument.getElementById("saludo").onclick = function () { alert("Hola"); };\n</script>\n</body>\n</html>\n```
script de python que cuente las líneas de un archivo => ```python\nimport sys\n\nwith open(sys.argv[1]) as archivo:\n    print(sum(1 for _ in archivo))\n```'
  _ai_texto_system="Escribes el contenido completo de un archivo de texto o Markdown, en español. Entregas solo el contenido, sin comentarios previos ni finales."

  _ai_log_patron='error|fatal|critical|panic|exception|traceback|fail|timeout|timed out|refused|denied|unreachable|killed|segfault|no space|SIP/2\.0 [456][0-9][0-9]|" 5[0-9][0-9] '
  _ai_log_system="Diagnosticas logs de servidores Linux, VoIP y aplicaciones. Respondes en español, en texto plano, con cuatro líneas: Error, Causa, Evidencia y Comprobar. Evidencia es una línea copiada del log. Comprobar es un solo comando que no modifica nada. Buscas el error que origina los demás. Si el log no basta para saber la causa, lo dices."
  _ai_log_ejemplos='app[812]: INFO escuchando en :8000\napp[812]: ERROR redis.exceptions.ConnectionError: Error 111 connecting to localhost:6379. Connection refused.\n[x14] app[812]: ERROR no se pudo leer la sesión => Error: la aplicación no puede leer las sesiones.\nCausa: Redis no acepta conexiones en localhost:6379; probablemente está detenido.\nEvidencia: ERROR redis.exceptions.ConnectionError: Error 111 connecting to localhost:6379. Connection refused.\nComprobar: systemctl status redis-server'

  # Deja los errores con contexto (o el final, si no hay), en el orden de su última
  # aparición y con [xN] en las líneas que solo cambian en números.
  _ai_log_filtrar() {
    local texto=$(sed -E $'s/\x1b\\[[0-9;]*[A-Za-z]//g; s/\r$//')
    local errores
    # Lo corto va entero: filtrarlo quitaría contexto sin ahorrar tiempo.
    (( ${#texto} <= 3000 )) && errores=$texto || errores=$(command grep -aiE -B2 -A3 --no-group-separator -- "$_ai_log_patron" <<< "$texto")
    [[ -z "$errores" ]] && errores=$(tail -n 40 <<< "$texto")
    awk '{ clave = $0; gsub(/[0-9][0-9a-f]*/, "#", clave); gsub(/[a-f]+#/, "#", clave); veces[clave]++; ultima[clave] = NR; linea[NR] = $0; claves[NR] = clave }
      END { for (n = 1; n <= NR; n++) if (ultima[claves[n]] == n) print (veces[claves[n]] > 1 ? "[x" veces[claves[n]] "] " : "") substr(linea[n], 1, 400) }' <<< "$errores" \
      | tail -c 3000
  }

  # Con marcas de hora en casi todas las primeras líneas, es un log.
  _ai_es_log() {
    local -i total=$(head -n 20 <<< "$1" | wc -l) con_hora=$(head -n 20 <<< "$1" | command grep -cE '[0-9]{2}:[0-9]{2}:[0-9]{2}')
    (( total > 2 && con_hora * 2 > total ))
  }

  # Revisión inmediata y exacta, sin modelo: ve lo que el modelo puede pasar por alto.
  _ai_comprobar() {
    case "$1" in
      *.py) uvx -q ruff check --isolated --no-cache --quiet --output-format concise --select E9,F,S311 "$1" 2>/dev/null ;;
      *.sh|*.bash) bash -n "$1" ;;
      *.zsh) zsh -n "$1" ;;
      *.js|*.mjs) (( $+commands[node] )) && node --check "$1" 2>&1 | head -n 5 ;;
      *.json) jq empty "$1" ;;
    esac 2>&1
  }

  _ai_ayuda() {
    command cat <<'AYUDA'
ai <pregunta>                     respuesta rápida
ai @main.py [pregunta]            lee el archivo; sin pregunta, busca errores
ai @nuevo.py <qué debe hacer>     si no existe, lo crea (nunca modifica uno existente)
ai @main.py @test.py <petición>   lee uno y crea el otro
<comando> 2>&1 | ai [pregunta]    explica un error o un log
ai                                pegar un error: Enter y Ctrl+D al final
cmd <lo que quieres hacer>        deja el comando en el prompt, sin ejecutarlo

Usa comillas si el texto lleva ' " $ & | ; < > o paréntesis.
AYUDA
  }

  # _ai_crear <archivo> <petición> [contexto]
  _ai_crear() {
    setopt localoptions pipefail
    local archivo=$1 peticion="Archivo ${1:t}: $2" previos fin=$'\n```\n' avisos
    [[ -n "$3" ]] && peticion="$3"$'\n\n'"$peticion"
    if [[ "$archivo" == *.(md|txt) ]]; then
      previos=$(_ai_mensajes "$_ai_texto_system") fin=""
    else
      previos=$(_ai_mensajes "$_ai_code_system" "$_ai_code_ejemplos")
      [[ "$archivo" == *.(html|htm) ]] && peticion+=$'\n\n'"$_ai_code_html"
    fi
    echo "ai: $archivo no existe: lo voy a crear (Ctrl+C para cancelar)" >&2
    _ai_stream "$LLAMA_CODE_HOST" "$(jq -c --arg p "$peticion" '. + [{role:"user",content:$p}]' <<< "$previos")" 8192 "$fin" \
      | if [[ -n "$fin" ]]; then sed -u -e '/^```/d' -e '$a\'; else sed -u '$a\'; fi \
      | tee "$archivo.parcial"
    if (( $? )) || [[ ! -s "$archivo.parcial" ]]; then
      echo "ai: generación incompleta; lo que haya está en $archivo.parcial" >&2
      return 1
    fi
    mv -n "$archivo.parcial" "$archivo" || return
    echo "ai: guardado en $archivo" >&2
    avisos=$(_ai_comprobar "$archivo")
    [[ -z "$avisos" ]] || printf 'ai: revisa esto antes de usarlo:\n%s\n' "$avisos" >&2
  }

  # --- ai: pregunta, revisa, diagnostica o crea, según lo que reciba -----------
  function ai {
    [[ "$1" == (-h|--help) ]] && { _ai_ayuda; return; }

    # Una @ al principio nombra un archivo que se lee o, si no existe, se crea.
    # Entre el texto solo cuenta si existe: así «@property» sigue siendo texto.
    local -a leer texto
    local nuevo="" palabra ruta parte
    for parte in "$@"; do
      if [[ "$parte" == @* && -f "${parte#@}" ]]; then leer+=("${parte#@}"); continue; fi
      if [[ "$parte" != *@* ]]; then texto+=("$parte"); continue; fi
      for palabra in ${=parte}; do
        ruta=${${palabra#@}/#\~\//$HOME/}
        [[ -e "$ruta" ]] || ruta=${ruta%[?,.;:!]}
        if [[ "$palabra" != @?* ]]; then
          texto+=("$palabra")
        elif [[ -f "$ruta" ]]; then
          leer+=("$ruta")
          (( ${#texto} )) && texto+=("${ruta:t}")
        elif [[ -d "$ruta" ]]; then
          echo "ai: $ruta es una carpeta; indica un archivo." >&2; return 1
        elif (( ! ${#texto} )) && [[ "$ruta" == *[./]* ]]; then
          [[ -n "$nuevo" ]] && { echo "ai: solo puedo crear un archivo a la vez, y no existen $nuevo ni $ruta." >&2; return 1; }
          [[ -d "${ruta:h}" ]] || { echo "ai: no existe la carpeta ${ruta:h}" >&2; return 1; }
          nuevo=$ruta
        else
          [[ "$ruta" == *[./]* ]] && echo "ai: $ruta no existe; lo trato como texto (para crearlo, ponlo al principio)." >&2
          texto+=("$palabra")
        fi
      done
    done

    local pregunta="${texto[*]}" entrada="" contexto="" contenido avisos archivo es_log=""
    [[ -n "$nuevo" && -z "$pregunta" ]] && { echo "ai: $nuevo no existe. Para crearlo, di qué debe hacer: ai @$nuevo <petición>" >&2; return 1; }

    if [[ -p /dev/stdin || -f /dev/stdin ]]; then
      entrada=$(</dev/stdin)
      if [[ -z "${entrada//[[:space:]]/}" ]]; then
        [[ -z "$pregunta" ]] && { echo "ai: no llegó ningún texto por el pipe." >&2; return 1; }
        entrada=""
      fi
    elif (( ! $# )); then
      echo "Pega el error o el log, pulsa Enter y Ctrl+D (ai -h: ayuda):" >&2
      entrada=$(command cat)
      [[ -z "${entrada//[[:space:]]/}" ]] && return 1
    fi

    for archivo in "${leer[@]}"; do
      command grep -qI . "$archivo" || { echo "ai: $archivo está vacío o no es de texto." >&2; return 1; }
      # Un log puede pesar gigas: solo se lee el final.
      contenido=$(tail -c 5000000 "$archivo")
      if [[ "$archivo" == *.log* ]] || _ai_es_log "$contenido"; then
        es_log=1
        contexto+="$(_ai_log_filtrar <<< "$contenido")"$'\n'
        continue
      fi
      avisos=$(_ai_comprobar "$archivo")
      [[ -n "$avisos" ]] && printf 'Comprobación automática:\n%s\n\n' "$avisos" >&2
      contexto+="Archivo ${archivo:t}:"$'\n```\n'"$contenido"$'\n```\n'"${avisos:+Comprobación automática: $avisos$'\n'}"
    done
    if [[ -n "$entrada" ]]; then
      if [[ -z "$pregunta$leer" ]] || _ai_es_log "$entrada"; then
        es_log=1
        entrada=$(_ai_log_filtrar <<< "$entrada")
      fi
      contexto+="$entrada"$'\n'
    fi

    if [[ -z "$contexto$nuevo" ]]; then
      _ai_responder "$LLAMA_HOST" 300 "$(_ai_mensajes "$_ai_system")" "$pregunta"
      return
    fi
    # Más de ~10 000 tokens no deja sitio para la respuesta en los 16k de contexto.
    if (( ${#contexto} > 30000 )); then
      echo "ai: son ${#contexto} caracteres y el máximo es 30000. Pasa solo una parte: sed -n '1,200p' archivo | ai <pregunta>" >&2
      return 1
    fi
    (( ${#contexto} > 200 )) && echo "ai: leyendo ${#contexto} caracteres, unos $(( ${#contexto} / 45 + 5 )) s antes de responder…" >&2

    if [[ -n "$nuevo" ]]; then
      _ai_crear "$nuevo" "$pregunta" "$contexto"
    elif [[ -n "$es_log" && -z "$pregunta" ]]; then
      _ai_responder "$LLAMA_CODE_HOST" 400 "$(_ai_mensajes "$_ai_log_system" "$_ai_log_ejemplos")" "$contexto"
    else
      _ai_responder "$LLAMA_CODE_HOST" 1500 "$(_ai_mensajes "$_ai_revisar_system")" "$contexto"$'\n'"${pregunta:-$_ai_revisar_peticion}"
    fi
  }

  # Sin noglob, «ai qué hace esto?» falla porque zsh busca archivos que encajen.
  alias ai='noglob ai' cmd='noglob cmd'
  _ai_completar() { compset -P '@' && _files }
  (( $+functions[compdef] )) && compdef _ai_completar ai

  # --- cmd: de lenguaje natural a un comando -----------------------------------
  # _ai_cmdgen <petición>: genera UNA línea.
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
    jq -n --arg m "$AI_MODEL" --argjson previos "$(_ai_mensajes "$_ai_cmd_system" "$_ai_cmd_ejemplos")" --arg p "$*" \
        '{model:$m, messages:($previos + [{role:"user",content:$p}]), temperature:0, max_tokens:64}' \
      | curl -sSf --max-time 60 "$LLAMA_HOST/v1/chat/completions" -H "Content-Type: application/json" -d @- \
      | jq -r '.choices[0].message.content // empty' \
      | sed '/^[[:space:]]*```/d; s/`//g; /^[[:space:]]*$/d' | head -n 1
  }

  # --- cmd: genera un comando y lo DEJA en el prompt para que tú lo revises ----
  #     (nunca se auto-ejecuta: aparece editable, pulsa Enter si te convence)
  function cmd {
    [[ -z "$*" ]] && { echo "uso: cmd <lo que quieres hacer>"; return 1; }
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

fi
