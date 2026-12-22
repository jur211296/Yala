#!/bin/bash
# Banco de `freno-claves.sh` y de cómo lo llama `.claude/settings.json`.
#
# Por qué existe: el filtro anterior estuvo meses puesto sin frenar nada, y nadie lo vio porque un
# freno que no salta no avisa. Se prueba el guion y también su CABLEADO, que es lo que estaba roto.
# Repos desechables bajo TMPDIR y archivos con contenido falso.
#
#   bash qa/scripts/freno-claves-test.sh            # prueba el guion del repo
#   bash qa/scripts/freno-claves-test.sh <otro.sh>  # prueba una variante (mutantes)
set -uo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="${1:-$RAIZ/qa/scripts/freno-claves.sh}"
[ -f "$SCRIPT" ] || { echo "no encuentro el script: $SCRIPT"; exit 1; }
# Corrido desde un hook, git exporta su índice y taparía el de los repos de prueba.
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_PREFIX

BASE_TMP=$(mktemp -d "${TMPDIR:-/tmp}/freno-bench.XXXXXX")
trap 'rm -rf "$BASE_TMP"' EXIT
g() { git -c core.hooksPath=/dev/null -c commit.gpgsign=false "$@"; }

ok=0; ko=0; N=0
t() { # salida esperado descripcion
    if [ "$1" = "$2" ]; then echo "  ✓ $3 → $1"; ok=$((ok+1))
    else echo "  ✘ $3 → $1 (esperado $2)"; ko=$((ko+1)); fi
}
repo() { # deja un repo nuevo, con un commit base, como carpeta actual
    N=$((N+1)); mkdir -p "$BASE_TMP/r$N" && cd "$BASE_TMP/r$N" || exit 1
    g init -q -b main .; git config user.email prueba@example.com; git config user.name Prueba
    echo base > base.txt; g add base.txt; g commit -qm base
}
con() { # ruta → código del guion con ese archivo en el índice
    repo; mkdir -p "$(dirname "$1")"; echo "valor-falso" > "$1"; g add -f -- "$1"
    SALIDA=$(bash "$SCRIPT" 2>&1); COD=$?
}

echo "== Frena"
for f in .env .env.local .env.production Web/.env staging.env cert.pem privada.key AuthKey_FALSA.p8 \
         AuthKey_FALSA.p8.txt distribucion.p12 cert.pfx Secrets.xcconfig Yala/Secrets.xcconfig \
         Secrets.dev.xcconfig gateway/.dev.vars id_ed25519 CERT.PEM "carpeta con espacios/clavé.pem"; do
    con "$f"; t "$COD" 2 "$f"
done
con "Web/.env"; case "$SALIDA" in *"Web/.env"*) t sí sí "el mensaje dice qué archivo es";; *) t no sí "el mensaje dice qué archivo es";; esac

echo "== Deja pasar"
for f in .env.example Web/.env.example .env.local.example .dev.vars.example Secrets.xcconfig.template \
         Secrets.swift Environment.swift env.d.ts KeyStore.swift GoogleCredentialReuseLogic.swift \
         Base.xcconfig api.key.ts docs/como-usar-el.env.md monkey keys.json; do
    con "$f"; t "$COD" 0 "$f"
done

echo "== Lo que mira es el índice"
repo; echo x > .env; bash "$SCRIPT" 2>/dev/null; t $? 0 ".env en el disco pero sin añadir"
repo; echo x > a.swift; echo x > z.txt; echo x > .env; g add -f a.swift .env z.txt
bash "$SCRIPT" 2>/dev/null; t $? 2 ".env entre archivos normales"
repo; echo x > a.pem; g add -f a.pem; g commit -qm "entró antes"; g rm -q a.pem
bash "$SCRIPT" 2>/dev/null; t $? 0 "borrar del repo un .pem que ya estaba"
repo; printf 'uno\ndos\ntres\n' > plantilla.txt; g add plantilla.txt; g commit -qm p; g mv plantilla.txt .env
bash "$SCRIPT" 2>/dev/null; t $? 2 "renombrar un archivo normal a .env"
mkdir -p "$BASE_TMP/suelta"; cd "$BASE_TMP/suelta" || exit 1
GIT_CEILING_DIRECTORIES="$BASE_TMP" bash "$SCRIPT" 2>/dev/null; t $? 0 "fuera de un repo no estorba"

echo "== El cableado de .claude/settings.json"
CABLE=$(python3 -I - "$RAIZ/.claude/settings.json" <<'PY'
import json, sys
for grupo in json.load(open(sys.argv[1], encoding="utf-8"))["hooks"]["PreToolUse"]:
    for h in grupo["hooks"]:
        if "freno-claves.sh" in h["command"]:
            print(grupo.get("matcher", ""), h.get("if", ""), h["command"], sep="\n")
            sys.exit()
PY
)
t "$(sed -n 1p <<< "$CABLE")" "Bash" "matcher es el nombre de la herramienta"
t "$(sed -n 2p <<< "$CABLE")" "Bash(git commit*)" "el filtro por comando va en «if»"
CMD=$(sed -n '3,$p' <<< "$CABLE")
repo; echo x > .env; g add -f .env
CLAUDE_PROJECT_DIR="$RAIZ" bash -c "$CMD" </dev/null 2>/dev/null; t $? 2 "su comando sale con 2, el único código que bloquea"
repo; echo x > a.swift; g add a.swift
CLAUDE_PROJECT_DIR="$RAIZ" bash -c "$CMD" </dev/null 2>/dev/null; t $? 0 "su comando deja pasar un archivo normal"

echo "== El hook de git (.githooks/pre-commit), con commits de verdad"
con_hook() { # repo nuevo que usa los hooks del árbol, como `core.hooksPath` en la máquina
    repo; mkdir -p qa/scripts; cp "$RAIZ/qa/scripts/precommit-gate.sh" qa/scripts/
    g add qa; g commit -qm gate; git config core.hooksPath "$RAIZ/.githooks"; git config commit.gpgsign false
}
quedo() { git log -1 --format=%s; } # el asunto del último commit: dice si el nuevo entró
con_hook; echo x > a.pem; git add -f a.pem && git commit -qm nuevo >/dev/null 2>&1
t "$(quedo)" gate "git add && git commit de un .pem en un solo comando: no entra"
con_hook; echo x > .env; git add -f .env; git commit -qm nuevo >/dev/null 2>&1
t "$(quedo)" gate "commit directo de terminal con .env: no entra"
con_hook; git config core.hooksPath /dev/null; echo x > a.key; git add -f a.key; git commit -qm viejo
git config core.hooksPath "$RAIZ/.githooks"; echo y > a.key; git commit -qam nuevo >/dev/null 2>&1
t "$(quedo)" viejo "commit -a sobre un .key que ya estaba: no entra"
con_hook; echo x > .env.example; git add -f .env.example && git commit -qm nuevo >/dev/null 2>&1
t "$(quedo)" nuevo "un .env.example sí entra (y el repo no trae el guion, como una rama vieja)"
con_hook; echo x > a.swift; git add a.swift; SALIDA=$(git commit -qm nuevo 2>&1)
t "$(quedo)" gate "un .swift sin sello sigue parado"
case "$SALIDA" in *"no consta que haya pasado el gate"*) t gate gate "y lo para el sello del gate, como antes";; *) t otro gate "y lo para el sello del gate, como antes";; esac

echo
echo "RESULTADO: $ok ok · $ko fallos"
[ "$ko" -eq 0 ]
