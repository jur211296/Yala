#!/bin/bash
# Recarga en caliente de Yala en el simulador — PRUEBA (encargo 2026-12-03).
#
# Nada de esto toca Yala.xcodeproj: las banderas van por línea de comandos y el
# motor llega en un dylib aparte, inyectado al lanzar. Borrar scripts/hot-reload/
# no deja rastro en el proyecto.
#
#   hr.sh shim                 compila el dylib (InjectionLite fijado + shim)
#   hr.sh build [--plano]      compila Yala Dev para simulador (con banderas;
#                              --plano = build normal, para comparar)
#   hr.sh launch [args app…]   instala, lanza con el dylib, espera a que vigile
#                              y calienta (el motor pierde el primer guardado)
#   hr.sh wait <fichero> [s]   bloquea hasta la recarga de ESE fichero posterior
#                              a su mtime: 0 recargó · 1 no compiló · 2 timeout
#                              · 3 recargó pero la app murió al repintar
#                              · 4 cargó pero no cambió nada (otro target)
#   hr.sh stop                 cierra la app y deja el simulador como estaba
#
# Variables: HR_SIM (UDID; por defecto el iPhone 17 Pro arrancado o el primero),
# HR_DD (DerivedData), HR_REFRESH (layout|traits|reroot|none), HR_PILL (0/1).
set -euo pipefail

ROOT="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
NAME="$(basename "$ROOT")"
HERE="$ROOT/scripts/hot-reload"
STATE="${HR_STATE:-$HOME/Library/Caches/yala-hotreload/$NAME}"
DD="${HR_DD:-$STATE/dd}"
SPM="${HR_SPM:-$HOME/Library/Caches/yala-hotreload/spm}"
SHIM_DD="$STATE/shim-dd"
SHIM="$SHIM_DD/Build/Products/Debug-iphonesimulator/PackageFrameworks/YalaHotReload.framework/YalaHotReload"
LOG="$STATE/events.jsonl"
BUNDLE="${HR_BUNDLE:-com.jurgenschmidt.yala.dev}"
mkdir -p "$STATE"

sim() {
  if [ -n "${HR_SIM:-}" ]; then echo "$HR_SIM"; return; fi
  local booted
  booted=$(xcrun simctl list devices booted -j | python3 -c 'import json,sys
d=json.load(sys.stdin)["devices"]
print(next((x["udid"] for v in d.values() for x in v if x["name"]=="iPhone 17 Pro"),""))')
  if [ -n "$booted" ]; then echo "$booted"; return; fi
  xcrun simctl list devices available -j | python3 -c 'import json,sys
d=json.load(sys.stdin)["devices"]
print(next(x["udid"] for v in d.values() for x in v if x["name"]=="iPhone 17 Pro"))'
}

app_path() { echo "$DD/Build/Products/Debug-Dev-iphonesimulator/Yala.app"; }

cmd_shim() {
  if [ -f "$SHIM" ] && [ -z "$(find "$HERE/shim" -newer "$SHIM" -type f -not -path '*/.build/*' 2>/dev/null)" ]; then
    echo "shim al día: $SHIM"; return
  fi
  (cd "$HERE/shim" && xcodebuild -scheme YalaHotReload -destination 'generic/platform=iOS Simulator' \
     -configuration Debug -derivedDataPath "$SHIM_DD" -clonedSourcePackagesDirPath "$SPM/shim" build \
     -quiet 2>&1 | grep -E 'error|BUILD' || true)
  [ -f "$SHIM" ] || { echo "✗ el shim no compiló" >&2; exit 1; }
  echo "shim: $SHIM"
}

cmd_build() {
  local flags=(OTHER_LDFLAGS='$(inherited) -Xlinker -interposable'
               EMIT_FRONTEND_COMMAND_LINES=YES
               COMPILATION_CACHE_ENABLE_CACHING=NO)
  local dd="$DD" result="$STATE/build-$(date +%s).xcresult"
  if [ "${1:-}" = "--plano" ]; then flags=(); dd="${HR_DD_PLANO:-$STATE/dd-plano}"; fi
  local t0=$SECONDS
  xcodebuild -project "$ROOT/Yala.xcodeproj" -scheme "Yala Dev" -configuration Debug-Dev \
    -destination "id=$(sim)" -derivedDataPath "$dd" -clonedSourcePackagesDirPath "$SPM/yala" \
    -resultBundlePath "$result" ${flags[@]+"${flags[@]}"} build -quiet 2>&1 \
    | grep -E ' error: |BUILD (SUCCEEDED|FAILED)' | head -20 || true
  echo "build: $((SECONDS - t0)) s · $dd"
  rm -rf "$result"
  [ "${1:-}" = "--plano" ] || archive_log "$dd"
}

# Xcode solo guarda los últimos logs de build, y un build incremental solo trae
# los comandos de lo que recompiló. Sin el comando de un archivo, InjectionLite
# cae a recompilar el módulo entero (minutos). Por eso cada log nuevo se antepone
# a un archivo acumulado fuera de DerivedData, y una copia con fecha antigua se
# deja en Logs/Build: el motor la mira la última, solo si no encuentra nada más nuevo.
archive_log() {
  local dd="$1" last arch="$STATE/logs-acumulados.xcactivitylog"
  last=$(ls -t "$dd"/Logs/Build/*.xcactivitylog 2>/dev/null | grep -v 'zz-hr-' | head -1)
  [ -n "$last" ] || return 0
  if [ -f "$arch" ]; then cat "$last" "$arch" > "$arch.tmp" && mv -f "$arch.tmp" "$arch"; else cp "$last" "$arch"; fi
  cp "$arch" "$dd/Logs/Build/zz-hr-acumulado.xcactivitylog"
  touch -t 200001010000 "$dd/Logs/Build/zz-hr-acumulado.xcactivitylog"
}

ev() { [ -f "$LOG" ] && cat "$LOG" || true; }

cmd_launch() {
  cmd_shim >/dev/null
  local udid app; udid=$(sim); app=$(app_path)
  [ -d "$app" ] || { echo "✗ falta $app: corre 'hr.sh build'" >&2; exit 1; }
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl install "$udid" "$app"
  xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null || true
  : > "$LOG"
  if [ -n "${HR_DETAIL:-}" ]; then export SIMCTL_CHILD_INJECTION_DETAIL=1; fi
  SIMCTL_CHILD_DYLD_INSERT_LIBRARIES="$SHIM" \
  SIMCTL_CHILD_INJECTION_DIRECTORIES="$ROOT,$DD/Logs" \
  SIMCTL_CHILD_YALA_HOTRELOAD_LOG="$LOG" \
  SIMCTL_CHILD_YALA_HOTRELOAD_REFRESH="${HR_REFRESH:-layout}" \
  SIMCTL_CHILD_YALA_HOTRELOAD_PILL="${HR_PILL:-1}" \
    xcrun simctl launch --terminate-running-process "$udid" "$BUNDLE" "$@" >/dev/null
  # Espera a que el motor vigile.
  local i
  for i in $(seq 1 60); do grep -q '"event":"watching"' "$LOG" 2>/dev/null && break; sleep 0.5; done
  grep -q '"event":"watching"' "$LOG" || { echo "✗ el motor no arrancó (¿cargó el dylib?)" >&2; ev | tail -5 >&2; exit 1; }
  # Calentamiento: el primer evento de ficheros solo sirve para retroceder el
  # historial y encontrar el log de build; ese guardado se pierde.
  # (El motor solo atiende eventos «modificado» o «renombrado»: `touch` no vale.)
  echo calentar > "$HERE/.calentar"; sleep 1.5; rm -f "$HERE/.calentar"
  # Y el retroceso no llega a un build de minutos: se le enseña el log de build
  # renombrándolo en su sitio, que es como InjectionLite aprende de dónde sacar los comandos.
  if [ -f "$STATE/logs-acumulados.xcactivitylog" ] && [ ! -f "$DD/Logs/Build/zz-hr-acumulado.xcactivitylog" ]; then
    cp "$STATE/logs-acumulados.xcactivitylog" "$DD/Logs/Build/zz-hr-acumulado.xcactivitylog"
    touch -t 200001010000 "$DD/Logs/Build/zz-hr-acumulado.xcactivitylog"
  fi
  local last; last=$(ls -t "$DD"/Logs/Build/*.xcactivitylog 2>/dev/null | grep -v 'zz-hr-' | head -1)
  [ -n "$last" ] || { echo "✗ no hay log de build en $DD/Logs/Build" >&2; exit 1; }
  cp -p "$last" "$last.hr" && mv -f "$last.hr" "$last"; sleep 1
  echo "vigilando $ROOT · log $LOG"
}

cmd_wait() {
  local file="$1" timeout="${2:-60}"
  [ -f "$file" ] || { echo "✗ no existe $file" >&2; exit 2; }
  local base mtime; base=$(basename "$file")
  mtime=$(python3 -c 'import os,sys; print(os.stat(sys.argv[1]).st_mtime)' "$file")
  python3 - "$LOG" "$base" "$mtime" "$timeout" <<'PY'
import json, sys, time
log, base, mtime, timeout = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4])
deadline = time.time() + timeout
failed_at = None
while time.time() < deadline:
    events = []
    try:
        with open(log) as f:
            for line in f:
                try: events.append(json.loads(line))
                except ValueError: pass
    except FileNotFoundError: pass
    later = [e for e in events if e["t"] >= mtime - 0.05]
    for e in later:
        if e["event"] == "reloaded" and e.get("file") == base:
            # «Recargó» no basta: un cambio en la forma de un tipo (p. ej. un
            # modificador nuevo, que cambia el tipo opaco de `body`) carga bien y
            # tumba la app al repintar. Se comprueba que el proceso sigue vivo.
            import os
            if e.get("symbols") == 0 and not e.get("classes"):
                print(f"✗ {base} compiló y cargó pero no cambió nada en la app (0 símbolos):")
                print("  ¿es de otro target (widgets, Share) o lo compiló con el comando de otro módulo? Reconstruye.")
                sys.exit(4)
            time.sleep(1.5)
            try:
                os.kill(e["pid"], 0)
            except ProcessLookupError:
                print(f"✗ {base} recargó y la app MURIÓ al repintar: cambio no inyectable. Reconstruye.")
                sys.exit(3)
            print(f"✓ recargó {base} en {e['ms']} ms (desde el guardado: {int((e['t']-mtime)*1000)} ms)")
            sys.exit(0)
        if e["event"] == "failed" and e.get("file") == base and failed_at is None:
            failed_at = time.time()
    if failed_at and time.time() - failed_at > 1.0:
        errs = [e for e in later if e["event"] == "compile_error"]
        for e in errs[:5]:
            print(f"✗ {e['file']}:{e['line']}: {e['message']}")
        if not errs:
            det = [e.get("detail", "") for e in later if e["event"] == "failed" and e.get("file") == base]
            print(f"✗ {base} no se recargó: {(det[-1] if det else 'sin detalle')[:200]}")
        sys.exit(1)
    time.sleep(0.1)
warn = [e.get("msg", "") for e in events if e["event"] == "warning"][-3:]
print(f"⏱ sin recarga de {base} en {int(timeout)} s.")
print("  Pista: ¿es un cambio que no se inyecta (forma de un tipo, asset, catálogo, otro target)?")
print("  Reconstruye con 'hr.sh build && hr.sh launch'.")
for w in warn: print("  " + w[:300])
sys.exit(2)
PY
}

cmd_stop() {
  xcrun simctl terminate "$(sim)" "$BUNDLE" 2>/dev/null || true
  echo "app cerrada"
}

# La prueba de shell (qa/scripts/hot-reload-test.sh) carga las funciones sin ejecutar ninguna orden.
[ "${HR_SOURCED:-}" = 1 ] && return 0

case "${1:-}" in
  shim) cmd_shim ;;
  build) shift; cmd_build "$@" ;;
  launch) shift; cmd_launch "$@" ;;
  wait) shift; cmd_wait "$@" ;;
  stop) cmd_stop ;;
  *) sed -n '2,20p' "$0"; exit 64 ;;
esac
