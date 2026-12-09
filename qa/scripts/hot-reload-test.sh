#!/usr/bin/env bash
# Banco de scripts/hot-reload/hr.sh (recarga en caliente, adopción 2.3.1, 2026-12-04). Sin simulador
# ni Xcode: carga las funciones de hr.sh con HR_SOURCED=1 y las alimenta con logs y eventos de mentira.
#
#   bash qa/scripts/hot-reload-test.sh
#
# Fija lo que la prueba del 3-dic midió y arregló a mano:
#   1. El acumulado de logs de build: cada log nuevo se ANTEPONE al acumulado y una copia queda en
#      Logs/Build con fecha antigua, fuera de la búsqueda del «último log». Sin él, el motor recompila
#      el módulo entero (153 s) y no carga nada.
#   2. Las señales de `hr.sh wait`: 0 recargó · 1 no compiló o no cargó (dlopen) · 2 timeout ·
#      3 recargó y la app murió · 4 cargó pero 0 símbolos. Antes de las salidas 1, 3 y 4, los tres
#      casos salían como «✓ recargó».
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
HR="$AQUI/../../scripts/hot-reload/hr.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
fallos=0
ok()  { echo "ok   $1"; }
mal() { echo "MAL  $1${2:+ — $2}"; fallos=$((fallos + 1)); }
igual() { if [ "$2" = "$3" ]; then ok "$1"; else mal "$1" "obtuve «${2}», esperaba «${3}»"; fi; }

export HR_STATE="$T/estado" HR_DD="$T/dd" HR_SOURCED=1
# shellcheck source=/dev/null
. "$HR" || { echo "MAL  no se pudo cargar hr.sh"; exit 1; }
set +e

# ── 1. Acumulado de logs ─────────────────────────────────────────────────────
B="$T/dd/Logs/Build"
mkdir -p "$B"
printf 'LOG-A\n' > "$B/a.xcactivitylog"
touch -t 202612010000 "$B/a.xcactivitylog"
archive_log "$T/dd"
igual "primer log: el acumulado es ese log" "$(cat "$HR_STATE/logs-acumulados.xcactivitylog")" "LOG-A"
igual "primer log: copia en Logs/Build" "$(cat "$B/zz-hr-acumulado.xcactivitylog")" "LOG-A"
igual "la copia lleva fecha antigua" "$(date -r "$B/zz-hr-acumulado.xcactivitylog" +%Y)" "2000"

printf 'LOG-B\n' > "$B/b.xcactivitylog"
touch -t 202612020000 "$B/b.xcactivitylog"
archive_log "$T/dd"
igual "segundo log: se antepone al acumulado" "$(tr '\n' ' ' < "$HR_STATE/logs-acumulados.xcactivitylog")" "LOG-B LOG-A "
igual "segundo log: la copia se renueva" "$(tr '\n' ' ' < "$B/zz-hr-acumulado.xcactivitylog")" "LOG-B LOG-A "

# Xcode borra los viejos: el acumulado los conserva aunque ya no estén.
rm -f "$B/a.xcactivitylog"
printf 'LOG-C\n' > "$B/c.xcactivitylog"
touch -t 202612030000 "$B/c.xcactivitylog"
archive_log "$T/dd"
igual "log borrado por Xcode: sigue en el acumulado" "$(tr '\n' ' ' < "$HR_STATE/logs-acumulados.xcactivitylog")" "LOG-C LOG-B LOG-A "

# La copia (fecha 2000, prefijo zz-hr-) nunca cuenta como «último log».
touch "$B/zz-hr-acumulado.xcactivitylog"
archive_log "$T/dd"
igual "la copia no se toma por el último log" "$(head -1 "$HR_STATE/logs-acumulados.xcactivitylog")" "LOG-C"

vacio="$T/dd-vacio"; mkdir -p "$vacio/Logs/Build"
HR_STATE="$T/estado-vacio"; mkdir -p "$HR_STATE"
STATE_ANTES="$STATE"; STATE="$HR_STATE"
archive_log "$vacio"; r=$?
igual "sin logs: no falla" "$r" "0"
igual "sin logs: no crea acumulado" "$([ -f "$STATE/logs-acumulados.xcactivitylog" ] && echo si || echo no)" "no"
STATE="$STATE_ANTES"

# ── 2. Señales de `hr.sh wait` ───────────────────────────────────────────────
F="$T/FXPnLCard.swift"
echo 'struct X {}' > "$F"
mtime=$(python3 -c 'import os,sys; print(os.stat(sys.argv[1]).st_mtime)' "$F")
t=$(python3 -c "print($mtime + 0.2)")
viejo=$(python3 -c "print($mtime - 10)")

# Un pid que seguro está muerto.
sh -c 'exit 0' & muerto=$!; wait "$muerto" 2>/dev/null
vivo=$$

espera() {  # espera <eventos jsonl> <timeout> → imprime «salida|primera línea»
  printf '%s\n' "$1" > "$LOG"
  local out r
  out=$(cmd_wait "$F" "$2" 2>&1); r=$?
  echo "$r|$(echo "$out" | head -1)"
}

r=$(espera "{\"t\":$t,\"event\":\"reloaded\",\"file\":\"FXPnLCard.swift\",\"ms\":1700,\"symbols\":12,\"classes\":0,\"pid\":$vivo}" 5)
igual "salida 0: recargó con símbolos y la app viva" "${r%%|*}" "0"
case "$r" in *"✓ recargó FXPnLCard.swift"*) ok "salida 0: lo dice";; *) mal "salida 0: lo dice" "$r";; esac

r=$(espera "{\"t\":$t,\"event\":\"reloaded\",\"file\":\"FXPnLCard.swift\",\"ms\":1700,\"symbols\":12,\"classes\":0,\"pid\":$muerto}" 5)
igual "salida 3: «Reloaded» con la app muerta" "${r%%|*}" "3"
case "$r" in *"MURIÓ"*) ok "salida 3: lo dice";; *) mal "salida 3: lo dice" "$r";; esac

r=$(espera "{\"t\":$t,\"event\":\"reloaded\",\"file\":\"FXPnLCard.swift\",\"ms\":900,\"symbols\":0,\"classes\":0,\"pid\":$vivo}" 5)
igual "salida 4: cargó con 0 símbolos (otro target)" "${r%%|*}" "4"

r=$(espera "{\"t\":$t,\"event\":\"reloaded\",\"file\":\"FXPnLCard.swift\",\"ms\":900,\"symbols\":0,\"classes\":3,\"pid\":$vivo}" 5)
igual "0 símbolos pero con clases: no es la salida 4" "${r%%|*}" "0"

r=$(espera "{\"t\":$t,\"event\":\"failed\",\"file\":\"FXPnLCard.swift\",\"detail\":\"\"}
{\"t\":$t,\"event\":\"compile_error\",\"file\":\"FXPnLCard.swift\",\"line\":56,\"message\":\"cannot find 'nada' in scope\"}" 5)
igual "salida 1: no compiló" "${r%%|*}" "1"
igual "salida 1: dice archivo:línea" "${r#*|}" "✗ FXPnLCard.swift:56: cannot find 'nada' in scope"

r=$(espera "{\"t\":$t,\"event\":\"failed\",\"file\":\"FXPnLCard.swift\",\"detail\":\"no cargó: dlopen failed: symbol not found\"}" 5)
igual "salida 1: compiló pero dlopen falló" "${r%%|*}" "1"
case "$r" in *"dlopen failed"*) ok "salida 1 (dlopen): lo dice";; *) mal "salida 1 (dlopen): lo dice" "$r";; esac

r=$(espera "{\"t\":$viejo,\"event\":\"reloaded\",\"file\":\"FXPnLCard.swift\",\"ms\":1700,\"symbols\":12,\"classes\":0,\"pid\":$vivo}
{\"t\":$t,\"event\":\"reloaded\",\"file\":\"OtroArchivo.swift\",\"ms\":1700,\"symbols\":12,\"classes\":0,\"pid\":$vivo}" 1)
igual "salida 2: una recarga vieja o de otro archivo no cuenta" "${r%%|*}" "2"

out=$(cmd_wait "$T/no-existe.swift" 1 2>&1); r=$?
igual "archivo que no existe: salida 2" "$r" "2"

echo
if [ "$fallos" -eq 0 ]; then echo "hot-reload-test: todo bien"; else echo "hot-reload-test: $fallos fallo(s)"; fi
exit "$fallos"
