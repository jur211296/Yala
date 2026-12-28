# Piezas comunes de los videos de guía de diciembre (Apple Pay, aviso del banco, correo del banco, Conecta tu IA).
# Se hace `source` después de lib.sh. Graban el esquema **Yala** compilado en Debug (no Yala Dev): las semillas
# `-uitest-*` funcionan igual, pero Ajustes no enseña las filas de desarrollo («Simular Pro», «Recargar datos de
# prueba»), Atajos lista la app como «Yala» y «Tu IA» da la dirección de producción del conector (Yala Dev da la de
# staging). Instalar: `xcodebuild -scheme Yala -configuration Debug …` y `simctl install` del Yala.app de
# Debug-iphonesimulator. Nada de esto toca la cuenta de nadie: el simulador no tiene iCloud y los datos son la semilla.
BID=${YALA_BUNDLE:-com.jurgenschmidt.yala}
UI=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/ui.py
tapi() { local xy; xy=$(python3 $UI "|$1|" | grep -m1 "|$1|" | sed 's/.*@//'); [ -z "$xy" ] && { echo "tapi: no veo $1" >&2; return 1; }; tap ${xy%,*} ${xy#*,} ${2:-1.2}; }
yof() { python3 $UI "|$1|" | grep -m1 "|$1|" | sed 's/.*,//'; }
_esperar_lista() { for i in $(seq 1 40); do axe describe-ui --udid $U 2>/dev/null | grep -q uitest_ready && break; sleep 0.5; done; sleep ${WAIT:-3}; }
# Cierra las apps desde las que se vuelve a Yala: si siguen abiertas, la barra de estado enseña «◀ Safari» o «◀ Atajos».
_sin_migas() { for b in com.apple.mobilesafari com.apple.shortcuts com.jurgenschmidt.yala.dev com.jurgenschmidt.yala; do xcrun simctl terminate $U $b >/dev/null 2>&1; done; sleep 0.8; }
_tema() { [ "$1" = light ] && echo 1 || echo 2; }
# lanzar <light|dark> <flags…>: con -uitest-reset (datos y avance de las guías de cero)
lanzar() { local T=$1; shift; _sin_migas
  xcrun simctl launch $U $BID -uitest -uitest-reset -uitest-skip-onboarding -uitest-pro "$@" -userTheme $(_tema $T) -AppleLanguages "(es)" -AppleLocale es_PE >/dev/null; _esperar_lista; }
# relanzar <light|dark> <flags…>: sin reset. Conserva el avance de una guía y quita la miga «◀ Safari/Atajos» de la barra
# de estado que deja volver desde otra app. La semilla no se duplica (medido: la Bandeja sigue en 3).
relanzar() { local T=$1; shift; _sin_migas
  xcrun simctl launch $U $BID -uitest -uitest-skip-onboarding -uitest-pro "$@" -userTheme $(_tema $T) -AppleLanguages "(es)" -AppleLocale es_PE >/dev/null; _esperar_lista; }
volver_a_yala() { xcrun simctl launch $U $BID >/dev/null; sleep 2.5; }
# aj <id>: baja la lista hasta la fila y la toca (la lista de Ajustes sigue moviéndose tras desplazar: dos pasadas)
aj() { a_la_vista $1; tapi $1 ${2:-2.6}; }
# a_la_vista <id>: solo la deja a media pantalla, para empezar a grabar con la fila ya visible
a_la_vista() { scrollto $1; sleep 2.2; scrollto $1; quieto $1; }
# quieto <id>: espera a que la fila deje de moverse (dos lecturas seguidas con la misma y)
quieto() { local a b i; a=$(yof $1); for i in 1 2 3 4 5 6 7 8; do sleep 0.6; b=$(yof $1); [ -n "$b" ] && [ "$a" = "$b" ] && return 0; a=$b; done; }
paso() { PASO=$1; rec_start $1; }
fin() { rec_stop; shot $G/$PASO.png; }
# aj_hasta <id> <marcador>: como aj, y si la fila tocada no era (se ve el marcador), vuelve atrás y reintenta (3 veces)
aj_hasta() { local i; for i in 1 2 3; do aj $1; python3 $UI "|$2|" | grep -q "|$2|" && return 0; tap 38 100 1.6; done; echo "aj_hasta: no llegué a $2" >&2; return 1; }
# scrollto de lib.sh, pero arrastrando por el borde derecho (x=394, fuera de las tarjetas): su arrastre lento por el
# centro empieza encima de «Etiquetas» en Ajustes y la abre (la trampa de «un arrastre lento sobre una fila la abre»).
scrollto() {
  local y i
  for i in 1 2 3 4 5 6 7 8 9 10; do
    y=$(yof "$1"); [ -z "$y" ] && return 1
    if [ "$y" -gt 700 ]; then local d=$((y-420)); [ $d -gt 480 ] && d=480
      axe swipe --start-x 394 --start-y 660 --end-x 394 --end-y $((660-d)) --duration 0.7 --udid $U >/dev/null 2>&1; sleep 0.9
    elif [ "$y" -lt 140 ]; then
      axe swipe --start-x 394 --start-y 300 --end-x 394 --end-y 640 --duration 0.7 --udid $U >/dev/null 2>&1; sleep 0.9
    else return 0; fi
  done
}
# llevar_a <id> [y] [espera]: arrastres suaves por el borde derecho hasta dejar el elemento a la altura y (180 por defecto).
# La lista monta sus filas al acercarse: si el elemento aún no está en el árbol, baja 360 pt y vuelve a mirar.
llevar_a() { local p y d i
  for i in 1 2 3 4 5 6 7; do p=$(xy "$1"); [ -n "$p" ] && break
    axe swipe --start-x 394 --start-y 700 --end-x 394 --end-y 340 --duration 1.0 --udid $U >/dev/null 2>&1; sleep 0.8; done
  [ -z "$p" ] && { echo "llevar_a: no veo $1" >&2; return 1; }
  # Mide con la lista quieta: medido en pleno frenado, el arrastre se pasaba de largo.
  quieto "$1"; p=$(xy "$1"); y=${p#*,}; d=$((y-${2:-180})); [ $d -gt 520 ] && d=520; [ $d -lt -520 ] && d=-520
  if [ $d -gt 20 ]; then axe swipe --start-x 394 --start-y 720 --end-x 394 --end-y $((720-d)) --duration 1.0 --udid $U >/dev/null 2>&1
  elif [ $d -lt -20 ]; then axe swipe --start-x 394 --start-y 200 --end-x 394 --end-y $((200-d)) --duration 1.0 --udid $U >/dev/null 2>&1; fi
  sleep ${3:-1.2}; }
# xy <id>: centro «x,y» del primer elemento con ese identificador. ui.py corta cada línea a 200 caracteres y un
# elemento de etiqueta larga (los pasos de Avisos del banco) pierde ahí sus coordenadas.
xy() { axe describe-ui --udid $U 2>/dev/null | python3 -c '
import json,sys
want=sys.argv[1]
def walk(n):
    if isinstance(n,list):
        for x in n:
            r=walk(x)
            if r: return r
        return None
    if not isinstance(n,dict): return None
    if (n.get("AXUniqueId") or n.get("AXIdentifier"))==want:
        f=n.get("frame") or {}; return "%d,%d"%(f.get("x",0)+f.get("width",0)/2, f.get("y",0)+f.get("height",0)/2)
    return walk(n.get("children") or [])
try: r=walk(json.load(sys.stdin))
except Exception: r=None
print(r or "")' "$1"; }
yof() { local p; p=$(xy "$1"); [ -n "$p" ] && echo ${p#*,}; }
tapi() { local p; p=$(xy "$1"); [ -z "$p" ] && { echo "tapi: no veo $1" >&2; return 1; }; tap ${p%,*} ${p#*,} ${2:-1.2}; }
# ── Guías de Integraciones (2.4): un paso por pantalla (`IntegracionGuiaView`) ──
# Con `-uitest-integraciones` la página lee sus estados de un almacén aparte, y con `-uitest-integracion-guia-llega` el
# último paso recibe a los 1,5 s el gasto de ejemplo que trae la app y lo celebra.
FLAGS_GUIA=(-uitest-seed realista -uitest-integraciones -uitest-integracion-guia-llega)
# a_integraciones: fuera de cámara, del Panel a Ajustes › Integraciones.
a_integraciones() { tapi profile_avatar 2.4; aj_hasta profile_integraciones integraciones_root; }
# paso_guia <paso<n>-nombre> [id que se toca al llegar]: la pantalla de antes, «Siguiente», la nueva y su botón.
paso_guia() { paso $1; sleep 0.7; tapi integracion_guia_next 2.0; [ -n "$2" ] && tapi $2 1.2; sleep 0.8; fin; }
# paso_final <paso<n>-nombre>: «Listo, a probar», la espera y el primer gasto que llega solo.
paso_final() { paso $1; sleep 0.7; tapi integracion_guia_next 5.2; fin; }
