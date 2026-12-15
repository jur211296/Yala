"""Los 28 lugares de la tercera vuelta, cada uno sobre su captura real de Yala Dev.

Las capturas (../img/) son las de la segunda vuelta: Yala Dev en el simulador del iPhone 17 Pro, tema de fábrica
(Liquid Glass), 520 × 1131 px. Aquí no se tapan con bloques: lo que cambia se pinta con el propio fondo de la captura
(`fondo_de`), con trozos de la misma captura movidos (`tramo`) y con piezas del sistema medidas en ella.
Coordenadas en píxeles de la captura; letra en puntos de iOS.
"""
import html

from formas import NOMBRE
from piezas import C, W, boton, burbuja, fondo_de, lienzo, m, marca, pieza, q, shot, t, tapa, tramo

E = html.escape
G = C["gris"]
A = C["acento"]

ESTADO_TXT = {"aceptado": "Aceptado", "ajustado": "Ajustado", "pendiente": "Por elegir", "despues": "Para después"}

PARTES = [
    ("Parte 2 · Yala IA", "B · Cara de Yala IA",
     "La mascota es la cara de Yala IA: en el chat, la voz, los borradores y todo lo que hace la IA, y también en el resto de la app."),
    ("Parte 3 · Yala Pro", "B · Presenta",
     "En la oferta y en cada función Pro, Yala IA presenta lo que hace la función. Nunca dice lo que te pierdes."),
    ("Parte 4 · Grupos", "B · Presente",
     "Está en el inicio de Grupos, al crear e invitar, en los saldos y al quedar a mano."),
    ("Parte 5 · Forma", "A · Gota en toda la app", "Una sola forma, la Gota, en todos los lugares. La Moneda se descarta."),
    ("Parte 6 · Nombre", "A · No se puede cambiar", "Se llama Yala IA y el nombre no se edita en Ajustes."),
]


# ------------------------------------------------------------------ piezas comunes

def x_svg(col="#fff"):
    return (f'<svg viewBox="0 0 24 24" width="100%" height="100%"><path d="M6 6l12 12M18 6L6 18" stroke="{col}" '
            f'stroke-width="2.4" stroke-linecap="round"/></svg>')


def icono(glifo, col, x, y, s=40, r=12):
    """Cuadro con fondo tintado al 22 % y el glifo en su color (el molde de los iconos de Ajustes)."""
    return (f'<div class="pz ic" style="left:{q(x)};top:{q(y)};width:{q(s)};height:{q(s)};border-radius:{q(r)};'
            f'background:{col}38;color:{col};font-size:{q(s * .5)}">{glifo}</div>')


def pildora(x, y, texto, glifo, col, w, h=46):
    return (f'<div class="pz pl" style="left:{q(x)};top:{q(y)};width:{q(w)};height:{q(h)};border-radius:{q(h / 2)};'
            f'font-size:{q(15 * W / 402)}"><span style="color:{col}">{glifo}</span>{texto}</div>')


def seleccionar(x=338, y=104, w=162, h=52):
    """«Seleccionar» en Primary, en la cápsula de vidrio de la barra (sustituye al ✓)."""
    return (f'<div class="pz cap" style="left:{q(x)};top:{q(y)};width:{q(w)};height:{q(h)};border-radius:{q(h / 2)};'
            f'font-size:{q(16 * W / 402)};color:{A}">Seleccionar</div>')


def info(x, y, s=30):
    return (f'<div class="pz inf" style="left:{q(x)};top:{q(y)};width:{q(s)};height:{q(s)};font-size:{q(s * .6)}">i</div>')


def tarjeta(x, y, w, h, fondo="#0F0E20", r=26, borde=True):
    b = ";box-shadow:inset 0 0 0 1px #ffffff14" if borde else ""
    return f'<div class="tp" style="left:{q(x)};top:{q(y)};width:{q(w)};height:{q(h)};background:{fondo};border-radius:{q(r)}{b}"></div>'


def chevron(x, y, col="#6E6E80"):
    return pieza(x, y, 20, t("›", 22, 400, col))


# ------------------------------------------------------------------ Bandeja: encabezados compactos (n06)

B6 = "n06-borradores-ia.jpg"
HOY_PRIMER = 620  # px: borde de arriba de la primera tarjeta de registro hoy


def _bandeja_base(y_tabs, y_lista, titulo="grande", guardar="abajo", extra=""):
    """Recompone la Bandeja: barra de arriba y título de la captura, pestañas y lista movidas con `tramo`."""
    capas = tramo(B6, 0, 0, W, 170)  # hora, borde de la hoja y la ✕
    capas += tapa(436, 96, 72, 68, C["fondo"]) + seleccionar()
    if titulo == "grande":
        capas += tramo(B6, 0, 170, 440, 66) + info(428, 186)
    else:
        capas += pieza(0, 114, W, t("Bandeja de Entrada", 17, 600), cls="cen")
    capas += extra
    capas += tramo(B6, 0, 355, W, 62, 0, y_tabs)
    capas += tramo(B6, 0, 570, W, 360, 0, y_lista)
    if guardar == "abajo":
        capas += ('<div class="tp" style="left:0;top:' + q(990) + ';width:100%;height:' + q(141)
                  + ';background:linear-gradient(#06061200,#060612 30%)"></div>')
        capas += tramo(B6, 20, 428, 480, 72, 20, 1024)
    elif guardar == "arriba":
        capas += tramo(B6, 20, 428, 480, 72, 20, y_tabs + 76)
    primer = y_lista + (HOY_PRIMER - 570)
    return capas, primer


def _bandeja(y_tabs, y_lista, **k):
    capas, primer = _bandeja_base(y_tabs, y_lista, **k)
    capas += marca(primer, f"primer registro · {round(primer / (W / 402))} pt")
    return lienzo(capas, C["fondo"]), primer


def bandeja_hoy():
    return shot(B6, marca(HOY_PRIMER, f"primer registro · {round(HOY_PRIMER / (W / 402))} pt"))


B_H1, P_H1 = _bandeja(252, 410, guardar="arriba")
B_H2, P_H2 = _bandeja(252, 330)
B_H3, P_H3 = _bandeja(176, 254, titulo="barra")

LINEA_6A = (m("creado", 46, 270, 50)
            + pieza(82, 250, 410, t("Te dejé 2 borradores listos. Revísalos y guárdalos con un toque.", 14, 400, G)))


def _b6a():
    capas, primer = _bandeja_base(316, 394, extra=LINEA_6A)
    capas += marca(primer, f"primer registro · {round(primer / (W / 402))} pt")
    return lienzo(capas, C["fondo"])


def _b6b():
    linea = (m("creado", 44, 342, 44)
             + pieza(76, 328, 420, t("2 por revisar. Guárdalos con un toque o ábrelos para cambiar algo.", 14, 400, G)))
    capas, primer = _bandeja_base(252, 404, extra=linea)
    capas += marca(primer, f"primer registro · {round(primer / (W / 402))} pt")
    return lienzo(capas, C["fondo"])


def pt(px):
    return round(px / (W / 402))


BANDEJA = dict(
    pidio="No sientes que la parte superior ocupa demasiado espacio? Como que perdemos mucho espacio antes de mostrar al "
          "fin los registros. No sé si sume mucho el botón de guardar todos ahí.",
    hoy=bandeja_hoy,
    vars=[("A", "Guardar bajo las pestañas", B_H1), ("B", "Guardar abajo, solo si hay listos", B_H2),
          ("C", "Título en la barra", B_H3)],
    rec="B",
    medidas=[("Hoy", pt(HOY_PRIMER)), ("A", pt(P_H1)), ("B", pt(P_H2)), ("C", pt(P_H3))],
    max=pt(HOY_PRIMER),
    detalle=[
        ("Las tres", "Fuera «Toca ✓ para elegir varios a la vez» y el chip «2 pendientes» (la cuenta ya va en la pestaña). "
                     "Arriba a la derecha, «Seleccionar» en Primary en lugar del ✓. El texto «Aquí llega lo que Yala apuntó por ti…» "
                     "sale las tres primeras veces y después vive tras la ⓘ junto al título."),
        ("A", "Todo sigue donde está, solo más junto: el título, las pestañas y «Guardar los 2 listos» a todo lo ancho debajo."),
        ("B", "El título grande se queda y «Guardar los 2 listos» baja a una barra fija abajo, como «Guardar» en Nuevo registro. "
              "Solo aparece cuando hay borradores listos; con la Bandeja al día no hay barra."),
        ("C", "Lo más compacto: el título pasa a la barra de arriba, como en una hoja de iOS, y «Guardar» va abajo como en B. "
              "Pierde el título grande que tienen las demás pantallas de Yala."),
    ],
    por_que=(f"B gana {pt(HOY_PRIMER) - pt(P_H2)} pt sin quitar el título grande que tienen todas las pantallas de Yala, y el "
             "botón de guardar todos sigue a mano del pulgar justo cuando sirve. A gana menos; C gana más pero la Bandeja dejaría "
             "de parecerse al resto de la app."),
)


# ------------------------------------------------------------------ 9 · chat (n07)

CH = "n07-chat.jpg"


def _chat_base(extra):
    capas = tapa(0, 256, W, 420, C["fondo"])
    capas += m("bienvenida", 44, 300, 50) + tramo(CH, 20, 265, 378, 86, 78, 265)
    return shot(CH, capas + extra)


def chat_a():
    y1, y2 = 366, 420
    return _chat_base(pildora(78, y1, "Apunta un gasto", "✎", "#FF4FA8", 196)
                      + pildora(282, y1, "Crea conversando", "✦", "#2DD4BF", 210)
                      + pildora(78, y2, "Pregunta por tus finanzas", "?", "#8B8EF9", 268))


def chat_b():
    filas = ""
    for i, (txt, g, col) in enumerate([("Apunta un gasto", "✎", "#FF4FA8"), ("Pregunta por tus finanzas", "?", "#8B8EF9"),
                                       ("Crea conversando", "✦", "#2DD4BF")]):
        y = 368 + i * 60
        filas += icono(g, col, 94, y + 10, 38, 11) + pieza(146, y + 18, 300, t(txt, 16, 500)) + chevron(470, y + 12)
        if i:
            filas += f'<div class="tp" style="left:{q(146)};top:{q(y)};width:{q(338)};height:1px;background:#ffffff14"></div>'
    return _chat_base(tarjeta(78, 362, 422, 184, "#12121C", 22) + filas)


def chat_c():
    chips = (pildora(20, 958, "Apunta un gasto", "✎", "#FF4FA8", 196) + pildora(224, 958, "Pregunta por tus finanzas", "?", "#8B8EF9", 268)
             + pildora(500, 958, "Crea", "✦", "#2DD4BF", 120))
    return _chat_base(chips)


# ------------------------------------------------------------------ 21 · saldos (n16 Compartido, n17 dentro del grupo)

N16, N17 = "n16-grupo-saldos.jpg", "n17-grupo-saldar.jpg"


def saldos_a():
    capas = fondo_de(N16, 0, 518, W, 613, sx=6) + tramo(N16, 0, 530, W, 500, 0, 600) + tramo(N16, 0, 1020, W, 111)
    capas += m("grupo", 44, 556, 46) + pieza(80, 534, 420, t("Ana y Beto te deben en Viaje a Cusco. Tú le debes S/ 40 a Ana en Piso compartido.", 14, 400, G))
    return shot(N16, capas)


def saldos_b():
    capas = fondo_de(N17, 0, 662, W, 469, sx=6) + tramo(N17, 0, 705, W, 426, 0, 770)
    capas += m("grupo", 42, 686, 44) + pieza(76, 672, 420, t("Para quedar a mano", 17, 600))
    capas += pieza(76, 704, 420, t("Con dos pagos quedan a mano: Beto te paga S/ 110 y Ana S/ 80. ", 14, 400, G)
                   + t("¿Cómo se calcula?", 14, 500, A))
    return shot(N17, capas)


def saldos_c():
    capas = fondo_de(N17, 0, 655, W, 476, sx=6) + tramo(N17, 0, 655, W, 476, 0, 748)
    capas += tarjeta(20, 656, 480, 76, "#151433", 20)
    capas += m("grupo", 58, 694, 44) + pieza(92, 672, 396, t("Beto y Ana te deben. Con dos pagos quedan a mano.", 14, 400, "#D8D8E8"))
    return shot(N17, capas)


def saldar_b():
    """22 · si gana B en el 21: «Cuentas claras» ocupa el sitio de «Para quedar a mano»."""
    capas = fondo_de(N17, 0, 292, W, 839, sx=6)
    capas += pieza(20, 310, 480, t("En este grupo nadie debe nada", 15, 400, G))
    capas += pieza(20, 340, 300, t("S/ ", 17, 500, G) + t("0", 40, 700) + t(" .00", 17, 500, G))
    capas += m("saldado", 46, 450, 56) + pieza(86, 426, 420, t("Cuentas claras", 17, 600))
    capas += pieza(86, 458, 420, t("Nadie debe nada en Viaje a Cusco. Si alguien suma un gasto, te aviso.", 14, 400, G))
    return shot(N17, capas)


VARIANTES = {
    "chat": dict(ops=[("A", "Píldoras bajo el saludo"), ("B", "Lista sobria con icono"), ("C", "Sugerencias sobre el campo")],
                 rec="A",
                 por_que="A es lo más chico y sigue pegado a lo que dice Yala IA, como Gemini y Beside: tres píldoras del mismo "
                         "gris que el resto de la app y el color solo en el icono. B ocupa casi lo mismo que hoy. C deja el saludo "
                         "solo y las sugerencias junto al teclado, como Copilot, pero se pierden al escribir."),
    "bandeja6": dict(ops=[("A", "Bajo el título, en el sitio del texto"), ("B", "Bajo las pestañas")], rec="A",
                     por_que="A pone la frase en el hueco del texto explicativo que ya se quita, así que no suma altura. B cambia "
                             "la frase con cada pestaña, pero baja la lista otros 10 pt y se mueve al tocar pestañas."),
    "saldos": dict(ops=[("A", "En el total de Compartido"), ("B", "En «Para quedar a mano», dentro del grupo"),
                        ("C", "Nota dentro de la lista")], rec="B",
                   por_que="B pone a Yala IA justo donde se decide quién paga a quién, con una frase y un «¿Cómo se calcula?», "
                           "como Buddy y Venmo. No es una tarjeta nueva: es el título de la sección que ya existe. A queda lejos de "
                           "los botones de Saldar, y C vuelve a ser una caja más."),
}


# ------------------------------------------------------------------ lugares

LUGARES = []


def L(**k):
    k.setdefault("hoy_real", True)
    LUGARES.append(k)


def S(img, capas=""):
    return lambda: shot(img, capas)


# 1 · Bienvenida (n01)
L(id="bienvenida", t="Bienvenida", cara="bienvenida", estado_final="aceptado", grupo="aceptado",
  hoy=S("n01-bienvenida.jpg"),
  prop=S("n01-bienvenida.jpg", fondo_de("n01-bienvenida.jpg", 88, 88, 62, 62) + m("bienvenida", 119, 119, 66)
         + fondo_de("n01-bienvenida.jpg", 156, 94, 70, 30) + pieza(160, 98, 120, t("Yala IA", 17, 600))
         + fondo_de("n01-bienvenida.jpg", 14, 430, 230, 36, sx=250) + pieza(21, 434, 320, t("¡Hola! Soy Yala IA.", 16, 400, "#E6E6F0"))),
  hace="Yala IA es quien te recibe: su cara en lugar del icono de chispa y su nombre arriba. Saluda moviendo la mano una vez.",
  dice="«¡Hola! Soy Yala IA.» El resto de la pantalla no cambia.",
  cuando="Una vez, al abrir Yala por primera vez.")

# 2 · Primeros pasos (n02)
L(id="primeros-pasos", t="Primeros pasos", cara="ayuda", estado_final="aceptado", grupo="aceptado",
  hoy=S("n02-primeros-pasos.jpg"),
  prop=S("n02-primeros-pasos.jpg", m("ayuda", 72, 352, 100)
         + burbuja(134, 318, 350, "Con tus cuentas sé de dónde sale cada gasto.", 15)),
  hace="Encima de «Hola», Yala IA acompaña el paso en curso con una línea; la frase cambia con cada paso.",
  dice="Una línea por paso, nunca un párrafo. En el paso 1: «Con tus cuentas sé de dónde sale cada gasto.»",
  cuando="Mientras el mazo de Primeros pasos está en el Panel. Al terminarlo, se va con él.")


def permiso_hoy():
    alerta = ('<div class="pz al" style="left:' + q(66) + ';top:' + q(420) + ';width:' + q(388) + '">'
              + '<b>«Yala Dev» quiere enviarte notificaciones</b><span>Las notificaciones pueden incluir alertas, sonidos e '
              'indicadores de iconos.</span><div class="al-b"><i>No permitir</i><i>Permitir</i></div></div>')
    return shot("n02-primeros-pasos.jpg", '<div class="tp" style="inset:0;background:#0009"></div>' + alerta)


def permiso_prop():
    hoja = (tarjeta(0, 600, W, 531, "#14142A", 44, False) + '<div class="tp" style="left:' + q(230) + ';top:' + q(612)
            + ';width:' + q(60) + ';height:' + q(6) + ';border-radius:9px;background:#ffffff40"></div>'
            + m("permiso", 260, 700, 110)
            + pieza(30, 772, 460, t("¿Te aviso cuando importe?", 22, 700), cls="cen")
            + pieza(40, 812, 440, t("Te aviso cuando un presupuesto se acerque al límite o llegue un gasto del banco. Nada de publicidad.",
                                    15, 400, G), cls="cen")
            + boton(20, 940, 234, 60, "Ahora no", "#2A2A40", "#C8C8DA", pt=17, peso=500)
            + boton(266, 940, 234, 60, "Activar avisos", C["primary"], pt=17))
    return shot("n02-primeros-pasos.jpg", '<div class="tp" style="inset:0;background:#0008"></div>' + hoja)


# 3 · Permiso de avisos
L(id="permiso-avisos", t="Permiso de avisos", cara="permiso", estado_final="ajustado", grupo="ajustado", hoy_real=False,
  hoy=permiso_hoy, prop=permiso_prop,
  pidio="Pero que los botones ocupen todo el ancho o uno al lado del otro, siguiendo el estilo de Yala en el resto de la app.",
  cambio="Los dos botones van uno al lado del otro y llenan el ancho, como «Registrar otro / Aceptar» tras guardar un gasto y "
         "«Cancelar / Listo» en la voz.",
  nota="El diálogo de iOS no se puede capturar desde la app: «Hoy» lo dibuja encima de la captura real de Primeros pasos, y la "
       "propuesta es la hoja de Yala que sale justo antes de pedirlo.",
  hace="Antes del permiso del sistema, una hoja corta de Yala IA explica para qué son los avisos. Solo si tocas «Activar avisos» sale el de iOS.",
  dice="«Te aviso cuando un presupuesto se acerque al límite o llegue un gasto del banco. Nada de publicidad.»",
  cuando="En el paso de avisos de Primeros pasos, y la primera vez que una función los necesita. Si dices «Ahora no», no insiste.")


def banco(conmascota):
    c = tramo("n06-borradores-ia.jpg", 0, 0, W, 170) + tapa(436, 96, 72, 68, C["fondo"])
    c += pieza(20, 176, 480, t("Avisos de tu banco", 34, 700))
    y0 = 236
    if conmascota:
        c += m("ayuda", 46, 286, 56) + burbuja(88, 250, 410, "Leo los correos de tu banco y te dejo cada gasto en la Bandeja. "
                                              "No muevo dinero ni guardo tus claves.", 14)
        y0 = 352
    else:
        c += pieza(20, 240, 480, t("Yala lee los correos de tu banco y deja cada gasto en la Bandeja.", 15, 400, G))
        y0 = 330
    pasos = [("1", "Conecta tu Gmail", "Solo lectura de los correos de tu banco."), ("2", "Elige tus bancos", "BCP, Interbank, BBVA…"),
             ("3", "Revisa en la Bandeja", "Cada gasto llega como borrador.")]
    for i, (n, a, b) in enumerate(pasos):
        y = y0 + i * 92
        c += (f'<div class="pz ic" style="left:{q(20)};top:{q(y)};width:{q(44)};height:{q(44)};border-radius:50%;'
              f'background:{"#6366F1" if i == 0 else "#1B1A2A"};font-size:{q(18)}">{n}</div>')
        c += pieza(80, y, 420, t(a, 17, 600) + "<br>" + t(b, 14, 400, G))
    c += boton(20, 1020, 480, 64, "Conectar Gmail", C["primary"])
    return lienzo(c, C["fondo"])


# 4 · Avisos de banco
L(id="avisos-banco", t="Avisos de banco y tutoriales", cara="ayuda", estado_final="ajustado", grupo="ajustado", hoy_real=False,
  hoy=lambda: banco(False), prop=lambda: banco(True),
  pidio="Para todos los tutoriales sería bueno que aparezca.",
  cambio="La misma cabecera (Yala IA y una línea) va en todos los tutoriales: avisos de banco, Apple Pay, Atajos y Face ID. "
         "Siempre arriba, una sola vez por pantalla, y la línea dice qué hace y qué no hace Yala.",
  nota="La guía del banco pide conectar Gmail y no se pudo capturar en el simulador: está armada con la barra real de una hoja "
       "de Yala y sus piezas (título, pasos con número, botón).",
  hace="Arriba de cada tutorial, Yala IA explica en una línea qué va a hacer. Los pasos no cambian.",
  dice="«Leo los correos de tu banco y te dejo cada gasto en la Bandeja. No muevo dinero ni guardo tus claves.»",
  cuando="Al abrir cualquier tutorial de Más › Tutoriales o la guía de avisos de banco.")

# 5 · Voz (n05)
L(id="voz", t="Registro por voz o texto", cara="escucha", estado_final="aceptado", grupo="aceptado",
  hoy=S("n05-voz.jpg"), prop=S("n05-voz.jpg", m("escucha", 142, 621, 58)),
  hace="Mientras escuchas, Yala IA pone la oreja junto a «Escuchando…» y se mueve con tu voz.",
  dice="Al terminar: «Entendí: Almuerzo, S/ 25, con la tarjeta. ¿Lo guardo?»",
  cuando="Cada vez que dictas un gasto.")

# 6 · Borradores de la IA en la Bandeja
L(id="borradores-ia", t="Borradores de la IA en la Bandeja", cara="creado", estado_final="pendiente", grupo="pendiente",
  var="bandeja6", hoy=S(B6), prop=lambda: [("A · Bajo el título, en el sitio del texto", _b6a()), ("B · Bajo las pestañas", _b6b())],
  pidio="Quiero que aparezca pero no sé si como está ahora en la maqueta. Quizá debajo del título reemplazando el texto que "
        "aparece ahorita o debajo de los chips y según el chip tenga un texto. Quitaría el texto de ayuda del «Toca para elegir "
        "varios» y el botón de arriba le pondría texto «Seleccionar» en color Primary.",
  cambio="Dos sitios, los dos sobre el encabezado compacto recomendado (B, más abajo). Fuera «Toca ✓ para elegir varios» y "
         "«Seleccionar» en Primary arriba a la derecha.",
  nota="Con la variante B, la frase cambia con la pestaña: «Pendientes»: «2 por revisar. Guárdalos con un toque o ábrelos para "
       "cambiar algo.» · «De tu IA»: «Estos los apunté yo desde tus chats con Claude y ChatGPT.» · «Avisos»: «Llegaron de los "
       "correos de tu banco.»",
  hace="Una línea de Yala IA con su cara, sin tarjeta ni color propio.",
  dice="«Te dejé 2 borradores listos. Revísalos y guárdalos con un toque.»",
  cuando="Cuando hay borradores que dejó la IA. Con la Bandeja al día, se va.")

# 7 · Primer registro (03c)
L(id="primero", t="Primer registro", cara="primero", estado_final="aceptado", grupo="aceptado",
  hoy=S("03c-guardado.jpg"),
  prop=S("03c-guardado.jpg", m("primero", 260, 230, 116) + fondo_de("03c-guardado.jpg", 120, 324, 280, 40)
         + pieza(40, 330, 440, t("Tu primer registro quedó guardado", 17, 600, "#CFCFE0"), cls="cen")),
  hace="Encima de la cifra, Yala IA recibe el registro: la boleta entra por la ranura.",
  dice="«Tu primer registro quedó guardado», en el sitio de «Gasto guardado».",
  cuando="Una sola vez, con el primer registro. Del segundo en adelante, la pantalla de siempre.")

# 8 · Bandeja al día (05b)
L(id="bandeja", t="Bandeja al día", cara="reposo", estado_final="aceptado", grupo="aceptado",
  hoy=S("05b-bandeja-vacia.jpg"),
  prop=S("05b-bandeja-vacia.jpg", fondo_de("05b-bandeja-vacia.jpg", 210, 536, 100, 80) + m("reposo", 260, 578, 92)),
  hace="Yala IA en reposo en el sitio del icono de la bandeja vacía.",
  dice="Nada nuevo: el texto de hoy ya explica qué llega aquí.",
  cuando="Solo con la Bandeja vacía.")

# 9 · Chat
L(id="chat", t="El chat de Yala IA", cara="bienvenida", estado_final="pendiente", grupo="pendiente", var="chat",
  hoy=S(CH), prop=lambda: [("A · Píldoras bajo el saludo", chat_a()), ("B · Lista sobria con icono", chat_b()),
                           ("C · Sugerencias sobre el campo", chat_c())],
  pidio="Rediseñaría esos botones gigantes de Yala IA, demasiado color, demasiado grandes. Busquemos inspiración en otras apps "
        "con el nuevo conector. La mascota abajo grande innecesaria creo. Quizá solo arriba, con animaciones, a la izquierda de la "
        "burbuja de texto.",
  cambio="Sin mascota grande abajo. Yala IA va arriba, pequeña, a la izquierda de su burbuja, y saluda al abrir. Los tres botones "
         "de color pasan a tres formas más chicas y grises, cada una tomada de una app real (Referencias, al final).",
  hace="Avatar animado de Yala IA junto a cada mensaje suyo. Al abrir el chat saluda una vez; mientras responde, piensa.",
  dice="«Hola, soy Yala IA. Puedo ayudarte con esto:» y las tres sugerencias de hoy.",
  cuando="Siempre en el chat: es Yala IA.")

# 10 · Chat propone (n08)
N8 = "n08-chat-propone.jpg"
L(id="chat-propone", t="Yala IA propone registros", cara="propone", estado_final="ajustado", grupo="ajustado",
  hoy=S(N8), prop=S(N8, tapa(14, 358, 290, 72, C["fondo"]) + tramo(N8, 20, 365, 266, 62, 78, 365) + m("propone", 44, 396, 48)),
  pidio="No me convence del todo las apariciones «extra». Creo que basta con el punto 9.",
  cambio="Quité las chispas en cada tarjeta y la burbuja de más. Queda solo el avatar del 9 junto al mensaje de Yala IA.",
  hace="El mismo avatar del chat junto a «Confirma los registros». Las tarjetas no cambian.",
  dice="Lo de hoy.",
  cuando="Cuando Yala IA propone registros en el chat.")

# 11 · Crear con el asistente (n09)
N9 = "n09-presupuestos-ia.jpg"
L(id="crear-asistente", t="Crear con el asistente", cara="propone", estado_final="ajustado", grupo="ajustado",
  hoy=S(N9),
  prop=S(N9, fondo_de(N9, 26, 440, 468, 122) + tarjeta(20, 448, 480, 108, "#0F0E20", 26)
         + m("propone", 66, 502, 58) + pieza(108, 466, 360, t("Presupuestos para ti", 17, 600))
         + pieza(108, 496, 360, t("Te propongo S/ 900 al mes para Comidas.", 13, 400, G))
         + chevron(470, 486)),
  pidio="Aseguremos que el banner ocupe todo el ancho como los presupuestos.",
  cambio="El banner va de borde a borde de las tarjetas de presupuesto (los mismos márgenes y el mismo radio), con Yala IA a la izquierda.",
  hace="Yala IA propone presupuestos con lo que ya gastas. Tocar abre el asistente.",
  dice="«Te propongo S/ 900 al mes para Comidas.» Sale de lo que ya gastas; tocar abre el asistente.",
  cuando="En Planificación › Presupuestos mientras haya una propuesta nueva.")

# 12 · Yala IA pensando (07)
N7 = "07-yala-ia.jpg"
L(id="yalaia", t="Yala IA pensando y si falla", cara="pensando", estado_final="aceptado", grupo="aceptado",
  hoy=S(N7),
  prop=lambda: [("Pensando", shot(N7, tapa(14, 256, 506, 330, C["fondo"]) + tramo(N7, 20, 262, 386, 92, 78, 262)
                                  + m("bienvenida", 44, 300, 50) + m("pensando", 44, 418, 50)
                                  + burbuja(78, 394, 330, "Leyendo tus registros de diciembre…", 15, cola=False))),
                ("Si falla", shot(N7, tapa(14, 256, 506, 160, C["fondo"]) + tramo(N7, 20, 262, 386, 92, 78, 262)
                                  + m("bienvenida", 44, 300, 50) + tapa(220, 384, 80, 56, C["fondo"])
                                  + m("ia-error", 260, 410, 70)))],
  hace="Mientras prepara la respuesta, Yala IA piensa y dice qué está leyendo. Si el servicio falla, pone cara de «Uy» en lugar del triángulo.",
  dice="«Leyendo tus registros de diciembre…» y luego la respuesta. El texto del error es el de hoy.",
  cuando="Entre tu pregunta y la respuesta, y en el error del servicio.")

# 13 · Estadísticas con Yala IA (n10)
N10 = "n10-estadisticas-ia.jpg"
L(id="estadisticas-ia", t="Estadísticas con Yala IA", cara="propone", estado_final="aceptado", grupo="aceptado",
  hoy=S(N10), prop=S(N10, tapa(36, 876, 48, 48, "#0C0C16") + m("propone", 60, 900, 48)),
  hace="El resumen de la IA lleva la cara de Yala IA en lugar de la chispa.",
  dice="El texto de la IA de hoy, firmado por Yala IA.",
  cuando="En Estadísticas › Resumen cuando hay resumen de la IA.")

# 14 · Hitos (n11)
L(id="hitos", t="Celebraciones e hitos", cara="hito", estado_final="aceptado", grupo="aceptado",
  hoy=S("n11-hito.jpg"), prop=S("n11-hito.jpg", m("hito", 384, 268, 96)),
  hace="Yala IA celebra asomada al anillo del hito.",
  dice="El texto de hoy. Sin «¡increíble!» ni comparaciones.",
  cuando="Al llegar a 10, 50, 100… registros y a las rachas.")

# 15 · Pantallas vacías (02)
P2 = "02-panel-vacio.jpg"
L(id="vacios", t="Pantallas vacías", cara="ayuda", estado_final="aceptado", grupo="aceptado",
  hoy=S(P2),
  prop=S(P2, fondo_de(P2, 40, 640, 440, 210, sx=36) + m("ayuda", 260, 690, 66)
         + pieza(60, 732, 400, t("Aquí verás cómo va tu saldo cuando registres tu primer gasto.", 14, 500, "#E6E6F0"), cls="cen")
         + boton(170, 790, 180, 40, "Registrar un gasto", "#1B1A2A", A, pt=14, peso=600)),
  hace="Yala IA con cara de «Ayuda» en el sitio del icono gris, y un botón al formulario.",
  dice="«Aquí verás cómo va tu saldo cuando registres tu primer gasto.»",
  cuando="En cualquier tarjeta sin datos. Con el primer dato, se va.")

# 16 · Presupuestos (06)
P6 = "06-presupuestos.jpg"
L(id="presupuestos", t="Presupuestos cerca y pasados", cara="pasado", estado_final="aceptado", grupo="aceptado",
  hoy=S(P6),
  prop=S(P6, fondo_de(P6, 26, 440, 468, 124) + tarjeta(20, 446, 480, 116, "#0F1025", 26)
         + m("pasado", 60, 490, 54) + pieza(100, 460, 390, t("Movilidad pasó por S/ 3,030.", 14, 600)
                                            + t(" ¿Lo ajustamos o lo dejas así este mes?", 14, 400, G))
         + boton(100, 518, 104, 34, "Ajustar", C["primary"], pt=13) + boton(214, 518, 112, 34, "Dejar así", "#1B1A2A", "#D8D8E8", pt=13, peso=500)),
  hace="Una tarjeta a todo lo ancho, con Yala IA serena, arriba de la lista.",
  dice="«Movilidad pasó por S/ 3,030. ¿Lo ajustamos o lo dejas así este mes?»",
  cuando="Al entrar a Presupuestos tras cruzar el 90 % o el 100 %. Una vez por presupuesto y período. Nunca en rojo.")

# 17 · Oferta de Pro (n12)
N12 = "n12-oferta-pro.jpg"
L(id="oferta-pro", t="La oferta de Yala Pro", cara="pro", estado_final="aceptado", grupo="aceptado",
  hoy=S(N12), prop=S(N12, fondo_de(N12, 16, 190, 50, 50) + m("pro", 38, 214, 50)),
  hace="Yala IA presenta Pro en el sitio de la estrella.",
  dice="«Te aviso 2 días antes de que termine la prueba.»",
  cuando="En la oferta de Pro.")

# 18 · Función Pro (n13)
L(id="funcion-pro", t="Una función Pro", cara="pro", estado_final="aceptado", grupo="aceptado",
  hoy=S("n13-funcion-pro.jpg"), prop=S("n13-funcion-pro.jpg", m("pro", 128, 250, 66)),
  hace="Junto al icono de la función, Yala IA la presenta.",
  dice="Lo que hace esa función, no lo que te pierdes.",
  cuando="Al tocar una función de Pro sin tenerlo.")

# 19 · Grupos: empezar (n14)
L(id="grupos-inicio", t="Grupos: empezar", cara="grupo", estado_final="aceptado", grupo="aceptado",
  hoy=S("n14-grupos-inicio.jpg"), prop=S("n14-grupos-inicio.jpg", m("grupo", 260, 596, 116)),
  hace="Yala IA entre la ilustración y el título.",
  dice="«Divide gastos con quien quieras. Yo llevo la cuenta.»",
  cuando="En la presentación de Grupos.")

# 20 · Grupo creado (n15)
L(id="grupo-creado", t="Grupo creado e invitar", cara="invita", estado_final="aceptado", grupo="aceptado",
  hoy=S("n15-grupo-creado.jpg"), prop=S("n15-grupo-creado.jpg", f'<div class="tp" style="left:{q(206)};top:{q(554)};width:{q(108)};'
                                                                  f'height:{q(108)};border-radius:50%;background:#3A3358"></div>'
                                        + m("invita", 260, 606, 104)),
  hace="Yala IA en el sitio del avión, con el sobre de la invitación.",
  dice="«Listo. Te preparo el enlace; quien lo abra entra al grupo.»",
  cuando="Al crear un grupo.")

# 21 · Saldos
L(id="grupo-saldos", t="Saldos del grupo", cara="grupo", estado_final="pendiente", grupo="pendiente", var="saldos",
  hoy=lambda: f'<div class="dos">{shot(N16)}{shot(N17)}</div>',
  prop=lambda: [("A · En el total de Compartido", saldos_a()), ("B · En «Para quedar a mano»", saldos_b()),
                ("C · Nota dentro de la lista", saldos_c())],
  pidio="Este no me convence, parece que estuviera en medio de la nada. Quisiera otra propuesta.",
  cambio="Tres propuestas metidas en la estructura que ya existe, ninguna como tarjeta suelta. Inspiradas en Google Pay, Monzo, "
         "Venmo y Buddy (Referencias).",
  hace="Yala IA explica en una línea quién paga a quién.",
  dice="«Con dos pagos quedan a mano: Beto te paga S/ 110 y Ana S/ 80.»",
  cuando="Mientras alguien deba algo.")

# 22 · Saldar
L(id="grupo-saldar", t="Cuentas claras", cara="saldado", estado_final="pendiente", grupo="pendiente",
  hoy=S(N17), prop=lambda: [("Si gana B en el 21", saldar_b())],
  pidio="Pero si con 21 sale otra idea, acepto verla.",
  cambio="Con la B del 21, «Cuentas claras» ocupa el mismo sitio que «Para quedar a mano» cuando nadie debe nada. Con A o C se "
         "queda como lo aceptaste en la segunda vuelta.",
  nota="Recompuesto con trozos de la misma captura del grupo: no hay un grupo saldado sembrado.",
  hace="Yala IA saldada en el título de la sección.",
  dice="«Nadie debe nada en Viaje a Cusco. Si alguien suma un gasto, te aviso.»",
  cuando="Cuando el grupo queda en cero.")

# 23 · Carga (n18)
L(id="carga", t="Carga y sincronización", cara="sincroniza", estado_final="aceptado", grupo="aceptado",
  hoy=S("n18-carga.jpg"),
  prop=S("n18-carga.jpg", m("sincroniza", 260, 790, 82)
         + pieza(60, 846, 400, t("Traigo tus datos de iCloud; puede tardar un poco.", 14, 400, "#BDBDCC"), cls="cen")),
  hace="Nada al principio. Pasados 10 s, Yala IA aparece en el esqueleto y dice qué pasa.",
  dice="«Traigo tus datos de iCloud; puede tardar un poco.»",
  cuando="Solo si la carga pasa de 10 s.")

# 24 · Errores (04)
L(id="errores", t="Errores que no son tuyos", cara="error", estado_final="aceptado", grupo="aceptado",
  hoy=S("04-error.jpg"), prop=S("04-error.jpg", fondo_de("04-error.jpg", 212, 584, 96, 80) + m("error", 260, 622, 80)),
  hace="Yala IA con cara de «Uy» en el sitio del triángulo.",
  dice="El texto de hoy: «No pudimos cargar tus registros».",
  cuando="Cuando falla algo que no depende de ti. En los errores de un formulario, no.")


def ajustes_prop():
    c = tramo("08-ajustes.jpg", 0, 0, W, 90)
    c += f'<div class="tp" style="left:0;top:{q(80)};width:100%;height:{q(1051)};background:{C["fondo"]};border-radius:{q(40)} {q(40)} 0 0"></div>'
    c += pieza(20, 116, 200, t("‹ Personalización", 17, 400, A)) + pieza(0, 116, W, t("Yala IA", 17, 600), cls="cen")
    c += tarjeta(20, 170, 480, 190, "#12121C", 26) + m("bienvenida", 100, 262, 110)
    c += burbuja(176, 214, 300, "Soy Yala IA. Elige dónde aparezco.", 15, cola=False)

    def fila(y, a, b="", tg=None):
        s = pieza(40, y + 18, 300, t(a, 17))
        if b:
            s += pieza(300, y + 18, 180, t(b, 17, 400, G), cls="der")
        if tg is not None:
            s += f'<div class="pz tg{" on" if tg else ""}" style="left:{q(414)};top:{q(y + 12)};width:{q(66)};height:{q(40)}"></div>'
        return s

    c += tarjeta(20, 384, 480, 128, "#12121C", 26) + fila(384, "Mostrar a Yala IA", tg=True)
    c += '<div class="tp" style="left:' + q(40) + ';top:' + q(448) + ';width:' + q(460) + ';height:1px;background:#ffffff14"></div>'
    c += fila(448, "Nombre", "Yala IA")
    c += pieza(36, 534, 400, t("DÓNDE APARECE", 13, 400, G))
    c += tarjeta(20, 560, 480, 192, "#12121C", 26)
    for i, a in enumerate(["Vacíos, errores y carga", "Presupuestos e hitos", "Grupos"]):
        c += fila(560 + i * 64, a, tg=True)
        if i:
            c += '<div class="tp" style="left:' + q(40) + ';top:' + q(560 + i * 64) + ';width:' + q(460) + ';height:1px;background:#ffffff14"></div>'
    c += pieza(36, 768, 450, t("En el chat, la voz y todo lo que hace la IA siempre está: es Yala IA.", 13, 400, G))
    return lienzo(c, "#000")


# 25 · Ajustes › Yala IA
L(id="ajustes", t="Ajustes › Yala IA", cara="bienvenida", estado_final="aceptado", grupo="aceptado",
  hoy=S("08-ajustes.jpg"), prop=ajustes_prop,
  nota="La pantalla no existe todavía: está armada con la barra real de Ajustes y las filas, interruptores y pies de "
       "`YalaSettingsList`. Con las partes 5 y 6 decididas, ya no hay selector de forma y el nombre se ve pero no se edita.",
  hace="Un solo sitio para apagar a Yala IA o elegir dónde aparece.",
  dice="«Soy Yala IA. Elige dónde aparezco.»",
  cuando="En Ajustes › Personalización › Yala IA.")

# 26 · Push (dibujado sobre la pantalla bloqueada real de n20)
LIVE = "n20-live.jpg"


def _noti(avatar):
    card = (f'<div class="pz nt" style="left:{q(20)};top:{q(520)};width:{q(480)};height:{q(96)};border-radius:{q(30)}"></div>')
    ic = (tramo(LIVE, 40, 670, 60, 40, 36, 546) if not avatar else
          m("creado", 64, 566, 52) + f'<div class="pz" style="left:{q(76)};top:{q(574)};width:{q(24)};height:{q(24)};border-radius:{q(6)};'
                                     f'background:#4338CA;box-shadow:0 0 0 2px #2a2a3a"></div>')
    quien = "Yala IA" if avatar else "Yala"
    return shot(LIVE, card + ic + pieza(112, 538, 370, t(quien, 15, 600) + "<br>" + t("Te dejé 2 borradores listos en la Bandeja.", 15, 400, "#E8E8F0")))


L(id="push", t="Avisos push", cara="creado", estado_final="aceptado", grupo="aceptado", hoy_real=False,
  hoy=lambda: _noti(False), prop=lambda: _noti(True),
  nota="Un aviso no se puede capturar en el simulador sin servidor: va dibujado sobre la pantalla bloqueada real. La cara "
       "como remitente es la que iOS deja a los avisos de mensajes, con el icono de Yala en la esquina.",
  hace="Los avisos que manda la IA llevan la cara de Yala IA como remitente.",
  dice="«Yala IA: Te dejé 2 borradores listos en la Bandeja.»",
  cuando="Solo en avisos de la IA. Los de presupuestos y grupos siguen con el icono de Yala.")


def _live(texto, sub, estado):
    c = (f'<div class="pz lv" style="left:{q(27)};top:{q(660)};width:{q(466)};height:{q(150)};border-radius:{q(32)}"></div>')
    c += tramo(LIVE, 40, 670, 66, 40, 40, 676) + m(estado, 128, 692, 40)
    c += pieza(40, 730, 440, t(texto, 15, 700) + t(sub, 15, 400, "#D8D8F0"))
    return c


def live_prop():
    voz = shot(LIVE, m("escucha", 126, 690, 40))
    bandeja = shot(LIVE, _live("2 borradores listos", " · Guárdalos en la Bandeja", "creado"))
    registros = shot(LIVE, _live("Guardado", " · Taxi S/ 12.00 en Cuenta Principal", "primero"))
    return [("Voz (Yala IA)", voz), ("Bandeja", bandeja), ("Registros", registros)]


# 27 · Live Activity
L(id="live", t="Live Activity", cara="escucha", estado_final="ajustado", grupo="ajustado",
  hoy=S(LIVE), prop=live_prop,
  pidio="Pero también dejaría el logo. Logo + mascota. No solo en las de IA, también en bandeja y registros.",
  cambio="El logo de Yala se queda y Yala IA va a su lado, en las tres Live Activities: la de voz, la de la Bandeja y la de registros.",
  nota="La de voz es la captura real. La de la Bandeja y la de registros están armadas con el mismo marco y el logo real.",
  hace="Logo y cara juntos arriba a la izquierda. La cara cambia con lo que pasa: escucha, deja borradores, guarda.",
  dice="Lo que dice hoy cada Live Activity.",
  cuando="Mientras dura cada una.")


def widget(con):
    w = (f'<div class="pz wg" style="left:{q(100)};top:{q(320)};width:{q(320)};height:{q(320)};border-radius:{q(48)}"></div>')
    w += pieza(130, 350, 260, t("Hoy", 15, 600, G))
    w += pieza(130, 380, 260, t("3 gastos", 28, 700)) + pieza(130, 426, 260, t("Comidas en 62 %", 15, 400, G))
    if con:
        w += m("reposo", 360, 570, 78) + pieza(130, 580, 180, t("Racha: 6 días", 14, 600, "#2DD4BF"))
    return shot(LIVE, w)


# 28 · Widget
L(id="widget", t="Widget", cara="reposo", estado_final="despues", grupo="aceptado", hoy_real=False,
  hoy=lambda: widget(False), prop=lambda: widget(True),
  nota="Elegiste B: llega después, con las rachas de 2.5. Va dibujado: el widget de hoy no tiene esta forma.",
  hace="Yala IA en reposo en la esquina del widget, junto a la racha.",
  dice="«Hoy van 3 gastos. Comidas, en 62 %.» Con «Ocultar montos», sin cifras.",
  cuando="Con las rachas, en 2.5.")

for i, x in enumerate(LUGARES, 1):
    x["n"] = str(i)
