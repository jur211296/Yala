"""Los lugares de la segunda vuelta: los siete del 14-nov y los nuevos, cada uno con su captura y su propuesta.

Cada lugar trae `ov(forma)`: lo que se dibuja encima de la captura, igual para Gota y Moneda salvo la forma. Las
coordenadas van en puntos del iPhone 17 Pro (402 × 874). Las capturas viven en ../img/.
"""
import html

from formas import ACC_NOMBRE, NOMBRE, chispa_svg, demo, insignia, mascota
from piezas import bb, chip, ins, inl, linea, m, tapa
import overlays as O

E = html.escape

ETAPAS = [
    ("llegar", "Llegar", "La primera vez: bienvenida, primeros pasos y permisos."),
    ("registrar", "Registrar", "Cuando apuntas un gasto: a mano, por voz o desde la Bandeja."),
    ("ia", "Yala IA", "Cuando hablas con la IA o creas algo con ella."),
    ("entender", "Entender", "Cuando miras tu dinero: vacíos, estadísticas, presupuestos, hitos."),
    ("pro", "Yala Pro", "La oferta y las funciones Pro."),
    ("grupos", "Grupos", "Crear, invitar, dividir y saldar."),
    ("siempre", "En cualquier pantalla", "Errores, carga y sincronización, y sus ajustes."),
    ("fuera", "Fuera de la app", "Avisos, Live Activity y widget."),
]

OSC = "#060612"


def _txt(t, cls=""):
    return f'<p class="{cls}">{t}</p>'


# ------------------------------------------------------------------ los siete del 14-nov (capturas de la primera vuelta)

def ov_vacios(f):
    return tapa(28, 500, 346, 158, "linear-gradient(#11112a,#0d0d1d)",
                extra='<div class="tapa-in">' + inl(f, "ayuda") + _txt("Aquí verás cómo va tu saldo cuando registres tu primer gasto.")
                + '<span class="chip-ov">Registrar un gasto</span></div>')


def ov_errores(f):
    return tapa(165, 450, 72, 64, "linear-gradient(#0a0929,#070923)") + m(f, "error", 201, 477, 72)


def ov_primero(f):
    return m(f, "primero", 201, 166, 104) + tapa(50, 250, 302, 34, OSC, extra='<div class="tapa-txt">Tu primer registro quedó guardado</div>')


def ov_bandeja(f):
    return tapa(165, 410, 72, 66, OSC) + m(f, "reposo", 201, 441, 76)


def ov_presupuestos(f):
    return tapa(30, 346, 346, 84, "linear-gradient(#1b1b43,#161635)", r=16,
                extra='<div class="tapa-row">' + inl(f, "pasado", "ov-inl sm")
                + '<div><p><b>Movilidad pasó por S/ 3,030.</b> ¿Lo ajustamos o lo dejas así este mes?</p>'
                + '<span class="chip-ov">Ajustar</span> <span class="chip-ov ghost">Dejar así</span></div></div>')


def ov_yalaia(f):
    return tapa(30, 296, 342, 150, OSC, extra='<div class="tapa-in">' + inl(f, "pensando", "ov-inl lg")
                + _txt("Leyendo tus registros de diciembre…", "dim") + '</div>')


def mock_ajustes(f):
    sw = "".join(f'<i style="background:{c}" class="{"on" if i == 0 else ""}"></i>' for i, c in enumerate(
        ["#6063F1", "#FF4FA8", "#00C2CB", "#F5A524", "#FB7185", "#9BD35A"] if f == "gota" else ["#E9B949", "#C3C9D4", "#D9895B", "#00C2CB", "#6063F1", "#FF4FA8"]))
    return f'''<div class="phone mock-aj"><div class="aj-top"><span class="aj-back">‹ Personalización</span><b>Yala IA</b><span></span></div>
<div class="aj-prev">{demo(f, "bienvenida", cls="aj-svg")}<div class="bb sm">Soy Yala IA. Elige cómo me ves y dónde aparezco.</div></div>
<div class="aj-g"><div class="aj-r"><span>Mostrar a Yala IA</span><span class="tg on"></span></div>
<div class="aj-r"><span>Nombre</span><span class="aj-v">Yala IA</span></div></div>
<div class="aj-h">Color</div><div class="aj-g"><div class="aj-sw">{sw}</div></div>
<div class="aj-h">Accesorio</div><div class="aj-g"><div class="aj-r"><span>Chalina</span><span class="aj-v">›</span></div></div>
<div class="aj-h">Dónde aparece</div><div class="aj-g">
<div class="aj-r"><span>Vacíos, errores y carga</span><span class="tg on"></span></div>
<div class="aj-r"><span>Presupuestos e hitos</span><span class="tg on"></span></div>
<div class="aj-r"><span>Grupos</span><span class="tg on"></span></div></div>
<p class="aj-f">En el chat y en lo que hace la IA siempre está: es Yala IA.</p></div>'''


LUGARES = []


def L(**k):
    k.setdefault("nuevo", True)
    k.setdefault("foco", [])
    LUGARES.append(k)


# ------------------------------------------------------------------ Llegar

L(id="bienvenida", etapa="llegar", t="Bienvenida", estado="bienvenida", foco=["IA"], img="n01-bienvenida.jpg",
  hoy="La primera pantalla al instalar.",
  ov=O.bienvenida,
  muestra="Yala IA se presenta en la primera pantalla: aparece, saluda y se queda arriba del texto de bienvenida.",
  dice="«Hola, soy Yala IA. Te ayudo a registrar y a entender tu dinero.»",
  sale="Una vez, al abrir Yala por primera vez.", calla="No vuelve a saludar. Si reinstalas, sí.",
  valor="Presenta a la IA desde el primer segundo: quien la conoce aquí la reconoce después en el chat, la voz y los borradores.",
  mejor="Gota: la bienvenida es grande y la Gota es más elegante. La Moneda aquí dice «banco».")

# los demás lugares se completan en lugares_nuevos.py
from lugares_nuevos import cargar  # noqa: E402

cargar(L, OSC)

# ------------------------------------------------------------------ los siete, en su etapa

L(id="primero", n="", etapa="registrar", t="Primer registro", estado="primero", nuevo=False, img="03c-guardado.jpg",
  hoy="La pantalla «Gasto guardado» tras guardar un registro.", ov=ov_primero,
  muestra="Encima de la cifra, Yala IA recibe el registro: en la Gota, la boleta entra por la ranura; en la Moneda, un visto.",
  dice="«Tu primer registro quedó guardado», en el sitio de «Gasto guardado».",
  sale="Una sola vez: al guardar el primer registro, venga del formulario, la voz o la foto.",
  calla="Del segundo registro en adelante no vuelve. Sin confeti ni sonido.",
  valor="Marca el único hito que de verdad cuesta: empezar.",
  mejor="Gota: la boleta entrando por la ranura cuenta la historia sin palabras. La Moneda solo puede poner un visto.")
L(id="bandeja", etapa="registrar", t="Bandeja al día", estado="reposo", nuevo=False, img="05b-bandeja-vacia.jpg",
  hoy="La Bandeja vacía: un icono y «Sin borradores pendientes».", ov=ov_bandeja,
  muestra="Yala IA en reposo, en el sitio del icono. Si acabas de guardar el último borrador, sonríe una vez.",
  dice="Nada nuevo: el texto de hoy ya explica qué llega aquí.",
  sale="Solo con la Bandeja vacía.", calla="Con un borrador en la lista: la lista manda.",
  valor="«Todo al día» se siente distinto de «aquí no hay nada».",
  mejor="Las dos funcionan; la Gota se lee mejor a este tamaño.")
L(id="yalaia", etapa="ia", t="Yala IA pensando", estado="pensando", nuevo=False, foco=["IA"], img="07-yala-ia.jpg",
  hoy="El chat de Yala IA con el aviso de servicio no disponible del simulador.", ov=ov_yalaia,
  muestra="Mientras Yala IA prepara la respuesta, la mascota piensa y dice qué está haciendo. Si falla, cara de «Uy».",
  dice="«Leyendo tus registros de diciembre…» y luego la respuesta, con la mascota como avatar.",
  sale="Entre tu pregunta y la respuesta, y en el error del servicio.", calla="En cuanto llega la respuesta: queda como avatar quieto.",
  valor="La espera se entiende y la IA tiene cara. En la primera vuelta era «la mascota acompaña»; ahora la mascota es quien habla.",
  mejor="Gota: una forma blanda pensando parece alguien. Una moneda pensando parece una tragamonedas.")
L(id="vacios", etapa="entender", t="Pantallas vacías", estado="ayuda", nuevo=False, img="02-panel-vacio.jpg",
  hoy="El Panel sin registros: un icono gris y «Aquí aparecerán tus datos».", ov=ov_vacios,
  muestra="Yala IA con cara de «Ayuda», dentro de la tarjeta vacía, en el sitio del icono gris.",
  dice="«Aquí verás cómo va tu saldo cuando registres tu primer gasto.» Y un botón al formulario.",
  sale="En cualquier pantalla o tarjeta sin datos.", calla="Con el primer dato desaparece sola.",
  valor="Convierte un hueco gris en una invitación concreta.",
  mejor="Las dos; la Moneda aquí refuerza que es una app de dinero.")
L(id="presupuestos", etapa="entender", t="Presupuestos cerca y pasados", estado="pasado", nuevo=False, img="06-presupuestos.jpg",
  hoy="Planificación › Presupuestos, con dos presupuestos pasados.", ov=ov_presupuestos,
  muestra="Una tarjeta con Yala IA serena arriba de la lista.",
  dice="«Movilidad pasó por S/ 3,030. ¿Lo ajustamos o lo dejas así este mes?»",
  sale="Al entrar a Presupuestos después de cruzar el 90 % o el 100 %. Una vez por presupuesto y período.",
  calla="Cuando respondes o la cierras. Nunca en rojo y nunca regaña. Con «Ocultar montos», sin cifra.",
  valor="Propone una salida en vez de solo mostrar una barra roja.",
  mejor="Gota: una moneda seria junto a un gasto de más se lee como reproche.")
L(id="errores", etapa="siempre", t="Errores que no son tuyos", estado="error", nuevo=False, img="04-error.jpg",
  hoy="Registros cuando falla la lectura: un triángulo de aviso y el texto.", ov=ov_errores,
  muestra="Yala IA con cara de «Uy» y una nube tachada, en el sitio del triángulo.",
  dice="El texto de hoy ya no culpa a nadie: «No pudimos cargar tus registros». Se queda.",
  sale="Cuando falla algo que no depende de ti.", calla="En los errores de un formulario no sale.",
  valor="Baja el susto sin quitarle seriedad.", mejor="Las dos funcionan.")
L(id="ajustes", etapa="siempre", t="Ajustes › Yala IA", estado="bienvenida", nuevo=False, img="08-ajustes.jpg", mock=mock_ajustes,
  hoy="Ajustes hoy. La mascota entra por Ajustes › Personalización.",
  muestra="Una pantalla «Yala IA» con la vista previa, el interruptor, el color, el accesorio y dónde aparece. El nombre se ve, pero no se cambia (si eliges A en la parte 6).",
  dice="«Soy Yala IA. Elige cómo me ves y dónde aparezco.»",
  sale="Al abrir Ajustes › Personalización › Yala IA, o manteniendo pulsada la mascota en cualquier sitio.",
  calla="Es la única pantalla donde siempre está.",
  valor="Un solo sitio para apagarla, cambiarle el color y elegir dónde aparece. Lo de IA, PRO y Grupos no se apaga por sitio: es la IA misma.",
  mejor="Las dos; la paleta cambia con la forma.")

# ------------------------------------------------------------------ orden final y numeración

_ORDEN = [e[0] for e in ETAPAS]
LUGARES.sort(key=lambda x: _ORDEN.index(x["etapa"]))
for i, x in enumerate(LUGARES, 1):
    x["n"] = str(i)
