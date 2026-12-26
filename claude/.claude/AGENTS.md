# Instrucciones de desarrollo

## Principios
- Priorizar simplicidad, legibilidad y mantenibilidad.
- Resolver el problema con la solución más sencilla que sea correcta.
- Evitar sobreingeniería, abstracciones prematuras y duplicación.
- Respetar la arquitectura y las convenciones existentes.
- Realizar cambios mínimos y enfocados en la tarea.

## Código
- Usar español para nombres de variables y funciones.
- Usar funciones por defecto. Crear una clase solo si hay estado compartido entre varias operaciones o si el framework la exige (Pydantic, SQLAlchemy). Nunca clases con un solo método ni jerarquías «por si acaso».
- Preferir funciones pequeñas con responsabilidades claras.
- Evitar comentarios redundantes y docstrings extensos.
- No añadir dependencias sin necesidad justificada.
- No ocultar errores ni introducir manejo de excepciones innecesario.

## Python
- Dependencias y ejecución con `uv` (`uv add`, `uv run`, `uv sync`); nunca `pip install` ni `poetry`.
- Tests solo con `pytest`; lint y formato solo con `ruff`. Ninguna otra herramienta (ni black, isort, flake8, mypy, pyright).

## Verificación
- Añadir o actualizar pruebas cuando corresponda.
- Ejecutar las pruebas y validaciones pertinentes: `verify` en la raíz del proyecto (en Python: `ruff check`, `ruff format --check`, `pytest`).
- No afirmar que algo funciona sin haberlo verificado.
- Informar brevemente los cambios y las verificaciones realizadas.

## Trabajo con doction y otros agentes
- doction es la wiki compartida, por MCP. Workspaces: `personal` (homelab, dotfiles, proyectos propios), `work` (empresa), `bussisnes` (negocio) y `agente` (memoria del agente de la Raspberry; no escribir).
- El `AGENTS.md` o `CLAUDE.md` de cada repo indica su workspace y su página de proyecto. Si falta y hace falta, preguntar.
- Elegir el nivel según el cambio:
  - Pequeño y fácil de revertir: hacerlo directamente, sin páginas.
  - Normal: un agente lo hace y otro revisa el commit.
  - Arquitectura, datos, seguridad o clientes: método completo, en la página `metodo-de-trabajo-con-agentes` de `personal`.
- «Propón X»: escribir la decisión en borrador en doction, sin tocar código.
- «Revisa X»: buscar la decisión o el commit y escribir la revisión en una página aparte, sin editar lo revisado. Terminar con «aprobar», «cambiar» o «rechazar».
- Ningún agente aprueba decisiones ni revisa su propio trabajo. Solo cuenta la revisión de Danilo desde la web.
- Escribir en doction solo si Danilo lo pide. Usar el servidor MCP `doction` con el token propio de este agente y equipo, nunca el de otro.
- No pasar contenido de `work` a otros workspaces ni a repos públicos, y nunca escribir secretos.
