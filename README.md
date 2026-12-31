# Dotfiles

Configuración para Debian WSL con GNU Stow: zsh, Neovim, terminal y Claude
Code, con IA local opcional mediante llama.cpp. El escritorio de la laptop con
Debian nativo vive en la rama `debian_nativo`.

## Instalación

```bash
git clone --branch debian_wsl <repo> ~/dotfiles
cd ~/dotfiles
sudo bash setup_debian.sh
```

El instalador solo corre en WSL. Instala paquetes sin recomendaciones de apt,
enlaza la configuración y deja zsh como shell. Neovim se descarga del release
oficial en `~/.local/nvim`; sus plugins se sincronizan con `lazy-lock.json`.

| Lista | Cuándo se instala |
|---|---|
| `packages.txt` | Siempre: terminal, desarrollo y compilación de llama.cpp |
| `packages_extras.txt` | Con `--with-extras`: infraestructura, depuración y PHP |

```bash
sudo bash setup_debian.sh --with-extras
```

Los extras incluyen Docker, Ansible, AWS CLI, Terraform, GDB y Valgrind.
Los repos de Docker y HashiCorp solo se añaden con los extras. No se instala
LaTeX ni se eliminan paquetes existentes.

Trabaja y sube los cambios de este equipo en `debian_wsl`. Usa
`git pull --ff-only` antes de editar. Para compartir un cambio con la otra rama,
usa `git cherry-pick <commit>`.

## Configuración

| Paquetes de Stow | Función |
|---|---|
| `zsh`, `herdr` | Shell y multiplexor; herdr arranca si está disponible |
| `nvim` | Editor, LSP, búsqueda, formato y autocompletado |
| `claude` | Instrucciones, agentes, skills y settings de Claude Code |
| `codex` | Las mismas instrucciones globales (`AGENTS.md`) para Codex |
| `llama` | Servicio de usuario `llama-server` |
| `tealdeer`, `scripts` | tldr y comando `verify` |

Los binarios de herdr y llama.cpp se instalan aparte. El prompt usa una Nerd
Font, que se configura en la terminal de Windows. El portapapeles usa `xclip`
(sincronizado por WSLg) y `clip.exe`.

## llama.cpp

Se conserva el servicio en `llama/.config/systemd/user/llama-server.service`.
Espera el binario en `~/llama.cpp/build/bin/llama-server` y el modelo en
`~/models/Qwen2.5-Coder-1.5B-Instruct-Q4_K_M.gguf`. El instalador no descarga
modelos ni activa el servidor automáticamente.

```bash
systemctl --user enable --now llama-server
```

El servicio usa el puerto 8082 para las preguntas cortas de `ai`, para `cmd` y para
el autocompletado de nvim (`Alt+i`). Escucha en `127.0.0.1`; si WSL necesita acceso
por la IP de la VM, configura `LLAMA_BIND=0.0.0.0` en `~/.config/llama-server.env`.
Los clientes admiten `LLAMA_HOST`; los atajos usan `AI_MODEL`.

`llama-code.service` sirve un modelo mayor para archivos, errores y logs (puerto 8083, solo
loopback, `LLAMA_CODE_HOST`). Va a unos 5 tok/s en CPU y libera la RAM tras 5 minutos
sin uso. Espera `~/models/Qwen3.5-4B-Q4_K_M.gguf`, de `unsloth/Qwen3.5-4B-GGUF` en
Hugging Face.

```bash
systemctl --user enable --now llama-code
```

| Escribes | Hace |
|---|---|
| `ai <pregunta>` | Respuesta rápida |
| `ai @main.py [pregunta]` | Lee el archivo; sin pregunta, busca errores |
| `ai @nuevo.py <petición>` | Si no existe, lo crea; nunca modifica uno existente |
| `ai @main.py @test.py <petición>` | Lee uno y crea el otro |
| `<comando> 2>&1 \| ai [pregunta]` | Explica un error o un log |
| `ai` | Pegar un error y terminar con Enter y Ctrl+D |
| `cmd <petición>` | Deja el comando en el prompt, sin ejecutarlo |

Una página web larga tarda más de 10 minutos; si se corta, queda en `<archivo>.parcial`.

## Ajustes locales

No se versionan secretos, credenciales, sesiones ni historial de agentes.
Claude puede usar `~/.claude/CLAUDE.local.md` para contexto de cada equipo.

| Archivo | Uso |
|---|---|
| `~/.zsh_secrets` | Secretos de shell |
| `~/.zshrc.local` | Alias y variables del equipo |
| `~/.config/llama-server.env` | Variables del servidor local |
| `~/.gitconfig` | Identidad y preferencias de Git |
| `~/.config/claude-az.env` | Variables de `claude-az` (Claude Code contra Azure) |
| `~/.config/claude-ntfy-topic` | Topic de ntfy para las notificaciones de Claude Code |

`git/.gitconfig` sirve como referencia y no se enlaza automáticamente.
Los archivos reales que el instalador necesita reemplazar se guardan en
`~/dotfiles_backup`.

## Comprobaciones

```bash
bash scripts/.local/bin/verify
```

Valida la sintaxis de shell, los paquetes del instalador y el formato del diff.
No instala paquetes ni modifica servicios.
