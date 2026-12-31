#!/usr/bin/env zsh
# Prueba `ai` con un servidor simulado: comprueba qué se envía al modelo y qué se
# escribe en disco, no la calidad de las respuestas.
repo=${0:A:h:h}
tmp=$(mktemp -d)
cat > $tmp/servidor.py <<'PY'
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer


class Manejador(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        self.send_response(200)
        self.end_headers()

    def do_POST(self):
        cuerpo = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        peticion = cuerpo["messages"][-1]["content"]
        cuerpo["puerto"] = self.server.server_port
        with open(sys.argv[1], "w") as salida:
            json.dump(cuerpo, salida, ensure_ascii=False)
        self.send_response(200)
        if "CORTE" in peticion:
            self.send_header("Content-Length", "99999")
        self.end_headers()
        for trozo in ["```python\n", "print('a", "\\n')\n", "x = y"]:
            self.enviar({"content": trozo}, None)
        if "CORTE" not in peticion:
            self.enviar({}, "length" if "LARGO" in peticion else "stop")

    def enviar(self, delta, fin):
        evento = {"choices": [{"delta": delta, "finish_reason": fin}]}
        self.wfile.write(f"data: {json.dumps(evento)}\n\n".encode())


servidor = HTTPServer(("127.0.0.1", 0), Manejador)
print(servidor.server_port, flush=True)
servidor.serve_forever()
PY
mkfifo $tmp/p1 $tmp/p2
python3 $tmp/servidor.py $tmp/enviado > $tmp/p1 & rapido=$!
python3 $tmp/servidor.py $tmp/enviado > $tmp/p2 & codigo=$!
trap 'kill $rapido $codigo; rm -rf $tmp' EXIT
read puerto_rapido < $tmp/p1; read puerto_codigo < $tmp/p2
unset WSL_DISTRO_NAME
export LLAMA_HOST=http://127.0.0.1:$puerto_rapido LLAMA_CODE_HOST=http://127.0.0.1:$puerto_codigo
source $repo/zsh/.config/shell/ai.zsh

fallos=0
ok() { eval "$2" || { print -u2 "FALLO: $1"; (( fallos++ )); } }
peticion() { jq -r '.messages[-1].content' $tmp/enviado; }
puerto() { jq .puerto $tmp/enviado; }
# llama <argumentos>: sin pipe, como en una terminal
llama() { rm -f $tmp/enviado; ai "$@" < /dev/null > $tmp/salida 2> $tmp/error; estado=$?; }

mkdir $tmp/t; cd $tmp/t
print -r -- $'def f():\n    return zeta' > main.py
print -r -- 'hola' > 'con espacio.txt'
for i in {10..59}; do
  print "10:00:$i sbc app[1]: INFO llamada $i de 10.0.0.$i"
  (( i == 30 )) && print "10:00:30 sbc app[1]: ERROR conexión rechazada"
done > app.log
for i in {1..3}; do cat app.log; done > largo.log

llama qué hace tar -xzf
ok "pregunta corta usa el modelo rápido" '[[ $(puerto) == $puerto_rapido && $(peticion) == "qué hace tar -xzf" ]]'
llama @main.py
ok "lee el archivo con el modelo de código" '[[ $(puerto) == $puerto_codigo && $(peticion) == *"return zeta"*"Busca errores"* ]]'
ok "ruff avisa y llega al modelo" 'grep -q F821 $tmp/error && [[ $(peticion) == *F821* ]]'
llama "@main.py qué devuelve?"
ok "acepta todo entre comillas" '[[ $(peticion) == *"return zeta"*"qué devuelve?" ]]'
llama explica @main.py, por favor
ok "archivo en medio de la frase, con coma" '[[ $(peticion) == *"return zeta"*"explica main.py por favor" ]]'
llama "@con espacio.txt" resume
ok "nombre con espacios" '[[ $(peticion) == *hola*resume ]]'
llama qué hace @property en python
ok "@ que no es archivo sigue siendo texto" '[[ $(peticion) == "qué hace @property en python" && ! -e property ]]'

llama @nuevo.py saluda
ok "crea el archivo sin fences" '[[ $estado == 0 && $(<nuevo.py) == $'"'"'print(\'"'"'a\\n\'"'"')\nx = y'"'"' ]]'
ok "revisa lo que crea" 'grep -q F821 $tmp/error'
llama @main.py @test_main.py escribe pruebas
ok "lee uno y crea otro" '[[ -s test_main.py && $(peticion) == *"return zeta"*"Archivo test_main.py: escribe pruebas" ]]'
ok "no modifica el que lee" '[[ $(<main.py) == *"return zeta" ]]'
llama @web.html una página
ok "html en un solo archivo" '[[ $(peticion) == *"<style>"* ]]'
llama @solo.py
ok "sin petición no crea nada" '[[ $estado == 1 && ! -e $tmp/enviado && ! -e solo.py ]]'
llama @nada/x.py algo
ok "carpeta inexistente" '[[ $estado == 1 && ! -e $tmp/enviado ]]'
for caso in LARGO CORTE; do
  llama @$caso.py $caso
  ok "$caso queda como parcial" '[[ $estado == 1 && ! -e $caso.py && -s $caso.py.parcial ]]'
done

llama @largo.log
ok "el log llega filtrado y sin repetidos" '[[ $(peticion) == *"[x3]"*rechazada* && $(peticion | grep -c rechazada) == 1 && $(peticion | wc -l) -lt 10 ]]'
ok "el log usa el prompt de diagnóstico" 'jq -r ".messages[0].content" $tmp/enviado | grep -q Evidencia'
cat largo.log | ai > /dev/null 2>&1
ok "log por pipe" '[[ $(peticion) == *rechazada* && $(peticion) != *"Busca errores"* ]]'
print -r -- 'diff --git a b' | ai escribe el commit > /dev/null 2>&1
ok "texto por pipe con pregunta va entero" '[[ $(peticion) == "diff --git a b"*"escribe el commit" ]]'
rm $tmp/enviado; : | ai > /dev/null 2>&1
ok "pipe vacío no llama al modelo" '[[ ! -e $tmp/enviado ]]'
print -r -- ${(l:31000::x:)} > grande.txt; llama @grande.txt
ok "demasiado grande no llama al modelo" '[[ $estado == 1 && ! -e $tmp/enviado ]]'
LLAMA_CODE_HOST=http://127.0.0.1:1 llama @main.py
ok "servidor caído lo dice" '[[ $estado == 1 ]] && grep -q "restart llama-code" $tmp/error'

(( fallos )) && exit 1
print "OK: ai lee, crea y diagnostica según lo que recibe"
