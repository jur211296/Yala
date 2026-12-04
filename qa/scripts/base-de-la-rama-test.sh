#!/usr/bin/env bash
# Banco de qa/scripts/base-de-la-rama.sh y de su uso en `checklist-elegir.py` e
# `interfaz-de-lo-tocado.py` cuando no se les pasa `--base` (2026-12-03). Corre en `coverage-index`.
#
#   bash qa/scripts/base-de-la-rama-test.sh
#
# Monta un `origin` de mentira con las tres ramas de integración como hoy: `2.3` y `2.3.1` salen del
# mismo commit y divergen, y `2.4` lleva todo `2.3.1` más lo suyo. Un lote que nace en `2.3.1` tiene
# que compararse con `2.3.1`: con `2.3` contaría como suyo lo de 2.3.1, que es el hallazgo.
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
unset BASE_RAMA GITHUB_BASE_REF
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$T/gitconfig"
git config --file "$GIT_CONFIG_GLOBAL" user.name Banco
git config --file "$GIT_CONFIG_GLOBAL" user.email banco@example.com
git config --file "$GIT_CONFIG_GLOBAL" init.defaultBranch principal
fallos=0
ok()  { echo "ok   $1"; }
mal() { echo "MAL  $1${2:+ — $2}"; fallos=$((fallos + 1)); }
igual() { if [ "$2" = "$3" ]; then ok "$1"; else mal "$1" "obtuve «${2}», esperaba «${3}»"; fi; }

# El origin: c0 común con los scripts; 2.3 y 2.3.1 divergen; 2.4 = 2.3.1 + lo suyo.
U="$T/origin"
git init -q "$U" && cd "$U" || exit 1
mkdir -p qa/scripts
cp "$AQUI/base-de-la-rama.sh" "$AQUI/checklist-elegir.py" "$AQUI/interfaz-de-lo-tocado.py" qa/scripts/
echo comun > comun.txt
mkdir -p YalaUITests Yala/App
printf 'import XCTest\nfinal class AlgoUITests: XCTestCase { func testA() {} }\n' > YalaUITests/AlgoUITests.swift
git add -A && git commit -qm c0 && git branch -m 2.3
git checkout -qb 2.3.1
for i in 1 2 3; do echo "$i" > "de-231-$i.txt"; git add -A; git commit -qm "2.3.1 $i"; done
git checkout -qb 2.4
echo x > de-24.txt && git add -A && git commit -qm "2.4"
git checkout -q 2.3
echo y > de-23.txt && git add -A && git commit -qm "2.3"
git branch -q otra-rama 2.3.1   # no es de versión: no cuenta

W="$T/lote"
git clone -q "$U" "$W" && cd "$W" || exit 1
B="qa/scripts/base-de-la-rama.sh"

git checkout -qb encargo/lote origin/2.3.1
echo mio > mio.txt && git add -A && git commit -qm "mío"
igual "lote de 2.3.1 → origin/2.3.1" "$(bash "$B")" "origin/2.3.1"
igual "BASE_RAMA manda"              "$(BASE_RAMA=origin/2.4 bash "$B")" "origin/2.4"
igual "GITHUB_BASE_REF en el CI"     "$(GITHUB_BASE_REF=2.4 bash "$B")" "origin/2.4"

# Sin commits propios todavía (recién nacido): gana igual 2.3.1 y no 2.4, que lo contiene.
git checkout -q -b recien origin/2.3.1
igual "recién nacido en 2.3.1 → origin/2.3.1" "$(bash "$B")" "origin/2.3.1"
git checkout -q -b de24 origin/2.4 && echo z > z.txt && git add -A && git commit -qm z
igual "lote de 2.4 → origin/2.4" "$(bash "$B")" "origin/2.4"
git checkout -q -b de23 origin/2.3 && echo w > w.txt && git add -A && git commit -qm w
igual "lote de 2.3 → origin/2.3" "$(bash "$B")" "origin/2.3"

# Los dos selectores, sin --base, comparan con la base real: solo ven mio.txt.
git checkout -q encargo/lote
printf '{"items": []}\n' > "$T/checklist.yaml"
salida=$(python3 -I qa/scripts/checklist-elegir.py --checklist "$T/checklist.yaml" --formato json 2>"$T/err")
r=$(printf '%s' "$salida" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["diff"].split(" (")[0], d["ficheros"])' 2>&1)
igual "checklist-elegir sin --base: base y 1 fichero" "$r" "origin/2.3.1 1"

python3 -I qa/scripts/interfaz-de-lo-tocado.py --formato informe > "$T/ui.out" 2>&1
primera=$(head -1 "$T/ui.out")
case "$primera" in *"origin/2.3.1 (desde"*) ok "interfaz-de-lo-tocado sin --base → origin/2.3.1" ;; *) mal "interfaz-de-lo-tocado sin --base" "$primera" ;; esac
grep -q "1 ficheros tocados" "$T/ui.out" && ok "interfaz-de-lo-tocado: 1 fichero, no los de 2.3.1" || mal "interfaz-de-lo-tocado: 1 fichero" "$(cat "$T/ui.out")"

# Sin ramas de versión: origin/HEAD, con aviso. Sin ninguna: exit 2.
git clone -q "$U" "$T/sin" && cd "$T/sin" || exit 1
for r in 2.3.1 2.4; do git update-ref -d "refs/remotes/origin/$r"; done
git update-ref refs/remotes/origin/principal refs/remotes/origin/2.3
git update-ref -d refs/remotes/origin/2.3
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/principal
igual "sin ramas de versión → origin/HEAD" "$(bash "$B" 2>/dev/null)" "origin/HEAD"
git update-ref -d refs/remotes/origin/HEAD 2>/dev/null; git symbolic-ref -d refs/remotes/origin/HEAD 2>/dev/null
bash "$B" >/dev/null 2>&1; igual "sin nada que proponer → exit 2" "$?" "2"
cd "$T" && bash "$AQUI/base-de-la-rama.sh" >/dev/null 2>&1; igual "fuera de un repo → exit 2" "$?" "2"

[ "$fallos" -eq 0 ] && { echo "base-de-la-rama-test: todo verde"; exit 0; }
echo "base-de-la-rama-test: ${fallos} fallo(s)"; exit 1
