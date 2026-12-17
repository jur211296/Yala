#!/bin/bash
# Envoltorio del compilador de Swift para el job `build` de qa.yml: no emite el módulo de `YalaTests`.
#
#   export SWIFT_DRIVER_SWIFT_FRONTEND_EXEC="$(bash qa/scripts/ci-swift-frontend.sh --espejo DIR)"
#   xcodebuild build-for-testing …
#
# ## Por qué existe (2026-12-16, lote L25)
#
# Compilar un target de Swift son dos cosas: los objetos (`-c`, por lotes) y el módulo
# (`-emit-module`, un solo proceso con TODAS las fuentes), que es lo que lee quien hace `import`.
# A `YalaTests` no lo importa nadie. Y ese proceso crece al cuadrado con las macros: cada `@Test`
# añade un buffer y el compilador los reordena en cada búsqueda. Con ~19 000 macros `@Test`, medido en
# el runner (M1 virtual, 3 núcleos): 6,1 min y hasta 5 GB por tocar UNA prueba; 72 s en la Max.
# Xcode no tiene ajuste para saltárselo.
#
# ## Qué hace
#
# Deja pasar toda invocación tal cual, salvo una: `-emit-module` (sin `-c`) con `-module-name
# YalaTests`. A esa le cambia las fuentes por un fichero vacío, así que el módulo sale vacío y en
# segundos. Los objetos no cambian: cada fichero de prueba se comprueba y se compila entero en su
# lote, y un error de compilación sigue tumbando el build. Lo único que se pierde es poder depurar
# las pruebas con lldb sobre ese build, que en el CI no pasa.
#
# ## Por qué un espejo del toolchain, y no apuntar aquí directamente
#
# El driver de Swift busca cosas al lado del compilador: `libSwiftScan`, los headers de clang, qué opciones
# admite. Apuntándole a este fichero suelto no las encuentra y deja de pedir el `.abi.json`: el build EN FRÍO
# cae con «ZIPFoundation.abi.json couldn't be opened», y uno sobre un DerivedData ya hecho sale verde. `--espejo
# DIR` monta en DIR el toolchain con enlaces al real, salvo `swift-frontend`, que es este script, e imprime
# su ruta. Medido: las órdenes de `swiftc -###` salen idénticas. Al tocar esto, prueba siempre en frío.
#
# Solo para el CI. En local no hace falta y quien depura sí quiere el módulo.
#
# Cambiar este fichero no invalida lo ya compilado (medido: 0 ficheros recompilados).
# Banco: `ci-swift-frontend-test.sh`.
set -u

USR="${YALA_TOOLCHAIN_USR:-$(/usr/bin/xcode-select -p)/Toolchains/XcodeDefault.xctoolchain/usr}"
REAL="$USR/bin/swift-frontend"

if [ "${1:-}" = "--espejo" ]; then
  dir="${2:?uso: ci-swift-frontend.sh --espejo DIR}"
  yo="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
  [ -x "$REAL" ] || { echo "ci-swift-frontend: no encuentro $REAL" >&2; exit 1; }
  mkdir -p "$dir/usr/bin" || exit 1
  for x in "$USR"/*; do [ "${x##*/}" = bin ] || ln -sfn "$x" "$dir/usr/${x##*/}" || exit 1; done
  for x in "$USR"/bin/*; do ln -sfn "$x" "$dir/usr/bin/${x##*/}" || exit 1; done
  ln -sfn "$yo" "$dir/usr/bin/swift-frontend" || exit 1
  echo "$dir/usr/bin/swift-frontend"
  exit 0
fi

emite=""; compila=""; modulo=""; previo=""
for a in "$@"; do
  case "$a" in -emit-module) emite=1 ;; -c) compila=1 ;; esac
  [ "$previo" = "-module-name" ] && modulo="$a"
  previo="$a"
done

if [ -z "$emite" ] || [ -n "$compila" ] || [ "$modulo" != YalaTests ]; then
  exec "$REAL" "$@"
fi

vacio="${TMPDIR:-/tmp}/yala-modulo-de-pruebas-vacio.swift"
# Si no se puede escribir, se emite entero: más lento, nunca roto.
: > "$vacio" 2>/dev/null || exec "$REAL" "$@"

args=(); puesto=""; previo=""
for a in "$@"; do
  if [ "$previo" = "-filelist" ]; then
    # Con muchas fuentes el driver las pasa en una lista en vez de sueltas.
    printf '%s\n' "$vacio" > "$vacio.lista" || exec "$REAL" "$@"
    args+=("$vacio.lista"); puesto=1; previo=""; continue
  fi
  previo="$a"
  case "$a" in
    /*.swift)
      [ -n "$puesto" ] || args+=("$vacio")
      puesto=1; continue ;;
  esac
  args+=("$a")
done
[ -n "$puesto" ] || exec "$REAL" "$@"
exec "$REAL" "${args[@]}"
