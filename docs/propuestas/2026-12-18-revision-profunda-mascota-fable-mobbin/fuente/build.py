"""Genera index.html de la revisión profunda de la mascota (18-dic-2026, card YAL-618).

    python3 docs/propuestas/2026-12-18-revision-profunda-mascota-fable-mobbin/fuente/build.py

Cómo se arman las maquetas (lección del 14-dic: nada de textos superpuestos):
  - Cada pantalla es una pila vertical de TRAMOS de captura real (img/, Yala Dev, simulador iPhone 17 Pro, 18-dic) y,
    entre ellos, la pieza nueva en HTML. Nada se pinta encima de un texto de la captura: lo nuevo ocupa su propio sitio
    y empuja lo de abajo, como lo haría en la app.
  - Lo único que va encima de una captura es un botón entero sobre otro botón (la Gota sobre el círculo de Yala IA del
    «+», o junto al «+»), nunca sobre texto.
  - La Gota es el SVG de formas.py de la tercera vuelta (docs/propuestas/2026-12-14-mascota-yala-fiel/fuente/), que es
    de donde MascotaDibujo.swift copió sus coordenadas. Se importa sin tocarlo.
  - El fondo de cada pieza nueva sale del píxel de la captura justo encima y justo debajo (magick).
"""
import html
import os
import subprocess
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
IMG = os.path.join(RAIZ, "img")
FIEL = os.path.join(RAIZ, "..", "2026-12-14-mascota-yala-fiel", "fuente")
sys.path.insert(0, FIEL)
import formas  # noqa: E402

MOB = "https://mobbin.com/screens/"


def e(t):
    return html.escape(t, quote=True)


_cache = {}


def color(img, y, x=6):
    """Color de la captura en (x, y) puntos (las jpg van a 2x)."""
    k = (img, x, y)
    if k not in _cache:
        ruta = os.path.join(IMG, img + ".jpg")
        y2 = max(0, min(int(y * 2), 1747))
        out = subprocess.run(["magick", ruta, "-crop", f"1x1+{int(x * 2)}+{y2}", "+repage", "-format", "%[hex:u.p]",
                              "info:"], capture_output=True, text=True, check=True).stdout.strip()
        _cache[k] = "#" + out[:6]
    return _cache[k]


# Estados de formas.py ↔ MascotaEstado de la app.
ESTADO = {"reposo": "reposo", "ayuda": "ayuda", "propone": "propone", "loHizo": "creado", "pasado": "pasado",
          "bienvenida": "bienvenida", "grupo": "grupo", "hito": "hito", "pensando": "pensando"}


def gota(estado="reposo", lado=56, cls="", sombra=True):
    svg = formas.demo("gota", ESTADO.get(estado, estado), sombra=sombra)
    return f'<span class="gw {cls}" style="width:{lado}px;height:{lado}px">{svg}</span>'


# ------------------------------------------------------------------ tramos

def cap(img, y0, y1):
    return ("cap", img, y0, y1)


def pieza(contenido, pad="12px 16px"):
    return ("html", contenido, pad)


def tel(*tramos, pie="", capas=""):
    """Una pantalla compuesta. `capas` va encima (solo botones sobre botones, posición absoluta en puntos)."""
    partes = []
    previo = None
    for i, t in enumerate(tramos):
        if t[0] == "cap":
            _, img, y0, y1 = t
            partes.append(f'<div class="tr" style="height:{y1 - y0}px"><img src="img/{img}.jpg" alt="" '
                          f'style="margin-top:-{y0}px"></div>')
            previo = t
        else:
            _, contenido, pad = t
            arriba = color(previo[1], previo[3] - 1) if previo else "#060612"
            sig = next((s for s in tramos[i + 1:] if s[0] == "cap"), None)
            abajo = color(sig[1], sig[2] + 1) if sig else arriba
            partes.append(f'<div class="nuevo" style="background:linear-gradient({arriba},{abajo});padding:{pad}">'
                          f'{contenido}</div>')
    return (f'<figure class="tel"><div class="pantalla">{"".join(partes)}{capas}</div>'
            + (f'<figcaption>{pie}</figcaption>' if pie else "") + '</figure>')


def solo(img, y0=0, y1=874, pie=""):
    return tel(cap(img, y0, y1), pie=pie)


# ------------------------------------------------------------------ piezas nuevas

def habla(texto, lado=56, estado="reposo", globo="a", extra="", nombre=False, cls=""):
    """La Gota que habla: a la izquierda, del tamaño pedido, con su globo."""
    quien = '<span class="quien">Yala IA</span>' if nombre else ""
    if globo == "c":  # sin globo: la tarjeta entera, con la Gota dentro
        return f'<div class="habla sin {cls}">{gota(estado, lado)}<div class="cuerpo">{quien}<div class="txt">{texto}</div>{extra}</div></div>'
    return (f'<div class="habla {cls}">{gota(estado, lado)}<div class="globo g{globo}">{quien}'
            f'<div class="txt">{texto}</div>{extra}</div></div>')


def pregunta():
    return '<span class="q" aria-hidden="true">?</span>'


def anillo(n):
    return f'<span class="anillo" aria-hidden="true">{n}</span>'


def botones(*b):
    return '<div class="btns">' + "".join(f'<span class="{"pri" if i == 0 else "sec"}">{e(x)}</span>'
                                          for i, x in enumerate(b)) + "</div>"


def chevron(t):
    return f'<div class="link">{e(t)} <span aria-hidden="true">›</span></div>'


SALUD = "<b>Tu salud financiera está en 100.</b> Vas bien: sigue registrando para mantenerla."
INSIGHT = "<b>Comidas fuera va al 90 %.</b> Te quedan S/ 179.00: unos S/ 12.79 al día hasta el 31 dic."
RESUMEN_IA = "Este mes llevas S/ 120 en Transporte, un 20 % más que el mes pasado. La mayor parte es Taxi."
CHAT_RESP = ("Este mes llevas <b>S/ 120</b> en Transporte, un <b>20% más</b> que el mes pasado (antes S/ 100)."
             "<br><br>La mayor parte es <b>Taxi</b>: S/ 85 en 6 viajes.")


def chat_respuesta():
    return (f'<div class="chat">{gota("loHizo", 40)}<div class="chat-c"><span class="quien">Yala IA</span>'
            f'<div class="burbuja">{CHAT_RESP}</div></div></div>')


# ------------------------------------------------------------------ decisiones

def decision(num, titulo, porque, opciones, rec, nota=""):
    ops = "".join(
        f'<div class="op{" rec" if letra == rec else ""}"><div class="op-h"><span class="letra">{num}{letra}</span>'
        f'<b>{e(nombre)}</b>{"<span class=chip>Recomendada</span>" if letra == rec else ""}</div>'
        f'<p>{desc}</p>{maqueta}</div>'
        for letra, nombre, desc, maqueta in opciones)
    return (f'<section class="dec" id="d{num}"><h3><span class="n">{num}</span>{e(titulo)}</h3><p class="porque">{porque}</p>'
            f'<div class="ops">{ops}</div>{f"<p class=nota>{nota}</p>" if nota else ""}</section>')


def construir():
    arriba = cap("30-panel-sin-mascota", 230, 326)
    abajo = cap("30-panel-sin-mascota", 420, 520)
    d1 = [
        ("A", "56 pt a la izquierda, con globo",
         "El tamaño «mediano» que ya existe. Cabe en cualquier lista, se lee la cara y respeta el tope de 64 pt de las pantallas de uso.",
         tel(arriba, pieza(habla(SALUD, 56, extra=anillo(100))), abajo)),
        ("B", "80 pt, protagonista",
         "Como Duolingo o Finch: la Gota manda en el bloque. Más presencia, pero empuja la pantalla hacia abajo y pide subir el tope de 64 pt.",
         tel(arriba, pieza(habla(SALUD, 80, extra=anillo(100))), abajo)),
        ("C", "44 pt asomada sobre la tarjeta",
         "Como Me+: la Gota se apoya en el borde de arriba y el texto queda en la tarjeta. Ocupa poco, pero se lee más como adorno que como quien habla.",
         tel(arriba, pieza(habla(SALUD, 44, globo="c", extra=anillo(100), cls="asoma"), "34px 16px 12px"), abajo)),
    ]
    d2 = [
        ("A", "Del color de las tarjetas, con cola",
         "El mismo fondo y borde que las tarjetas de hoy; la cola apunta a la Gota. Se integra sin romper el Liquid Glass.",
         tel(arriba, pieza(habla(SALUD, 56, extra=anillo(100))), abajo)),
        ("B", "Claro, con cola",
         "Como Duolingo y Speak: blanco con texto oscuro. Salta a la vista en el tema oscuro; en el claro se confunde con cualquier tarjeta.",
         tel(arriba, pieza(habla(SALUD, 56, globo="b", extra=anillo(100))), abajo)),
        ("C", "Sin globo: la Gota dentro de la tarjeta",
         "Lo que hace hoy Planificación, pero a 56 pt. Es lo más sobrio y lo que menos «habla».",
         tel(arriba, pieza(habla(SALUD, 56, globo="c", extra=anillo(100))), abajo)),
    ]
    intro = "Te explico la diferencia entre <b>tu saldo</b> y <b>tu dinero</b> con un ejemplo."
    fila_q = tel(cap("30-panel-sin-mascota", 124, 172))
    d3 = [
        ("A", "Vuelve el «?» y la Gota te explica dentro",
         "El botón vuelve a ser el «?» de siempre (arriba, captura real con la mascota apagada). Al tocarlo, la hoja abre con la Gota hablando.",
         fila_q + tel(cap("04-panel-ayuda-saldo", 0, 134), pieza(habla(intro, 56, "ayuda")),
                      cap("04-panel-ayuda-saldo", 140, 520))),
        ("B", "Vuelve el «?» y nada más",
         "Como antes del 14-dic: el «?» y la hoja de hoy, sin Gota. Es lo mínimo, pero la explicación sigue sin voz.",
         fila_q + solo("04-panel-ayuda-saldo", 0, 520)),
        ("C", "Vuelve el «?» y la Gota grande arriba de la hoja",
         "Como Fable al presentar a Scout: la Gota de 96 pt en la cabecera, sin globo. Presencia fuerte, pero no dice nada.",
         fila_q + tel(cap("04-panel-ayuda-saldo", 0, 134), pieza(f'<div class="centro">{gota("ayuda", 96)}</div>'),
                      cap("04-panel-ayuda-saldo", 140, 520))),
    ]
    e_arriba = cap("09-estadisticas-ia", 532, 566)
    e_abajo = cap("09-estadisticas-ia", 736, 800)
    d4 = [
        ("A", "La Gota de 56 pt te lo dice",
         "Cada dato o resumen de IA sale de su globo. Si hay dos, son dos globos de la misma Gota, como en un chat.",
         tel(e_arriba, pieza(habla(INSIGHT, 56, "propone", extra=chevron("Ver presupuesto"))
                             + habla(RESUMEN_IA, 56, "loHizo", nombre=True, cls="sigue")), e_abajo)),
        ("B", "Cabecera «Yala IA» con cara de 28 pt",
         "Como Fable con Scout: el nombre y la cara chica encima de las tarjetas. Firma clara, sin ocupar mucho.",
         tel(e_arriba, pieza(f'<div class="firma">{gota("reposo", 28, sombra=False)}<b>Yala IA</b></div>'
                             f'<div class="tarjeta"><div class="txt">{INSIGHT}</div>{chevron("Ver presupuesto")}</div>'
                             f'<div class="tarjeta"><div class="txt">{RESUMEN_IA}</div></div>'), e_abajo)),
        ("C", "Como hoy, con una sola firma",
         "Se quedan las tarjetas de hoy (captura) y todas las salidas de IA llevan la misma marca chica: hoy conviven la Gota de 20 pt y la chispa genérica. Lo mínimo.",
         solo("10-estadisticas-observaciones-ia", 232, 590)),
    ]
    chat_a = tel(cap("17-chat-conversacion", 0, 252), pieza(chat_respuesta(), "4px 16px 8px"),
                 cap("17-chat-conversacion", 405, 470))
    chat_b = tel(cap("16-chat-vacio", 0, 192),
                 pieza(f'<div class="centro">{gota("bienvenida", 96)}</div>'
                       f'<div class="chat">{gota("reposo", 28, sombra=False)}<div class="chat-c"><div class="burbuja">'
                       f'Hola, soy Yala IA. Puedo ayudarte con esto:</div></div></div>', "8px 16px 6px"),
                 cap("16-chat-vacio", 274, 350))
    d5 = [
        ("A", "Cara de 40 pt y su nombre en cada respuesta", "Como Scout en Fable: cara reconocible y «Yala IA» encima de lo que dice.", chat_a),
        ("B", "Se presenta grande al abrir el chat", "Como Fable, Speak o Brainly: la Gota de 96 pt saluda una vez; las respuestas siguen con la cara de hoy.", chat_b),
        ("C", "Las dos", "Se presenta grande al abrir y después firma cada respuesta con cara y nombre.", chat_b + chat_a),
    ]
    # El círculo dorado de Yala IA en la hoja del «+»: centro (334, 686) pt, 60 pt. El «+»: centro (350, 753), 56 pt.
    fab_a = tel(cap("02-fab-hoja", 590, 790),
                capas=f'<div class="capa" style="left:304px;top:66px;width:60px;height:60px">'
                      f'<span class="circulo-oro">{gota("reposo", 48, "viva", sombra=False)}</span></div>')
    fab_b = tel(cap("14-panel-vacio", 596, 874),
                capas=f'<div class="capa" style="left:322px;top:60px;width:56px;height:56px">'
                      f'<span class="fab-gota">{gota("reposo", 48, "viva", sombra=False)}</span></div>')
    fab_c = tel(cap("14-panel-vacio", 596, 874),
                capas=f'<div class="capa" style="left:326px;top:86px;width:48px;height:48px">'
                      f'{gota("reposo", 48, "viva")}</div>')
    d6 = [
        ("A", "Dentro del «+»: Yala IA es la Gota",
         "Lo literal: en la hoja y en el abanico del «+», el círculo dorado de Yala IA lleva la Gota viva en vez de la chispa. Sin botón nuevo, pero solo se ve al abrir el «+».", fab_a),
        ("B", "Botón propio: la Gota flota encima del «+»",
         "La Gota viva sobre el «+», en su propio círculo; tocarla abre el chat. Siempre visible, pero recupera el botón aparte que se quitó el 2-dic al unificar el «+».", fab_b),
        ("C", "La Gota sentada sobre el «+»",
         "Una sola pila: la Gota (48 pt, toque de 48) se apoya en el «+» y abre el chat; el «+» sigue abriendo la hoja, donde Yala IA también es la Gota (A). Siempre visible sin sumar otro círculo.", fab_c),
    ]
    pestanas = ["Panel", "Estadísticas", "Planificación", "Compartido", "Bandeja", "Chat"]
    niveles = {"A": ["siempre"] * 6, "B": ["si hay algo"] * 5 + ["siempre"],
               "C": ["siempre + saludo"] + ["siempre"] * 5}

    def tabla(letra):
        return '<div class="pres">' + "".join(
            f'<div class="pres-f"><span>{p}</span><span class="{"si" if v.startswith("siempre") else "av"}">{v}</span></div>'
            for p, v in zip(pestanas, niveles[letra])) + "</div>"

    d7 = [
        ("A", "Habla en cada pestaña",
         "Cada pestaña tiene siempre una Gota que dice lo más útil del momento: el dato de «Para decidir hoy», el aviso de presupuesto, quién te debe, lo pendiente de la Bandeja.", tabla("A")),
        ("B", "Solo cuando hay algo que decir",
         "Sale con un aviso, un dato o una respuesta de IA; si no hay nada, no está. Más sobria, pero en un mes tranquilo vuelve a sentirse ausente.", tabla("B")),
        ("C", "A, más un saludo al abrir",
         "Como A, y la primera vez del día te saluda en el Panel con una frase de tus datos. Más cálida; hay que escribir esas frases.", tabla("C")),
    ]
    return "".join([
        decision(1, "Tamaño y posición de la Gota que habla",
                 "Pediste que no sea enana y que esté a la izquierda, como quien habla. Hoy mide de 20 a 36 pt casi siempre.", d1, "A",
                 "Con texto de accesibilidad la Gota se esconde y el texto se queda con el sitio, como ya hace la regla de hoy."),
        decision(2, "Cómo es el globo", "El globo es lo que la convierte en quien te habla: sin él es una viñeta.", d2, "A"),
        decision(3, "Cómo vuelven los «?»",
                 "La mascota no sirve solo como botón. Hoy tocar la Gota abre una hoja donde la Gota no aparece.", d3, "A"),
        decision(4, "Las salidas de IA y los datos destacados",
                 "Hoy, en la misma pantalla de Estadísticas, un resumen de IA lleva la Gota de 20 pt y otro la chispa genérica.", d4, "A"),
        decision(5, "La Gota en el chat de Yala IA", "Es donde hablas con ella: tiene que tener cara y nombre.", d5, "C"),
        decision(6, "El botón de Yala IA en el «+»",
                 "Pediste que el botón de Yala IA sea la mascota moviéndose. Las tres están animadas: respira, parpadea y salta un poco cada ~12 s. Con «Reducir movimiento», quieta.",
                 d6, "C",
                 "Medido el 15-dic en el iPhone 14: cada Gota animada cuesta ~2 % de CPU mientras se ve. Por eso la del «+» sería la única que se mueve; las que hablan en la pantalla saludan al aparecer y se quedan quietas."),
        decision(7, "Cuánta presencia en cada pantalla",
                 "Pediste presencia continua y cálida. Esto decide si la Gota está siempre o solo cuando tiene algo que decir.", d7, "A"),
    ])


def pantallas():
    p = []

    def par(titulo, hoy, prop, txt):
        p.append(f'<section class="zona"><h3>{e(titulo)}</h3><p>{txt}</p><div class="par"><div><span class="et">Hoy</span>{hoy}</div>'
                 f'<div><span class="et et-p">Propuesta</span>{prop}</div></div></section>')

    par("Panel", solo("01-panel", 0, 520),
        tel(cap("30-panel-sin-mascota", 0, 326), pieza(habla(SALUD, 56, extra=anillo(100))),
            cap("30-panel-sin-mascota", 420, 520)),
        "Los cinco (i) con la Gota vuelven a ser «?». «Tu salud financiera» deja de ser una tarjeta muda: te lo dice la Gota.")
    par("Estadísticas", solo("09-estadisticas-ia", 532, 800),
        tel(cap("09-estadisticas-ia", 532, 566),
            pieza(habla(INSIGHT, 56, "propone", extra=chevron("Ver presupuesto"))
                  + habla(RESUMEN_IA, 56, "loHizo", nombre=True, cls="sigue")),
            cap("09-estadisticas-ia", 736, 800)),
        "«Para decidir hoy» y el «Resumen con IA» salen de la misma Gota. Se acaba la mezcla de Gota diminuta y chispa genérica.")
    par("Planificación · Presupuestos", solo("11-planificacion", 300, 560),
        tel(cap("11-planificacion", 300, 342),
            pieza(habla("Movilidad pasó por S/ 3,108.00. ¿Lo ajustamos o lo dejas así este mes?", 56, "pasado",
                        extra=botones("Ajustar", "Dejar así"))
                  + habla("<b>Presupuestos para ti.</b> Te propongo S/ 450.00 al mes para Salidas con amigos.", 56,
                          "propone", extra=chevron("Ver propuesta"), cls="sigue")),
            cap("11-planificacion", 536, 600)),
        "Es la pantalla donde ya habla en primera persona: solo crece de 36 a 56 pt y gana su globo.")
    par("Bandeja de Entrada", solo("12-bandeja", 60, 420),
        tel(cap("12-bandeja", 60, 126),
            pieza(f'<div class="titulo-l">Bandeja de Entrada {pregunta()}</div>'
                  + habla("Aquí llega lo que apunté por ti: voz, fotos, Apple Pay y pagos que vencen. Revísalo y guárdalo.", 56,
                          "ayuda"), "6px 16px 12px"),
            cap("12-bandeja", 226, 420)),
        "La explicación del título la dice la Gota, en primera persona (texto sugerido). El (i) del título vuelve a ser «?».")
    par("Bandeja vacía", solo("13-bandeja-vacia", 280, 760),
        tel(cap("13-bandeja-vacia", 280, 300),
            pieza(habla("<b>Sin borradores pendientes.</b> Aquí llega lo que apunte por ti: voz, fotos, Apple Pay, Siri y pagos planificados.",
                        96, "reposo"), "40px 16px 40px"),
            cap("13-bandeja-vacia", 584, 760)),
        "Un vacío de pantalla completa admite la Gota grande: 96 pt, que la regla de hoy ya permite fuera de las pantallas de uso.")
    par("Chat de Yala IA", solo("17-chat-conversacion", 0, 470),
        tel(cap("17-chat-conversacion", 0, 252), pieza(chat_respuesta(), "4px 16px 8px"),
            cap("17-chat-conversacion", 405, 470)),
        "Cara de 40 pt y su nombre en cada respuesta; al abrir el chat vacío, la Gota grande se presenta (decisión 5).")
    par("Compartido · Grupos", solo("18-grupos", 230, 560),
        tel(cap("18-grupos", 230, 396),
            pieza(habla("Beto y Ana te deben en <b>Viaje a Cusco</b>. También te deben en <b>Viaje a Lima</b>.", 56, "grupo")),
            cap("18-grupos", 456, 560)),
        "La frase de quién te debe ya existe con una Gota de 28 pt como viñeta; pasa a ser la Gota hablando. El botón «Yala IA» del grupo cambia la chispa por la Gota.")
    par("Bienvenida", solo("21-bienvenida", 0, 470),
        tel(cap("21-bienvenida", 0, 326),
            pieza(habla("<b>¡Hola! Soy Yala IA.</b> ¿Cómo te llamo?", 96, "bienvenida"), "8px 16px 16px"),
            cap("21-bienvenida", 400, 470)),
        "La primera vez que la conoces, protagonista (96 pt) y hablando, como Speak, Finch o Duolingo. La cara de 40 pt de la cabecera se queda.")
    return "".join(p)


# ------------------------------------------------------------------ auditoría y referencias

AUDITORIA = [
    ("Panel", ["01-panel", "05-panel-abajo"], "Cinco Gotas, todas dentro de un (i): «Tu saldo hoy», «Saldo», «Pagos», «Presupuestos» y «Últimos registros». «Tu salud financiera» es un consejo sin Gota.", "≈20 pt", "Botón"),
    ("Lo que abre el (i)", ["04-panel-ayuda-saldo"], "Al tocar la Gota de «Tu saldo hoy» se abre la explicación… y la Gota no está.", "—", "Ausente"),
    ("Botón «+»", ["02-fab-hoja", "03-fab-abanico"], "Yala IA es un círculo dorado con la chispa genérica, en la hoja y en el abanico.", "—", "Ausente"),
    ("Estadísticas", ["06-estadisticas", "09-estadisticas-ia", "10-estadisticas-observaciones-ia", "07-estadisticas-abajo"], "«Para decidir hoy» va sin Gota. El «Resumen con IA» trae una Gota de ≈20 pt; la «Observación» de IA, la chispa. «Junta los nombres parecidos con Yala IA», chispa.", "≈20 pt", "Viñeta"),
    ("Planificación", ["11-planificacion"], "En el aviso de presupuesto y en «Presupuestos para ti» la Gota habla en primera persona, pero a 36 pt y sin globo.", "36 pt", "Remitente chico"),
    ("Bandeja", ["12-bandeja", "13-bandeja-vacia"], "Gota en el (i) del título; la explicación de debajo no es suya. Vacía: Gota de 56 pt centrada, de adorno. «Apunta desde tu IA», chispa.", "≈20 / 56 pt", "Botón / adorno"),
    ("Chat de Yala IA", ["16-chat-vacio", "17-chat-conversacion"], "Cara de 28 pt junto a cada respuesta, sin nombre ni presentación. Arriba, el chat ya tiene su «?».", "28 pt", "Remitente chico"),
    ("Compartido", ["18-grupos", "19-grupo-detalle", "20-grupo-saldos"], "Gota de 28 pt como viñeta de «Beto y Ana te deben». En el grupo, el botón «Yala IA» lleva la chispa. Saldos: nada.", "28 pt", "Viñeta"),
    ("Vacíos", ["14-panel-vacio", "15-panel-vacio-abajo"], "Los vacíos de los widgets llevan la Gota de ≈32 pt sobre el texto (43 pantallas usan esa pieza). Otros vacíos del mismo Panel, un icono.", "≈32 pt", "Adorno"),
    ("Consejos del Panel", ["23-panel-consejos"], "«Pérdida por tipo de cambio» y «Para subirla, intenta guardar algo» son consejos sin Gota.", "—", "Ausente"),
    ("Bienvenida", ["21-bienvenida"], "Yala IA se presenta como cara de cabecera de 40 pt («¡Hola! Soy Yala IA»).", "40 pt", "Avatar"),
    ("Hitos", ["24-hito"], "La Gota de 48 pt, viva, sentada en el anillo de «¡50 registros!». Es lo más cercano a lo que pides.", "48 pt", "Protagonista chica"),
]

SIN_CAPTURA = [
    ("Primeros pasos", "el mazo no salió con los ganchos de prueba ni con el perfil mínimo, y no se insistió para no gastar el tiempo de simulador. En el código, su tarjeta lleva la Gota de 28 pt «ayuda»."),
    ("Ajustes › Personalización › Yala IA", "los toques no llegaron a los botones de la barra superior. En el código: la Gota de 64 pt animada arriba y los cuatro interruptores (todo, vacíos, presupuestos, grupos)."),
    ("Avisos y tutoriales", "la hoja de permiso de avisos solo sale dentro de un tutorial. En el código: Gota de 56 pt animada en esa hoja y de 40 pt en la cabecera de las guías."),
]

REFERENCIAS = [
    ("Fable: qué aporta y qué no", [
        ("fable-scout-grande", "Fable", MOB + "de7a0c24-1cb0-43fc-b261-c5d679640e68", "Scout, la IA de Fable, se presenta con el personaje grande."),
        ("fable-scout-chat", "Fable", MOB + "ac5aa351-c98b-42e7-8f2e-faf193d003b1", "Después firma con cara y nombre encima de cada mensaje."),
        ("fable-biblioteca-vacia", "Fable", MOB + "e7beb4fd-4b22-4c72-bcb6-9aff9db0e735", "Su vacío usa una ilustración de una lectora, no a Scout."),
        ("fable-perfil-tip", "Fable", MOB + "e171a9f7-54c6-4846-971d-21e3fc928878", "El consejo del perfil va con una chispa genérica, sin Scout."),
    ]),
    ("La mascota a la izquierda, hablando", [
        ("duolingo-duo-izquierda-math", "Duolingo", MOB + "d191305b-ec16-4ecd-8e1a-41372f5bdea8", "Duo a la izquierda y su globo con cola: él te presenta el curso."),
        ("duolingo-personaje-izquierda", "Duolingo", MOB + "f5200842-1447-4757-8f2e-90aa72d1d69a", "El mismo patrón en cada ejercicio: personaje grande y globo."),
        ("ahead-mascota-izquierda", "Ahead", MOB + "c41a9137-81c5-4fe1-b5f4-e586b3a128f9", "La mascota comenta encima de un dato («Halfway to your results!»)."),
        ("gohenry-finanzas-avatar", "GoHenry", MOB + "3264627d-412d-445a-a094-3f5ff3ee7bd9", "En una app de dinero, el personaje firma cada mensaje con su cara."),
    ]),
    ("Se presenta grande, como protagonista", [
        ("speak-presentacion", "Speak", MOB + "2ff2142a-53ef-4e63-acf0-24a0b8f137f1", "«Hey there! I'm Speak Tutor»: personaje grande con su globo."),
        ("finch-cabecera-globo", "Finch", MOB + "9ecb7f36-b877-4095-afe1-8b876f9ee18f", "El pajarito encabeza cada sección y te habla."),
        ("finch-pregunta", "Finch", MOB + "076dbd90-543b-40b3-8c3b-950a76673efb", "Te pregunta con su globo; las respuestas son tarjetas."),
        ("duolingo-burbuja-arriba", "Duolingo", MOB + "24aaae49-d6dd-479e-913d-55740b8b25fc", "Duo al centro con el globo encima, a pantalla completa."),
    ]),
    ("Presencia continua mientras usas la app", [
        ("duolingo-camino-duo-junto", "Duolingo", MOB + "f482c76d-09ea-43b4-a3b5-85538d9ff763", "En el camino de lecciones Duo está siempre al lado, no solo en los avisos."),
        ("alan-mascota-boton", "Alan", MOB + "f166c8b0-f78e-4e07-905c-28fe994db0fd", "El oso protagoniza la portada y además tiene su botón propio junto a la barra."),
        ("headspace-asoma-grafico", "Headspace", MOB + "b75a7b40-8532-4a61-9bf8-d1ec31239757", "El personaje asoma en el gráfico vacío y explica qué saldrá ahí."),
        ("meplus-asoma-tarjeta", "Me+", MOB + "41b9d871-bc97-4bb6-a9d4-0efdbb3efcb3", "La mascota se asoma por encima de la tarjeta de la tarea."),
    ]),
    ("Las apps de finanzas firman su IA con una chispa (como Yala hoy)", [
        ("lloyds-chispa-generica", "Lloyds", MOB + "82aa6b57-e3ed-4064-8331-b77512a19e5c", "«Explore your spending»: chispa genérica para la IA."),
        ("origin-chispa-generica", "Origin", MOB + "5f9407fb-dfbe-45cb-b013-c0eddc1a8da8", "«Ask Sidekick»: otra vez la chispa de cuatro puntas."),
        ("yazio-tips", "Yazio", MOB + "cb7f3ca6-18c3-4d5a-8530-c8f8d9d7493b", "Fuera de finanzas, los consejos llegan con el personaje encima."),
        ("brainly-mascota-saludo", "Brainly", MOB + "2a77912a-676f-417e-bc80-16c7c017f3fa", "La IA de Brainly saluda con su mascota a la izquierda y el texto al lado."),
    ]),
]

OTRAS_MOBBIN = [  # las del encargo que no se descargaron (se citan igual)
    ("Duolingo · «How are you learning math?»", MOB + "ce101753-63a5-4c96-bf23-33f584d0a4ba"),
    ("Duolingo · «Can you practice every day?»", MOB + "e319cd42-df5e-4862-ad4a-9cffdc5234d2"),
    ("Finch · «Hugs are cheepity nice!»", MOB + "f965b193-0c5c-4427-b2df-2479a2df0c25"),
    ("Finch · «You are not alone»", MOB + "fe719020-e54f-43c2-92bd-d1df2ab097f5"),
    ("Headspace · bienvenida con el personaje grande", MOB + "ff050862-a7b9-49c4-8dda-298003d3d232"),
]


def ref(img, app, url, que):
    return (f'<figure class="ref"><a href="{url}"><img src="referencias/{img}.jpg" alt="{e(app)} en Mobbin" loading="lazy"></a>'
            f'<figcaption><b>{e(app)}</b>. {e(que)} <a href="{url}">Ver en Mobbin</a></figcaption></figure>')


def tamanos():
    filas = [
        ("Dentro de un (i) o como (i), 18–22 pt", 23, "dec"),
        ("Cara o viñeta de 28 pt", 6, "dec"),
        ("Entre 32 y 48 pt", 10, "med"),
        ("56 pt (vacíos, errores, avisos)", 7, "med"),
        ("64 pt (Ajustes, primer registro)", 2, "pro"),
        ("Con globo, hablando", 0, "pro"),
    ]
    m = max(f[1] for f in filas)
    return "".join(f'<div class="barra"><span class="bl">{e(t)}</span><span class="bv"><i class="b-{c}" style="width:{max(n / m * 100, 1.5):.0f}%"></i>'
                   f'<b>{n}</b></span></div>' for t, n, c in filas)


def pagina():
    def leer(n):
        with open(os.path.join(AQUI, n), encoding="utf-8") as f:
            return f.read()

    aud = "".join(
        '<article class="aud"><div class="aud-imgs">'
        + "".join(f'<img src="img/{i}.jpg" alt="{e(z)}, hoy" loading="lazy">' for i in imgs)
        + f'</div><div class="aud-t"><h4>{e(z)}</h4><p>{e(q)}</p><div class="aud-m"><span>Tamaño <b>{e(t)}</b></span>'
          f'<span>Papel <b>{e(r)}</b></span></div></div></article>'
        for z, imgs, q, t, r in AUDITORIA)
    sin = "".join(f"<li><b>{e(z)}</b>: {e(t)}</li>" for z, t in SIN_CAPTURA)
    refs = "".join(f'<h3>{e(g)}</h3><div class="refs">{"".join(ref(*r) for r in rs)}</div>' for g, rs in REFERENCIAS)
    otras = "".join(f'<li><a href="{u}">{e(t)}</a></li>' for t, u in OTRAS_MOBBIN)

    portada_hoy = solo("01-panel", 120, 420)
    portada_prop = tel(cap("30-panel-sin-mascota", 120, 326), pieza(habla(SALUD, 56, extra=anillo(100))),
                       cap("30-panel-sin-mascota", 420, 470))

    t = leer("plantilla.html")
    for k, v in {
        "{{ANIM}}": leer("animaciones.css"), "{{ESTILO}}": leer("estilo.css"),
        "{{PORTADA_HOY}}": portada_hoy, "{{PORTADA_PROP}}": portada_prop,
        "{{TAMANOS}}": tamanos(), "{{AUDITORIA}}": aud, "{{SIN_CAPTURA}}": sin,
        "{{REFERENCIAS}}": refs, "{{OTRAS}}": otras, "{{DECISIONES}}": construir(), "{{PANTALLAS}}": pantallas(),
        "{{GOTA_DEMO}}": gota("reposo", 120, "viva"),
        "{{GOTAS_SVG}}": "".join(gota(s, 56) for s in ["reposo", "bienvenida", "ayuda", "propone", "pensando", "hito"]),
    }.items():
        t = t.replace(k, v)
    with open(os.path.join(RAIZ, "index.html"), "w", encoding="utf-8") as f:
        f.write(t)
    print("index.html:", len(t) // 1024, "KB")


if __name__ == "__main__":
    pagina()
