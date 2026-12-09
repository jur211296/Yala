# Biblioteca común de captura (se hace `source`). Simulador iPhone 17 Pro, 402×874 pt.
U=${YALA_SIM_UDID:-$(xcrun simctl list devices available | grep -m1 "iPhone 17 Pro (" | grep -oE '[0-9A-F-]{36}')}
S=${YALA_CAPTURA_TMP:-/tmp/yala-captura}
RAW=$S/raw
now() { python3 -c 'import time;print(time.time())'; }
tap() { axe touch -x $1 -y $2 --down --up --delay 0.12 --udid $U >/dev/null 2>&1; sleep ${3:-1.2}; }
tapid() { axe tap --id "$1" --wait-timeout 6 --udid $U >/dev/null 2>&1; sleep ${2:-1.2}; }
swipe() { axe swipe --start-x $1 --start-y $2 --end-x $3 --end-y $4 --duration ${6:-0.5} --udid $U >/dev/null 2>&1; sleep ${5:-1.2}; }
typ() { axe type "$1" --udid $U >/dev/null 2>&1; sleep ${2:-0.6}; }
shot() { xcrun simctl io $U screenshot "$1" >/dev/null 2>&1; }
rec_start() { # rec_start nombre
  REC_NAME=$1; rm -f $RAW/$1.mov
  xcrun simctl io $U recordVideo --codec=h264 --force $RAW/$1.mov >/dev/null 2>&1 &
  REC_PID=$!; sleep 1.5; REC_T0=$(now)
}
rec_stop() {
  sleep 0.3; REC_T1=$(now); kill -INT $REC_PID; wait $REC_PID 2>/dev/null
  python3 -c "print(round($REC_T1-$REC_T0,2))" > $RAW/$REC_NAME.len
  echo "$REC_NAME: $(cat $RAW/$REC_NAME.len) s"
}
# tapi <id> [espera]: resuelve el centro del elemento por accessibilityIdentifier y lo toca con duración
tapi() {
  local xy; xy=$(python3 $(dirname "$0")/ui.py "|$1|" | grep -m1 "|$1|" | sed 's/.*@//')
  [ -z "$xy" ] && { echo "tapi: no veo $1" >&2; return 1; }
  tap ${xy%,*} ${xy#*,} ${2:-1.2}
}
# í con la tecla muerta del teclado físico (distribución latinoamericana del simulador)
ii() { axe key 47 --udid $U >/dev/null 2>&1; sleep 0.15; axe key 12 --udid $U >/dev/null 2>&1; sleep 0.15; }
# guion: pasos de `axe batch` por stdin, en una sola sesión (sin la latencia de ~1,3 s por comando).
#   T x y  = toque con duración · Z s = pausa · W texto = escribir · K n = tecla · A = «@» · I = «í» · SW x1 y1 x2 y2 dur
# El teclado físico del simulador sigue al idioma de la app: en español es el latinoamericano (tilde muerta en la
# tecla 47, «@» con Opción+Q) y en inglés el de EE. UU. (Opción+E y la vocal, «@» directo). Lee $L.
guion() {
  local I_ES='key 47\nsleep 0.12\nkey 12' I_EN='key-combo --modifiers 226 --key 8\nsleep 0.12\nkey 12'
  local A_ES='key-combo --modifiers 226 --key 20' A_EN="type '@'"
  local II=$I_ES AA=$A_ES; [ "${L:-es}" = en ] && { II=$I_EN; AA=$A_EN; }
  sed -E \
    -e 's/^ *T ([0-9]+) ([0-9]+).*/touch -x \1 -y \2 --down --up --delay 0.1/' \
    -e 's/^ *Z ([0-9.]+).*/sleep \1/' \
    -e "s/^ *W (.*)/type '\1'/" \
    -e 's/^ *K ([0-9]+).*/key \1/' \
    -e "s/^ *A *\$/$AA/" \
    -e "s/^ *I *\$/$II/" \
    -e 's/^ *SW ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9.]+).*/swipe --start-x \1 --start-y \2 --end-x \3 --end-y \4 --duration \5/' \
  | grep -v '^ *$' | axe batch --udid $U --stdin ${GUION_OPTS:-} 2>&1 | grep -i "error\|fail" | head -3
}
# yof <id>: la y del centro de un elemento · scrollto <id>: desplaza la lista hasta dejarlo a media pantalla
yof() { python3 $(dirname "$0")/ui.py "|$1|" | grep -m1 "|$1|" | sed 's/.*,//'; }
scrollto() {
  local y i
  for i in 1 2 3 4 5 6 7 8; do
    y=$(yof "$1"); [ -z "$y" ] && return 1
    if [ "$y" -gt 700 ]; then local d=$((y-420)); [ $d -gt 480 ] && d=480
      axe swipe --start-x 200 --start-y 660 --end-x 200 --end-y $((660-d)) --duration 0.8 --udid $U >/dev/null 2>&1; sleep 0.9
    elif [ "$y" -lt 140 ]; then
      axe swipe --start-x 200 --start-y 300 --end-x 200 --end-y 640 --duration 0.8 --udid $U >/dev/null 2>&1; sleep 0.9
    else return 0; fi
  done
}
