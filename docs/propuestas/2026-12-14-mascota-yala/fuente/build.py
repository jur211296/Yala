"""Genera index.html de la propuesta «La mascota de Yala» (14-dic-2026).

    python3 docs/propuestas/2026-12-14-mascota-yala/fuente/build.py

Lee las formas de formas.py, los nombres revisados de nombres.json y las capturas de ../img/ y ../referencias/.
El HTML resultante es un solo fichero con imágenes por ruta relativa: es la copia del artifact publicado.
"""
import html
import json
import os
import re

from formas import (ACC_NOMBRE, ACCESORIOS, COLOR_NOMBRE, COLORES, DEFAULT, ESTADOS, EXPR_NOMBRE, FORMAS,
                    PALETA_FORMA, demo, mascota)

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
REPO = os.path.abspath(os.path.join(RAIZ, "..", "..", ".."))
E = html.escape
FORMA_REC = "ranura"


# ------------------------------------------------------------------ datos

def burbuja(texto, cls=""):
    return f'<div class="bb {cls}">{E(texto)}</div>'


def m(state, forma=FORMA_REC, w=16, x=50, y=50, color=None):
    """Mascota colocada sobre una captura: x, y = centro en %; w = ancho en % del ancho de la captura."""
    return (f'<div class="ov-m" style="left:{x}%;top:{y}%;width:{w}%">'
            f'{demo(forma, state, color=color, cls="ov-svg")}</div>')


def tapa(x, y, w, h, fondo, r=0, extra=""):
    """Rectángulo que tapa una zona de la captura. Coordenadas en puntos del iPhone (402 × 874)."""
    return (f'<div class="tapa" style="left:{x / 4.02:.2f}%;top:{y / 8.74:.2f}%;width:{w / 4.02:.2f}%;'
            f'height:{h / 8.74:.2f}%;background:{fondo};border-radius:{r / 4.02:.2f}cqw">{extra}</div>')


LUGARES = [
    dict(id="vacios", n="1", t="Pantallas vacías", img="02-panel-vacio.jpg",
         hoy="El Panel sin registros: un icono gris y «Aquí aparecerán tus datos».",
         ov=tapa(28, 500, 346, 158, "linear-gradient(#11112a,#0d0d1d)",
                 extra='<div class="tapa-in">' + demo(FORMA_REC, "ayuda", cls="ov-inl")
                 + '<p>Aquí verás cómo va tu saldo cuando registres tu primer gasto.</p>'
                 + '<span class="chip-ov">Registrar un gasto</span></div>'),
         muestra="La mascota en «Ayuda», dentro de la tarjeta vacía, en el sitio del icono gris.",
         dice="«Aquí verás cómo va tu saldo cuando registres tu primer gasto.» Y un botón que lleva al formulario.",
         sale="En cualquier pantalla o tarjeta sin datos: Panel, Estadísticas, Registros, Presupuestos sin presupuestos.",
         calla="Con el primer dato desaparece sola. Nunca en una tarjeta que ya tiene cifras.",
         valor="Convierte un hueco gris en una invitación concreta: dice qué hacer y adónde lleva."),
    dict(id="errores", n="2", t="Errores que no son tuyos", img="04-error.jpg",
         hoy="Registros cuando falla la lectura: un triángulo de aviso y el texto.",
         ov=tapa(165, 450, 72, 64, "linear-gradient(#0a0929,#070923)") + m("error", w=18, x=50, y=54.6),
         muestra="La mascota con cara de «Uy» y una nube tachada, en el sitio del triángulo. El texto y «Reintentar» siguen igual.",
         dice="El texto de hoy ya no culpa a nadie: «No pudimos cargar tus registros». Se queda tal cual.",
         sale="Cuando falla algo que no depende de ti: leer los datos, la red, el servidor, Yala IA no disponible.",
         calla="En los errores de un formulario («falta el monto») no sale: ahí el texto basta y una cara distrae.",
         valor="Baja el susto de un error sin quitarle seriedad: la cara dice «esto es nuestro», no «hiciste algo mal»."),
    dict(id="primero", n="3", t="Primer registro", img="03c-guardado.jpg",
         hoy="La pantalla «Gasto guardado» tras guardar un registro.",
         ov=m("primero", w=26, x=50, y=19) + tapa(50, 250, 302, 34, "#060612",
                                                 extra='<div class="tapa-txt">Tu primer registro quedó guardado</div>'),
         muestra="Encima de la cifra, la mascota recibe el registro: en la alcancía, la boleta entra por la ranura.",
         dice="«Tu primer registro quedó guardado», en el sitio de «Gasto guardado».",
         sale="Una sola vez en la vida: al guardar el primer registro en Yala, venga del formulario, la voz o la foto.",
         calla="Del segundo registro en adelante no vuelve. Sin confeti ni sonido.",
         valor="Marca el único hito que de verdad cuesta: empezar. Una vez basta para que se recuerde."),
    dict(id="bandeja", n="4", t="Bandeja al día", img="05b-bandeja-vacia.jpg", extra_img="05-bandeja.jpg",
         hoy="La Bandeja vacía: un icono de bandeja y «Sin borradores pendientes».",
         ov=tapa(165, 410, 72, 66, "#060612") + m("reposo", w=19, x=50, y=50.5),
         muestra="La mascota en reposo, en el sitio del icono. Si acabas de guardar el último borrador, sonríe una vez.",
         dice="Nada nuevo: el texto de hoy ya explica qué llega aquí.",
         sale="Solo con la Bandeja vacía. Con borradores pendientes no aparece: la lista manda.",
         calla="Con un borrador en la lista. Nunca sobre un importe ni encima de «Guardar los listos».",
         valor="Da cierre a la tarea: «todo al día» se siente distinto de «aquí no hay nada»."),
    dict(id="presupuestos", n="5", t="Presupuestos", img="06-presupuestos.jpg",
         hoy="Planificación › Presupuestos, con dos presupuestos pasados y la tarjeta «Presupuestos para ti».",
         ov=tapa(30, 346, 346, 84, "linear-gradient(#1b1b43,#161635)", r=16,
                 extra='<div class="tapa-row">' + demo(FORMA_REC, "pasado", cls="ov-inl sm")
                 + '<div><p><b>Movilidad pasó por S/ 3,030.</b> ¿Lo ajustamos o lo dejas así este mes?</p>'
                 + '<span class="chip-ov">Ajustar</span> <span class="chip-ov ghost">Dejar así</span></div></div>'),
         muestra="Una tarjeta con la mascota serena, arriba de la lista, en el sitio de «Presupuestos para ti».",
         dice="Cerca: «Comidas fuera va en 90 % y faltan 8 días.» Pasado: «Movilidad pasó por S/ 3,030. ¿Lo ajustamos o lo dejas así este mes?»",
         sale="Al entrar a Presupuestos después de que uno cruce el 90 % o el 100 %. Una vez por presupuesto y período.",
         calla="Cuando respondes o la cierras. Nunca en el Panel, nunca en rojo y nunca regaña.",
         valor="Propone una salida («ajustar» o «dejarlo») en vez de solo mostrar una barra roja."),
    dict(id="yalaia", n="6", t="Yala IA", img="07-yala-ia.jpg",
         hoy="El chat de Yala IA: saludo y, aquí, el aviso de servicio no disponible del simulador.",
         ov=tapa(30, 296, 342, 150, "#060612",
                 extra='<div class="tapa-in">' + demo(FORMA_REC, "pensando", cls="ov-inl lg")
                 + '<p class="dim">Buscando en tus registros…</p></div>'),
         muestra="Mientras Yala IA prepara la respuesta, la mascota pensando con tres puntos. Si el servicio falla, cara de «Uy».",
         dice="Nada propio: los puntos ya dicen que está trabajando. La respuesta la da Yala IA, no la mascota.",
         sale="Entre tu pregunta y la respuesta, y en el error de servicio.",
         calla="En cuanto llega la respuesta. No pone cara a cada mensaje ni opina de lo que contestó Yala IA.",
         valor="Hace visible la espera sin inventar una segunda voz: Yala IA sigue siendo quien habla."),
    dict(id="ajustes", n="7", t="Ajustes", img="08-ajustes.jpg", mock=True,
         hoy="Ajustes hoy. La mascota entra por Ajustes › Personalización, que ya existe.",
         muestra="Una pantalla «Mascota» con la vista previa, el interruptor para mostrarla y lo que se personaliza.",
         dice="«Te acompaño en estos sitios. Apágame cuando quieras.»",
         sale="Al abrir Ajustes › Personalización › Mascota. Mantener pulsada la mascota en cualquier sitio lleva aquí.",
         calla="Es la única pantalla donde siempre está: es la suya.",
         valor="Un solo sitio para apagarla, cambiarle el color y el nombre, y elegir dónde aparece."),
]

EXTRAS = [
    dict(id="x-widget", t="Widget de pantalla de inicio", rec="A",
         o=[("A", "Después, con las rachas de la 2.5"), ("B", "Ya, en la primera versión"), ("C", "Nunca")],
         d="La mascota en el widget pequeño, con los días seguidos registrando. Sin rachas, el widget no tiene nada que contar.",
         mock="widget"),
    dict(id="x-live", t="Live Activity", rec="A",
         o=[("A", "No"), ("B", "Sí, mientras se importan o sincronizan datos")],
         d="Una Live Activity es para algo que está pasando ahora mismo. La mascota no lo es; en la isla solo sumaría ruido.",
         mock="live"),
    dict(id="x-compartido", t="Compartido (Grupos)", rec="A",
         o=[("A", "Después, cuando funcione en lo personal"), ("B", "Ya, en la primera versión"), ("C", "Nunca")],
         d="Un «cuentas claras» cuando un grupo queda a cero. Nunca en la imagen que se comparte con otros: ahí habla Yala en tercera persona.",
         mock="grupo"),
]

COMPORTAMIENTO = [
    ("A", "Discreta", "Habla solo en los nueve momentos de abajo, una burbuja por pantalla y sesión, y se calla siete días donde la ignores dos veces.", True),
    ("B", "Más presente", "Además comenta tus registros del día («Hoy van 3») y saluda cada mañana.", False),
    ("C", "Mínima", "Solo en vacíos y errores, sin burbujas: nunca dice nada.", False),
]

PERSONALIZACION = [
    ("A", "Color, accesorio y nombre gratis; accesorios de temporada como Pro más adelante", True),
    ("B", "Todo gratis, siempre", False),
    ("C", "El color gratis; accesorios y nombre propio solo con Pro", False),
]

REFERENCIAS = [
    ("r01-tiimo-compania-en-la-esquina", "Tiimo", "92e196c8-3689-45c1-8869-449f9b7207c4", "50a40ee6-705d-4ade-8a57-4362ae96256f",
     "Compañía en la esquina", "Una gotita lila con ojos acompaña la lista del día sin taparla.", "tomar"),
    ("r02-finch-casa-y-metas", "Finch", "62797eb5-a84b-44de-8b68-e00178a8bc60", "7d6b1b1e-41e7-49bd-8526-d88301daeab6",
     "La mascota vive al lado de las metas", "El personaje está en la pantalla, pero las metas siguen siendo lo que se lee primero.", "tomar"),
    ("r03-finch-se-va-de-aventura", "Finch", "62797eb5-a84b-44de-8b68-e00178a8bc60", "5275f370-a309-40e4-abb8-da971add7f95",
     "Ausencia sin culpa", "Cuando no estás, la mascota «se va de aventura»: nada se muere ni se pierde.", "tomar"),
    ("r04-finch-celebra-poco", "Finch", "62797eb5-a84b-44de-8b68-e00178a8bc60", "7a26f89e-1a83-48f0-aa53-1eafcab796fc",
     "Celebrar poco", "Un «Hooray» breve y una cifra pequeña. La celebración no tapa la pantalla.", "tomar"),
    ("r05-finch-burbuja-con-nombre", "Finch", "62797eb5-a84b-44de-8b68-e00178a8bc60", "1272c4c3-83f3-47a6-94e8-b35d0f3ff469",
     "La burbuja lleva su nombre", "Cada mensaje dice quién habla. Ayuda a que el nombre propio se aprenda solo.", "tomar"),
    ("r06-duolingo-proteger-racha", "Duolingo", "688f6e68-12be-4b63-80b7-8377c8482911", "64e6436a-7982-437f-862b-62748636aa0e",
     "Racha protegida", "Proteger la racha sin castigar. Útil para las rachas de la 2.5, no para la primera versión.", "tomar"),
    ("r07-duolingo-icono-de-premio", "Duolingo", "688f6e68-12be-4b63-80b7-8377c8482911", "4d8b862f-103a-4f0c-a23d-4fa68d2211d0",
     "Cosmética como premio", "Elegir el icono de la app como premio: personalizar sin vender funciones.", "tomar"),
    ("r08-duolingo-asoma-en-el-reporte", "Duolingo", "688f6e68-12be-4b63-80b7-8377c8482911", "c69cb672-d814-435e-814e-cb4502471425",
     "Asoma en el reporte", "El personaje se asoma al borde de una pantalla de datos sin tocar las cifras.", "tomar"),
    ("r09-cleo-presupuesto-pasado", "Cleo", "38773bf7-217f-4ae9-8e15-196bb30d0160", "6fe5e280-5d39-4257-948a-1c375b05feb4",
     "Calavera junto al gasto de más", "Una calavera al lado de «overspent»: burla el error. Yala no lo hace.", "evitar"),
    ("r10-cleo-vicios-en-ahorro", "Cleo", "38773bf7-217f-4ae9-8e15-196bb30d0160", "a22d0773-1f33-4846-b490-71c4a59462aa",
     "«Convierte tus vicios en ahorro»", "Moraliza el gasto. El tono de Yala es adulto: no juzga en qué gastas.", "evitar"),
    ("r11-forest-tienda-cosmetica", "Forest", "87c28848-4d1d-45a1-87c4-b71bf168c931", "5026f9ce-4e0e-49a5-ae9e-d4d253ce1387",
     "Tienda de cosméticos", "Árboles que se compran con monedas del juego. Buen modelo para accesorios opcionales.", "tomar"),
    ("r12-forest-el-arbol-muere", "Forest", "87c28848-4d1d-45a1-87c4-b71bf168c931", "909fee38-1c4e-4b29-aa73-ae505c3acdbd",
     "«El árbol de todos morirá»", "Culpa como motor. La mascota de Yala nunca enferma, muere ni se entristece por ti.", "evitar"),
    ("r13-opal-gema-como-hito", "Opal", "3cd5ac67-b82e-481c-b1fb-6c817ac87321", "56b8946f-b0a6-4a63-b663-88c11e993f84",
     "Un objeto como hito", "«First Gem»: el primer logro se marca con un objeto, no con fuegos artificiales.", "tomar"),
    ("r14-kakaopay-personaje-junto-al-bot", "Kakao Pay", "60f0c395-ca81-4228-9016-dcd7a8f48f32", "45ebbe30-6640-436d-b106-a38cd271e10a",
     "Personaje junto al asistente", "Un personaje pequeño al lado del chip para preguntarle al bot. La pregunta manda; el personaje acompaña.", "tomar"),
    ("r15-kakaopay-personaje-de-marca", "Kakao Pay", "60f0c395-ca81-4228-9016-dcd7a8f48f32", "342ee06f-3c8d-425c-82d5-24368c7c5b85",
     "Personaje de marca en una app de pagos", "Prueba de que una app de dinero seria puede tener personaje sin perder confianza.", "tomar"),
]


def leer_nombres():
    ruta = os.path.join(AQUI, "nombres.json")
    with open(ruta, encoding="utf-8") as f:
        return json.load(f)


# ------------------------------------------------------------------ piezas HTML

def radios(dec_id, opciones, rec):
    out = []
    for k, t in opciones:
        out.append(f'<label class="r"><input type="radio" name="r-{dec_id}" value="{E(k)}"> '
                   f'<span>{E(k) if k == t else E(k) + " · " + E(t)}{" <em>(recomendada)</em>" if k == rec else ""}</span></label>')
    return "".join(out)


def bloque_decision(dec_id, titulo, opciones, rec, por_que):
    return (f'<div class="pick" data-dec="{dec_id}" data-rec="{E(rec)}"><div class="pick-h"><b>Tu elección · {E(titulo)}</b>'
            f'<span class="pill">Recomendada: {E(rec)}</span></div><p class="small why">{por_que}</p>'
            f'<div class="ch">{radios(dec_id, opciones, rec)}</div>'
            f'<textarea id="n-{dec_id}" maxlength="600" placeholder="Nota (opcional)" aria-label="Nota sobre {E(titulo)}"></textarea></div>')


def mock_ajustes():
    swatches = "".join(f'<i style="background:{COLORES[c]}" class="{"on" if c == "indigo" else ""}"></i>'
                       for c in PALETA_FORMA[FORMA_REC])
    return f'''<div class="phone mock-aj"><div class="aj-top"><span class="aj-back">‹ Personalización</span><b>Mascota</b><span></span></div>
<div class="aj-prev">{demo(FORMA_REC, "saludo", cls="aj-svg")}<div class="bb sm">Te acompaño en estos sitios. Apágame cuando quieras.</div></div>
<div class="aj-g"><div class="aj-r"><span>Mostrar la mascota</span><span class="tg on"></span></div>
<div class="aj-r"><span>Nombre</span><span class="aj-v">Por defecto ›</span></div></div>
<div class="aj-h">Color</div><div class="aj-g"><div class="aj-sw">{swatches}</div></div>
<div class="aj-h">Accesorio</div><div class="aj-g"><div class="aj-r"><span>Chalina</span><span class="aj-v">›</span></div></div>
<div class="aj-h">Dónde aparece</div><div class="aj-g">
<div class="aj-r"><span>Pantallas vacías y errores</span><span class="tg on"></span></div>
<div class="aj-r"><span>Bandeja y presupuestos</span><span class="tg on"></span></div>
<div class="aj-r"><span>Yala IA</span><span class="tg on"></span></div></div>
<p class="aj-f">La forma es la misma para todos, para que se reconozca en cualquier sitio.</p></div>'''


def mock_extra(kind):
    if kind == "widget":
        return (f'<div class="xw"><div class="xw-w">{demo(FORMA_REC, "reposo", cls="xw-svg")}'
                '<b>3 días</b><span>seguidos registrando</span></div><p class="small">Widget pequeño · 2.5</p></div>')
    if kind == "live":
        return (f'<div class="xw"><div class="xw-isla"><span class="xi-m">{demo(FORMA_REC, "pensando", cls="xi-svg")}</span>'
                '<span>Importando 120 registros…</span></div><p class="small">Isla dinámica · no recomendado</p></div>')
    return (f'<div class="xw"><div class="xw-g">{demo(FORMA_REC, "meta", cls="xw-svg")}<div><b>Viaje a Cusco</b>'
            '<span>Cuentas claras: nadie debe nada.</span></div></div><p class="small">Grupo · después</p></div>')


def seccion_lugares():
    out = []
    for L in LUGARES:
        hoy = f'<figure><figcaption>Hoy</figcaption><div class="shot"><img src="img/{L["img"]}" alt="{E(L["hoy"])}" loading="lazy"></div></figure>'
        if L.get("mock"):
            prop = f'<figure><figcaption>Propuesta</figcaption>{mock_ajustes()}</figure>'
        else:
            prop = (f'<figure><figcaption>Propuesta</figcaption><div class="shot"><img src="img/{L["img"]}" alt="" loading="lazy">'
                    f'{L["ov"]}</div></figure>')
        extra = ""
        if L.get("extra_img"):
            extra = (f'<figure class="mini"><figcaption>Con borradores: no aparece</figcaption><div class="shot">'
                     f'<img src="img/{L["extra_img"]}" alt="La Bandeja con dos borradores, sin mascota" loading="lazy"></div></figure>')
        filas = "".join(f'<div><dt>{a}</dt><dd>{E(L[b])}</dd></div>' for a, b in
                        (("Qué muestra", "muestra"), ("Qué dice", "dice"), ("Cuándo sale", "sale"),
                         ("Cuándo se calla", "calla"), ("Por qué aporta", "valor")))
        dec = bloque_decision("l-" + L["id"], L["t"],
                              [("A", "Sí, así"), ("B", "Solo el texto, sin mascota"), ("C", "Aquí no")], "A",
                              "Es uno de los siete lugares que decidiste el 14 de noviembre; aquí se ve cómo quedaría.")
        out.append(f'<article class="dc lugar" id="lugar-{L["id"]}"><h3><span class="num">{L["n"]}</span>{E(L["t"])}</h3>'
                   f'<div class="duo">{hoy}{prop}{extra}</div><dl class="ficha">{filas}</dl>{dec}</article>')
    return "".join(out)


def seccion_extras():
    out = []
    for X in EXTRAS:
        dec = bloque_decision(X["id"], X["t"], X["o"], X["rec"], E(X["d"]))
        out.append(f'<article class="dc extra"><h3><span class="tag">Extra</span>{E(X["t"])}</h3>{mock_extra(X["mock"])}{dec}</article>')
    return "".join(out)


def seccion_formas():
    cols = []
    for fid, nombre, desc in FORMAS:
        exprs = "".join(f'<div class="ex">{mascota(fid, e, size=None, cls="ex-svg")}<span>{E(EXPR_NOMBRE[e])}</span></div>'
                        for e in EXPR_NOMBRE)
        rec = fid == FORMA_REC
        nota = ""
        if fid == "moneda":
            nota = '<p class="small warn">Reabre lo decidido el 14-nov (estilo Gota). Si la eliges, cambia esa decisión.</p>'
        if fid == "vidrio":
            nota = ('<p class="small warn">Choca con una regla medida: un vidrio dentro de algo que se desplaza se recalcula en cada '
                    'cuadro (en el iPhone 14, ~890 actualizaciones por cuadro con vidrio frente a ~126 sin él, 5-dic). Dentro de las '
                    'listas tendría que ir sólida.</p>')
        cols.append(f'<div class="forma {"rec" if rec else ""}"><div class="f-hero">{demo(fid, "saludo", cls="fh-svg")}</div>'
                    f'<h3>{E(nombre)}</h3>{"<span class=pill>Recomendada</span>" if rec else ""}<p class="small">{E(desc)}</p>{nota}'
                    f'<div class="exg">{exprs}</div></div>')
    return "".join(cols)


def seccion_nombres(N):
    filas = []
    for n in N["nombres"]:
        rev = "".join(f'<li><b>{E(k)}</b>: {E(v)}</li>' for k, v in n["revision"].items())
        filas.append(f'<tr class="{"rec" if n["nombre"] == N["recomendado"] else ""}"><td><b class="nm">{E(n["nombre"])}</b>'
                     f'{"<span class=pill>Recomendado</span>" if n["nombre"] == N["recomendado"] else ""}<p class="small">{E(n["razon"])}</p></td>'
                     f'<td><p class="small"><b>Español:</b> {E(n["es"])}</p><p class="small"><b>Inglés:</b> {E(n["en"])}</p></td>'
                     f'<td><ul class="rev">{rev}</ul></td><td><span class="risk r-{E(n["nivel"])}">{E(n["riesgo"])}</span>'
                     f'<p class="small">{E(n["abogado"])}</p></td></tr>')
    return "".join(filas)


def tabla_rendimiento(svg_bytes, css_bytes):
    filas = [
        ("Medido", "Una mascota dibujada en SVG en esta página", f"{svg_bytes:,} bytes de media por forma (sin comprimir)"),
        ("Medido", "Las animaciones de los diez estados (CSS de esta página)", f"{css_bytes:,} bytes"),
        ("Medido", "Paquete publicado de Lottie 4.6.1 (xcframework, todas las plataformas)", "55,189,302 bytes; versión estática 30,580,310"),
        ("Medido", "Paquete publicado de Rive 6.32.0 (xcframework, todas las plataformas)", "155,418,348 bytes"),
        ("Medido", "Vidrio dentro de una lista que se desplaza, iPhone 14 (5-dic, regla del repo)", "~890 actualizaciones por cuadro con vidrio; ~126 sin él"),
        ("Estimado", "Lo que Lottie o Rive suman de verdad a Yala", "Sin medir: el paquete trae todas las plataformas y arquitecturas. Se mide solo si el plan B hace falta."),
        ("Estimado", "Batería con SwiftUI nativo", "Sin medir. Se espera poca: anima 1-3 s al aparecer y luego se queda quieta, sin bucles. Se mide en el prototipo que decidiste el 14-nov."),
        ("Estimado", "Memoria por mascota en pantalla", "Sin medir. Son formas vectoriales sin imágenes; se mide en el mismo prototipo."),
    ]
    return "".join(f'<tr><td><span class="pill {"g" if a == "Medido" else "w"}">{a}</span></td><td>{E(b)}</td><td>{E(c)}</td></tr>'
                   for a, b, c in filas)


# ------------------------------------------------------------------ estilos y guion

def css_animaciones():
    ruta = os.path.join(REPO, "docs", "ux", "mascota-yalitto-2.3", "fuente", "estilo.css")
    with open(ruta, encoding="utf-8") as f:
        txt = f.read()
    ini = txt.index("/* ---------- animaciones de los estados ---------- */")
    fin = txt.index("/* tablas que pasan a tarjetas en el móvil */")
    base = txt[ini:fin]
    base = base.replace("body.slow{--d:8s}", "")
    extra = """
.yl{--d:4.8s}.slow .yl{--d:8s}
.st-primero .y-all,.st-meta .y-all{animation:hop var(--d) infinite}
.st-primero .x-pop,.st-meta .x-pop{animation:pop var(--d) infinite}
.st-primero .x-draw{stroke-dasharray:32;animation:draw var(--d) infinite}
.yl .x-slip{transform-box:fill-box;transform-origin:50% 50%}
.st-primero .x-slip{animation:slip var(--d) ease-in infinite}
@keyframes slip{0%,10%{transform:translateY(-30px);opacity:0}16%{opacity:1}34%{transform:translateY(54px);opacity:1}40%,100%{transform:translateY(64px);opacity:0}}
.st-pausa .y-body{animation:breathe 6s ease-in-out infinite}
.yl .x-z{transform-box:fill-box}
.st-pausa .x-z{animation:zz 3s ease-in-out infinite}
@keyframes zz{0%{transform:translateY(4px);opacity:0}30%,70%{opacity:1}100%{transform:translateY(-8px);opacity:0}}
.rm .yl *{animation:none!important}.rm .yl .f.main{opacity:1!important}.rm .yl .f:not(.main){opacity:0!important}
"""
    return base + extra


CSS = r"""
:root{color-scheme:light dark;
  --bg:light-dark(#F4F4F6,#0E0D1C);--card:light-dark(#FFFFFF,#18172B);--ink:light-dark(#16152B,#ECEBF7);
  --muted:light-dark(#5D5B78,#A3A1BF);--line:light-dark(#E2E1EE,#2B2945);--acc:light-dark(#4E4BD8,#8F8CFF);
  --acc-soft:light-dark(#ECEBFD,#25234A);--good:light-dark(#1D7A4A,#5BD08F);--warn:light-dark(#A35A00,#F2B35A);
  --bad:light-dark(#B4232F,#FF8A8A);--ink3:var(--muted);
  --f-d:"Space Grotesk",system-ui,sans-serif;--f-b:"Inter",system-ui,-apple-system,sans-serif}
:root[data-theme=light]{color-scheme:light}:root[data-theme=dark]{color-scheme:dark}
*{box-sizing:border-box;min-width:0}
html{scroll-padding-top:72px}
body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 var(--f-b);overflow-x:clip}
.band{padding:clamp(24px,4vw,48px) max(5vw,16px)}
.band+.band{padding-top:8px}
.wrap{max-width:1180px;margin:0 auto}
h1,h2,h3{font-family:var(--f-d);margin:0;line-height:1.08;text-wrap:balance}
h1{font-size:clamp(32px,5vw,50px)}h2{font-size:clamp(23px,3.2vw,30px);margin-bottom:10px}h3{font-size:19px}
p{margin:0 0 10px;text-wrap:pretty}.small{font-size:14px;color:var(--muted)}.lead{font-size:18px;max-width:760px}
a{color:var(--acc)}
.kicker{font:600 13px var(--f-b);letter-spacing:.08em;text-transform:uppercase;color:var(--acc);margin-bottom:8px}
.pill{display:inline-block;font:600 12px var(--f-b);padding:3px 9px;border-radius:99px;background:var(--acc-soft);color:var(--acc);margin:0 4px 4px 0;vertical-align:middle}
.pill.g{background:light-dark(#E3F4EA,#163323);color:var(--good)}.pill.w{background:light-dark(#FFF1DD,#3A2A12);color:var(--warn)}
.tag{font:600 12px var(--f-b);padding:2px 8px;border-radius:6px;background:var(--line);color:var(--muted);margin-right:8px;vertical-align:middle}
.warn{color:var(--warn)}
nav.top{position:sticky;top:0;z-index:20;background:color-mix(in srgb,var(--bg) 88%,transparent);backdrop-filter:blur(12px);border-bottom:1px solid var(--line)}
nav.top .wrap{display:flex;gap:6px;align-items:center;overflow-x:auto;padding:10px max(5vw,16px);scrollbar-width:none}
nav.top a{flex:none;white-space:nowrap;text-decoration:none;font:500 14px var(--f-b);color:var(--muted);padding:6px 10px;border-radius:8px}
nav.top a:hover{background:var(--acc-soft);color:var(--acc)}
.theme{margin-left:auto;display:flex;gap:4px;flex:none}.theme button{font:500 13px var(--f-b);border:1px solid var(--line);background:var(--card);color:var(--ink);border-radius:8px;padding:5px 9px;cursor:pointer}
.theme button[aria-pressed=true]{background:var(--acc);color:#fff;border-color:var(--acc)}
.hero{display:grid;grid-template-columns:1.1fr 1fr;gap:32px;align-items:center}
.hero-f{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;background:var(--card);border:1px solid var(--line);border-radius:22px;padding:18px}
.hero-f figure{margin:0;text-align:center}.hero-f figcaption{font-size:12px;color:var(--muted)}.hero-f .rec figcaption{color:var(--acc);font-weight:600}
.hero-f svg{width:100%;height:auto}
.sum{display:grid;gap:6px;margin:16px 0 0;font-size:15px}
.note{background:var(--card);border:1px solid var(--line);border-left:4px solid var(--acc);border-radius:12px;padding:14px 16px;margin:14px 0}
.dc{background:var(--card);border:1px solid var(--line);border-radius:22px;padding:clamp(16px,2.4vw,26px);margin:0 0 22px}
.dc h3{display:flex;align-items:center;gap:10px;margin-bottom:14px}
.num{display:inline-grid;place-items:center;width:30px;height:30px;border-radius:50%;background:var(--acc);color:#fff;font:700 15px var(--f-d)}
.duo{display:flex;gap:18px;flex-wrap:wrap;align-items:flex-start}
.duo figure{margin:0;flex:1 1 240px;max-width:300px}.duo figure.mini{flex:0 1 170px;max-width:190px}
figcaption{font:600 13px var(--f-b);color:var(--muted);margin-bottom:6px}
.shot{position:relative;container-type:inline-size;border-radius:9cqw;overflow:hidden;border:1px solid var(--line);background:#060612;aspect-ratio:402/874}
.shot img{display:block;width:100%;height:100%}
.tapa{position:absolute;display:grid;place-items:center;overflow:hidden}
.tapa-in{display:grid;justify-items:center;gap:1.6cqw;text-align:center;padding:0 4cqw}
.tapa-in p{margin:0;font:500 3.5cqw/1.35 var(--f-b);color:#ECEBF7}.tapa-in p.dim{color:#A3A1BF}
.tapa-txt{white-space:nowrap;font:500 4cqw var(--f-b);color:#B9B7D3;display:flex;align-items:center;gap:1.6cqw}
.tapa-txt::before{content:"";width:4.4cqw;height:4.4cqw;border-radius:50%;background:#FF2E93 url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 20 20'%3E%3Cpath d='M5 10l3.5 3.5L15 7' fill='none' stroke='white' stroke-width='2.6' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/svg%3E") center/80% no-repeat}
.tapa-row{display:flex;gap:2.4cqw;align-items:center;padding:0 3.4cqw;width:100%;text-align:left}
.tapa-row p{margin:0 0 1.4cqw;font:400 3.1cqw/1.35 var(--f-b);color:#D6D4EC}.tapa-row b{color:#fff;font-weight:600}
.ov-inl{width:13cqw;height:auto;flex:none}.ov-inl.sm{width:12cqw}.ov-inl.lg{width:19cqw}
.chip-ov{display:inline-block;font:600 3cqw var(--f-b);padding:1.2cqw 3cqw;border-radius:99px;background:#5B5EE4;color:#fff}
.chip-ov.ghost{background:transparent;border:1px solid #5B5EE4;color:#B9B7FF}
.ov-m{position:absolute;transform:translate(-50%,-50%)}.ov-m svg{width:100%;height:auto;display:block}
.ficha{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px 18px;margin:18px 0 0}
.ficha dt{font:600 12px var(--f-b);text-transform:uppercase;letter-spacing:.06em;color:var(--muted)}.ficha dd{margin:2px 0 0;font-size:15px}
.pick{margin-top:18px;border-top:1px dashed var(--line);padding-top:14px}
.pick-h{display:flex;justify-content:space-between;gap:10px;flex-wrap:wrap;align-items:center}
.why{margin:6px 0 8px}
.ch{display:flex;flex-wrap:wrap;gap:8px}
label.r{display:flex;gap:8px;align-items:flex-start;border:1px solid var(--line);border-radius:12px;padding:9px 12px;cursor:pointer;font-size:15px;background:var(--bg)}
label.r:has(input:checked){border-color:var(--acc);background:var(--acc-soft)}
label.r em{color:var(--acc);font-style:normal;font-weight:600}
label.r input{margin-top:4px;accent-color:var(--acc)}
textarea{width:100%;margin-top:10px;min-height:54px;border:1px solid var(--line);border-radius:12px;padding:10px;font:15px var(--f-b);background:var(--bg);color:var(--ink);resize:vertical}
.bb{background:#1C1B36;color:#ECEBF7;border-radius:14px;padding:8px 12px;font-size:14px;line-height:1.35;position:relative}
.phone{background:#060612;color:#ECEBF7;border-radius:34px;border:1px solid var(--line);padding:16px 14px;max-width:300px;aspect-ratio:402/874;overflow:hidden;font-size:13px}
.aj-top{display:flex;justify-content:space-between;align-items:center;margin:8px 2px 12px}.aj-back{color:#8F8CFF;font-size:12px}
.aj-prev{display:flex;gap:10px;align-items:center;margin:0 0 12px}.aj-svg{width:76px;flex:none}.bb.sm{font-size:12px}
.aj-g{background:#18172B;border-radius:12px;padding:2px 10px;margin-bottom:8px}
.aj-r{display:flex;justify-content:space-between;align-items:center;padding:8px 0;border-bottom:1px solid #2B2945}.aj-r:last-child{border:0}
.aj-v{color:#A3A1BF}.aj-h{font-size:11px;text-transform:uppercase;letter-spacing:.06em;color:#A3A1BF;margin:8px 4px 4px}
.tg{width:34px;height:20px;border-radius:99px;background:#3A3858;position:relative}.tg.on{background:#34C759}
.tg::after{content:"";position:absolute;top:2px;left:2px;width:16px;height:16px;border-radius:50%;background:#fff}.tg.on::after{left:16px}
.aj-sw{display:flex;gap:7px;padding:9px 0;flex-wrap:wrap}.aj-sw i{width:20px;height:20px;border-radius:50%;display:block}.aj-sw i.on{outline:2px solid #fff;outline-offset:2px}
.aj-f{font-size:11px;color:#A3A1BF;margin:8px 4px}
.extras{display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:20px}
.extras .dc{margin:0}
.xw{display:grid;justify-items:center;gap:8px;margin-bottom:6px}
.xw-w{width:150px;height:150px;border-radius:26px;background:linear-gradient(160deg,#25234A,#0E0D1C);color:#fff;display:grid;place-items:center;padding:12px;text-align:center;align-content:center}
.xw-w b{font:700 22px var(--f-d)}.xw-w span{font-size:11px;color:#A3A1BF}.xw-svg{width:64px}
.xw-isla{display:flex;gap:8px;align-items:center;background:#000;color:#fff;border-radius:99px;padding:8px 16px 8px 8px;font-size:13px}
.xi-svg{width:28px;display:block}
.xw-g{display:flex;gap:10px;align-items:center;background:#18172B;color:#ECEBF7;border-radius:16px;padding:10px 14px;max-width:290px}
.xw-g span{display:block;font-size:12px;color:#A3A1BF}
.player{display:grid;grid-template-columns:minmax(260px,1fr) 1.2fr;gap:24px;align-items:start}
.stage{border-radius:22px;padding:24px;display:grid;justify-items:center;gap:14px;min-height:340px;align-content:center;border:1px solid var(--line);transition:background .3s}
.stage.claro{background:#F4F4F6;color:#16152B}.stage.oscuro{background:#0E0D1C;color:#ECEBF7}
.stage .st-svg{width:min(220px,60vw);height:auto}
.stage .bb{max-width:320px;text-align:center}.stage.claro .bb{background:#fff;color:#16152B;box-shadow:0 1px 0 #E2E1EE,0 4px 14px rgba(20,20,60,.08)}
.seg{display:flex;flex-wrap:wrap;gap:6px;margin:0 0 10px}
.seg button{font:500 14px var(--f-b);border:1px solid var(--line);background:var(--bg);color:var(--ink);border-radius:10px;padding:7px 11px;cursor:pointer}
.seg button[aria-pressed=true]{background:var(--acc);border-color:var(--acc);color:#fff}
.ctl{display:flex;flex-wrap:wrap;gap:14px;align-items:center;margin:8px 0 14px;font-size:14px}
.ctl label{display:flex;gap:6px;align-items:center}
.ctl select{font:14px var(--f-b);border:1px solid var(--line);background:var(--bg);color:var(--ink);border-radius:8px;padding:5px 8px}
.st-info{display:grid;gap:8px;font-size:15px}.st-info b{display:block;font:600 12px var(--f-b);text-transform:uppercase;letter-spacing:.06em;color:var(--muted)}
.grid2{display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:20px}
ul.t{padding-left:20px;margin:6px 0}ul.t li{margin:5px 0}
table.t{width:100%;border-collapse:collapse;font-size:15px}
table.t th,table.t td{text-align:left;padding:10px 10px;border-bottom:1px solid var(--line);vertical-align:top}
table.t th{font:600 12px var(--f-b);text-transform:uppercase;letter-spacing:.06em;color:var(--muted)}
.cmp{display:grid;grid-template-columns:1fr 1fr;gap:0;border-radius:18px;overflow:hidden;border:1px solid var(--line)}
.cmp>div{padding:18px;display:flex;gap:16px;justify-content:center;flex-wrap:wrap}.cmp .cl{background:#F4F4F6}.cmp .os{background:#0E0D1C}
.cmp svg{width:84px;height:auto}
.formas{display:grid;grid-template-columns:repeat(4,1fr);gap:16px}
.forma{background:var(--card);border:1px solid var(--line);border-radius:20px;padding:16px}
.forma.rec{border:2px solid var(--acc)}
.f-hero svg{width:100%;max-width:150px;display:block;margin:0 auto 8px}
.forma h3{font-size:17px;margin-bottom:6px}
.exg{display:grid;grid-template-columns:repeat(4,1fr);gap:4px;margin-top:10px}
.ex{display:grid;justify-items:center;font-size:10.5px;color:var(--muted);text-align:center;line-height:1.2}.ex svg{width:100%;height:auto}
.nm{font:700 20px var(--f-d)}
ul.rev{margin:0;padding-left:16px;font-size:13px}ul.rev li{margin:2px 0}
.risk{display:inline-block;font:600 12px var(--f-b);padding:3px 9px;border-radius:99px}
.risk.r-bajo{background:light-dark(#E3F4EA,#163323);color:var(--good)}.risk.r-medio{background:light-dark(#FFF1DD,#3A2A12);color:var(--warn)}
.risk.r-alto{background:light-dark(#FDE4E6,#3B1519);color:var(--bad)}
tr.rec td{background:var(--acc-soft)}
.cust{display:grid;grid-template-columns:1fr 1fr;gap:20px;align-items:start}
.sw{display:flex;gap:8px;flex-wrap:wrap}.sw button{width:30px;height:30px;border-radius:50%;border:2px solid transparent;cursor:pointer;padding:0}
.sw button[aria-pressed=true]{border-color:var(--ink);box-shadow:0 0 0 2px var(--bg) inset}
.cust input[type=text]{font:15px var(--f-b);border:1px solid var(--line);background:var(--bg);color:var(--ink);border-radius:10px;padding:8px 10px;width:100%;max-width:260px}
.prev2{display:grid;grid-template-columns:1fr 1fr;border-radius:18px;overflow:hidden;border:1px solid var(--line)}
.prev2>div{padding:18px 10px;display:grid;justify-items:center;gap:6px;text-align:center}
.prev2 .cl{background:#F4F4F6;color:#16152B}.prev2 .os{background:#0E0D1C;color:#ECEBF7}
.prev2 svg{width:120px;height:auto}.prev2 .nmv{font:600 14px var(--f-d)}
.refs{display:grid;grid-template-columns:repeat(auto-fill,minmax(210px,1fr));gap:16px}
.ref{text-decoration:none;color:inherit;background:var(--card);border:1px solid var(--line);border-radius:16px;overflow:hidden;display:flex;flex-direction:column}
.ref img{width:100%;aspect-ratio:9/13;object-fit:cover;object-position:top;display:block;border-bottom:1px solid var(--line)}
.ref div{padding:10px 12px 12px;font-size:14px}.ref b{display:block;font-family:var(--f-d)}
.ref .app{font-size:12px;color:var(--muted)}
.ref.evitar{border-color:light-dark(#F3C2C6,#5A2228)}
.ref .lbl{font:600 11px var(--f-b);text-transform:uppercase;letter-spacing:.06em}.ref.tomar .lbl{color:var(--good)}.ref.evitar .lbl{color:var(--bad)}
.decs{display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));gap:10px;margin:14px 0}
.decs div{background:var(--bg);border:1px solid var(--line);border-radius:12px;padding:10px 12px;font-size:14px}
.decs b{display:block}.decs span{color:var(--acc);font-weight:600}
.btns{display:flex;gap:10px;flex-wrap:wrap;align-items:center}
.btns button{font:600 15px var(--f-b);border-radius:12px;padding:11px 16px;cursor:pointer;border:1px solid var(--acc)}
#allrec{background:var(--card);color:var(--acc)}#save{background:var(--acc);color:#fff}
#st{font-size:14px;color:var(--muted)}
.final{font-size:17px;max-width:820px}.final li{margin:8px 0}
.foot{color:var(--muted);font-size:13px;padding:30px 16px 80px;text-align:center}
@media (max-width:900px){.hero,.player,.cust{grid-template-columns:1fr}.formas{grid-template-columns:repeat(2,1fr)}}
@media (max-width:560px){.formas{grid-template-columns:1fr 1fr;gap:10px}.forma{padding:10px}.duo{gap:10px}.duo figure{max-width:none;flex:1 1 40%}.duo figure.mini{flex:0 1 48%;max-width:none}
 .hero-f{grid-template-columns:repeat(2,1fr)}table.t.stack thead{display:none}table.t.stack tr{display:block;border-bottom:1px solid var(--line);padding:8px 0}
 table.t.stack td{display:block;border:0;padding:4px 2px}.cmp{grid-template-columns:1fr}}
"""

JS = r"""
const $=s=>document.querySelector(s);
const esc=s=>String(s).replace(/[&<>"]/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;"}[c]));
/* tema */
document.querySelectorAll(".theme button").forEach(b=>b.onclick=()=>{const v=b.dataset.t;
 if(v==="auto")document.documentElement.removeAttribute("data-theme");else document.documentElement.dataset.theme=v;
 document.querySelectorAll(".theme button").forEach(x=>x.setAttribute("aria-pressed",x===b));});
/* reproductor de estados */
let forma="__FORMA__",estado="reposo";
const stage=$("#stage"),info=$("#st-info");
function pinta(){const e=EST.find(x=>x.id===estado);stage.querySelector(".st-m").innerHTML=SV[forma+"|"+estado];
 const bb=stage.querySelector(".bb");bb.textContent=e.dice||"";bb.hidden=!e.dice;
 info.innerHTML=`<div><b>Cuándo sale</b>${esc(e.sale)}</div><div><b>Qué dice</b>${e.dice?esc("«"+e.dice+"»"):"Nada: la cara basta."}</div><div><b>Cuándo se calla</b>${esc(e.calla)}</div>`;}
$("#seg-est").innerHTML=EST.map(e=>`<button type="button" data-k="${e.id}" aria-pressed="${e.id===estado}">${esc(e.nombre)}</button>`).join("");
$("#seg-est").onclick=ev=>{const b=ev.target.closest("button");if(!b)return;estado=b.dataset.k;
 $("#seg-est").querySelectorAll("button").forEach(x=>x.setAttribute("aria-pressed",x===b));pinta();};
$("#sel-forma").onchange=e=>{forma=e.target.value;pinta();};
$("#chk-lento").onchange=e=>document.body.classList.toggle("slow",e.target.checked);
$("#chk-rm").onchange=e=>document.body.classList.toggle("rm",e.target.checked);
$("#sel-fondo").onchange=e=>{stage.className="stage "+e.target.value;};
pinta();
/* personalización */
let col="indigo",acc="ninguno";
function pintaCust(){const s=CU[col+"|"+acc];$("#pv-cl").innerHTML=s;$("#pv-os").innerHTML=s;
 const n=($("#in-nombre").value||"").trim()||NOMBRE_DEF;document.querySelectorAll(".nmv").forEach(x=>x.textContent=n);}
$("#sw").innerHTML=COLS.map(c=>`<button type="button" data-c="${c[0]}" aria-pressed="${c[0]===col}" aria-label="${esc(c[2])}" title="${esc(c[2])}" style="background:${c[1]}"></button>`).join("");
$("#sw").onclick=e=>{const b=e.target.closest("button");if(!b)return;col=b.dataset.c;$("#sw").querySelectorAll("button").forEach(x=>x.setAttribute("aria-pressed",x===b));pintaCust();};
$("#sel-acc").onchange=e=>{acc=e.target.value;pintaCust();};
$("#in-nombre").oninput=pintaCust;
pintaCust();
/* decisiones */
const DEC=[...document.querySelectorAll(".pick")].map(p=>({id:p.dataset.dec,rec:p.dataset.rec,t:p.querySelector(".pick-h b").textContent.replace("Tu elección · ","")}));
const elec={};
function resumen(){$("#decs").innerHTML=DEC.map(d=>`<div><b>${esc(d.t)}</b>${elec[d.id]?`<span>${esc(elec[d.id])}</span>`:'<em class="small">Sin elegir</em>'}</div>`).join("");}
const setRadio=(id,k)=>{const r=document.querySelector(`input[name="r-${id}"][value="${CSS.escape(k)}"]`);if(r){r.checked=true;elec[id]=k;}};
document.querySelectorAll('.pick input[type=radio]').forEach(r=>r.onchange=()=>{elec[r.name.slice(2)]=r.value;resumen();});
resumen();
let db=null;
const stat=t=>{$("#st").textContent=t;};
$("#allrec").onclick=()=>{DEC.forEach(d=>setRadio(d.id,d.rec));resumen();stat("Marcado lo recomendado. Falta guardar.");};
$("#save").onclick=async()=>{
 if(!db){stat("Para guardar, ábrelo en claude.ai con tu cuenta.");return;}
 const ids=DEC.filter(d=>elec[d.id]);if(!ids.length){stat("Elige al menos una opción.");return;}
 stat("Guardando…");let ok=0;
 for(const d of ids){try{await db.doc("decisiones/"+d.id).set({opcion:elec[d.id],nota:($("#n-"+d.id).value||"").slice(0,600),cuando:new Date().toISOString()});ok++;}catch(e){}}
 stat(ok===ids.length?`Guardado: ${ok} de ${DEC.length}. Frank lo lee desde aquí.`:ok?`Se guardaron ${ok} de ${ids.length}. Vuelve a intentar.`:"No se pudo guardar. Solo el dueño puede guardar la elección.");
};
if(!(window.claude&&window.claude.use)){stat("Para guardar, ábrelo en claude.ai con tu cuenta.");}
else{
 const tm=setTimeout(()=>stat("No se pudo leer lo guardado; puedes guardar igual."),10000);
 window.claude.use("db").then(d=>{db=d;if(!db){clearTimeout(tm);stat("Para guardar, ábrelo en claude.ai con tu cuenta.");return;}
  db.collection("decisiones").get().then(q=>{clearTimeout(tm);let n=0;q.docs.forEach(s=>{const v=s.data();if(!DEC.some(x=>x.id===s.id))return;if(v.opcion){setRadio(s.id,String(v.opcion));n++;}const ta=$("#n-"+s.id);if(ta)ta.value=String(v.nota||"");});resumen();stat(n?`Ya hay ${n} elecciones guardadas. Puedes cambiarlas.`:"Aún no hay nada guardado.");}).catch(()=>{clearTimeout(tm);stat("No se pudo leer lo guardado; puedes guardar igual.");});
 }).catch(()=>{clearTimeout(tm);stat("Para guardar, ábrelo en claude.ai con tu cuenta.");});
}
"""


# ------------------------------------------------------------------ montaje

def construir():
    N = leer_nombres()
    nombre_def = N["recomendado"]

    est_js = [dict(id=e[0], nombre=e[1], sale=e[3], dice=e[4], calla=e[5]) for e in ESTADOS]
    sv = {f"{fid}|{e[0]}": demo(fid, e[0], cls="st-svg", label=f"Mascota, estado {e[1]}") for fid, _, _ in FORMAS for e in ESTADOS}
    cu = {f"{c}|{a}": mascota(FORMA_REC, "feliz", color=c, accesorio_=a, label=f"Vista previa en {COLOR_NOMBRE[c]}")
          for c in PALETA_FORMA[FORMA_REC] for a in ACCESORIOS}
    cols = [[c, COLORES[c], COLOR_NOMBRE[c]] for c in PALETA_FORMA[FORMA_REC]]

    svg_tam = [len(mascota(fid, "reposo").encode()) for fid, _, _ in FORMAS]
    anim = css_animaciones()

    hero = "".join(f'<figure class="{"rec" if fid == FORMA_REC else ""}">{demo(fid, "saludo")}<figcaption>{E(nombre)}</figcaption></figure>'
                   for fid, nombre, _ in FORMAS)
    cmp_cl = "".join(mascota(fid, "feliz") for fid, _, _ in FORMAS)
    estados_tabla = "".join(f'<tr><td><b>{E(e[1])}</b></td><td>{E(e[3])}</td><td>{E(e[4]) if e[4] else "—"}</td><td>{E(e[5])}</td></tr>'
                            for e in ESTADOS)
    refs = "".join(
        f'<a class="ref {k}" href="https://inspicado.com/reference/{app_id}/{scr}" target="_blank" rel="noopener">'
        f'<img src="referencias/{f}.jpg" alt="{E(app)}: {E(t)}" loading="lazy"><div><span class="lbl">{"Tomamos" if k == "tomar" else "Evitamos"}</span>'
        f'<b>{E(t)}</b><span class="app">{E(app)}</span><p class="small" style="margin:6px 0 0">{E(d)}</p></div></a>'
        for f, app, app_id, scr, t, d, k in REFERENCIAS)
    nombres_opts = [(n["nombre"], n["nombre"]) for n in N["nombres"]] + [("Otro", "Ninguno: quiero más opciones")]

    doc = f'''<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>La mascota de Yala: dónde, cómo, qué forma y qué nombre</title>
<meta name="claude:search" content="Propuesta de mascota para una app de finanzas personales de iPhone: en qué siete pantallas aparece (vacíos, errores, primer registro, bandeja, presupuestos, asistente de IA y ajustes) con capturas reales y la mascota dibujada encima, sus diez estados animados con reducir movimiento, cuatro formas (gota lisa, gota de vidrio, gota alcancía y moneda), diez nombres con revisión preliminar de marcas, personalización gratis y Pro, y quince referencias de otras apps. Cada punto tiene una opción recomendada y un selector que guarda la elección.">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&family=Space+Grotesk:wght@500;600;700&display=swap">
<style>{CSS}{anim}</style>
</head>
<body>
<nav class="top" aria-label="Secciones"><div class="wrap">
<a href="#donde">1 · Dónde</a><a href="#como">2 · Cómo</a><a href="#forma">3 · Forma</a><a href="#nombre">4 · Nombre</a>
<a href="#personal">5 · Personalización</a><a href="#refs">Referencias</a><a href="#decidir">Decidir</a>
<div class="theme" role="group" aria-label="Tema de la página"><button data-t="auto" aria-pressed="true">Auto</button><button data-t="light" aria-pressed="false">Claro</button><button data-t="dark" aria-pressed="false">Oscuro</button></div>
</div></nav>

<header class="band"><div class="wrap hero">
<div><div class="kicker">Propuesta · 14 de diciembre de 2026 · solo maquetas</div>
<h1>La mascota de Yala: dónde, cómo, qué forma y qué nombre</h1>
<p class="lead">Una compañera pequeña que aparece en siete sitios, habla poco y nunca regaña. Aquí está cada sitio con la pantalla real de hoy, cómo se mueve, cuatro formas, diez nombres y qué se personaliza.</p>
<div class="sum">
<div><b>Recomendación en una línea:</b> la <b>Gota alcancía</b>, discreta, en los siete sitios del 14-nov, con el nombre <b>{E(nombre_def)}</b> sujeto a revisión legal, y color, accesorio y nombre propio gratis.</div>
<div class="small">Lo del 14 de noviembre no se reabre: se hace, con estilo Gota y personalizable, en los siete sitios, en SwiftUI nativo con Rive como plan B. Lo único que lo tocaría es elegir la Moneda (lo marco donde aparece).</div>
</div></div>
<div class="hero-f" aria-label="Las cuatro formas propuestas">{hero}</div>
</div></header>

<section class="band" id="donde"><div class="wrap">
<div class="kicker">Parte 1</div><h2>Dónde aparece</h2>
<p class="lead">Siete sitios, los mismos que decidiste el 14-nov. Cada uno con la captura de hoy (Yala Dev en el simulador, datos de prueba) y la propuesta dibujada encima.</p>
<div class="note small">Regla para todos: nunca en el Panel, nunca encima de un importe, del teclado o de «Guardar», y nunca durante Primeros pasos, que ya es progresivo.</div>
{seccion_lugares()}
<h2 style="margin-top:34px">Extras, fuera de los siete</h2>
<p class="small">No se pidieron el 14-nov. Van aparte para que decidas si entran, y cuándo.</p>
<div class="extras">{seccion_extras()}</div>
</div></section>

<section class="band" id="como"><div class="wrap">
<div class="kicker">Parte 2</div><h2>Comportamiento</h2>
<p class="lead">Diez estados. Elige uno para verlo moverse; en la app cada animación dura 1-3 s y luego se queda quieta (aquí se repite para que la veas).</p>
<div class="dc"><div class="player">
<div><div id="stage" class="stage oscuro"><div class="st-m"></div><div class="bb"></div></div>
<div class="ctl"><label>Forma <select id="sel-forma">{"".join(f'<option value="{fid}"{" selected" if fid == FORMA_REC else ""}>{E(n)}</option>' for fid, n, _ in FORMAS)}</select></label>
<label>Fondo <select id="sel-fondo"><option value="oscuro">Oscuro</option><option value="claro">Claro</option></select></label>
<label><input type="checkbox" id="chk-lento"> Más lento</label><label><input type="checkbox" id="chk-rm"> Simular Reducir movimiento</label></div></div>
<div><div class="seg" id="seg-est" role="group" aria-label="Estados"></div><div class="st-info" id="st-info"></div></div>
</div></div>

<div class="dc"><h3>Los diez, de un vistazo</h3><div style="overflow-x:auto"><table class="t stack"><thead><tr><th>Estado</th><th>Cuándo sale</th><th>Qué dice</th><th>Cuándo se calla</th></tr></thead><tbody>{estados_tabla}</tbody></table></div></div>

<div class="grid2">
<div class="dc"><h3>Cuándo se calla</h3><ul class="t">
<li>Una burbuja por pantalla y por sesión, como mucho.</li>
<li>Si la ignoras dos veces seguidas en un sitio, se duerme ahí siete días.</li>
<li>Nunca en el Panel ni encima de un importe, el teclado o «Guardar».</li>
<li>Con «Ocultar montos» puesto, no dice cifras: «Movilidad pasó de su presupuesto».</li>
<li>Nunca manda notificaciones ni suena, y nunca te pide algo a cambio de un premio.</li>
<li>Durante Primeros pasos no aparece: el mazo ya guía.</li></ul></div>
<div class="dc"><h3>Cómo se apaga</h3><ul class="t">
<li>Ajustes › Personalización › Mascota › «Mostrar la mascota»: la apaga en toda la app.</li>
<li>En la misma pantalla, un interruptor por sitio (vacíos y errores, Bandeja y presupuestos, Yala IA).</li>
<li>Mantenerla pulsada en cualquier sitio: «Ocultar aquí» o «Ajustes de la mascota».</li></ul></div>
<div class="dc"><h3>Accesibilidad</h3><ul class="t">
<li><b>Reducir movimiento:</b> no se mueve; cambia de cara sin animación. Pruébalo arriba con «Simular Reducir movimiento».</li>
<li><b>VoiceOver:</b> la mascota es decoración y no se lee; la burbuja se lee como texto normal y sus botones tienen nombre.</li>
<li><b>Texto grande:</b> la burbuja crece y baja a su propia línea; la mascota no pasa de 64 pt y, si no cabe, se esconde. El texto manda.</li>
<li><b>Color:</b> nada depende solo del color. El presupuesto pasado no usa rojo.</li></ul></div>
</div>
<div class="dc"><h3>Claro y oscuro</h3><p class="small">Las cuatro formas sobre los dos fondos de Yala. La cara es siempre tinta oscura sobre color, así se lee en los dos.</p>
<div class="cmp"><div class="cl">{cmp_cl}</div><div class="os">{cmp_cl}</div></div></div>

<div class="dc"><h3>Rendimiento y batería</h3><p class="small">Solo cifras medidas; lo que no se midió está marcado como estimado.</p>
<div style="overflow-x:auto"><table class="t stack"><thead><tr><th></th><th>Qué</th><th>Cifra</th></tr></thead><tbody>{tabla_rendimiento(sum(svg_tam) // len(svg_tam), len(anim.encode()))}</tbody></table></div>
<p class="small" style="margin-top:10px">Lo que se deduce: dibujada con formas de SwiftUI, como decidiste el 14-nov, la mascota no añade librerías. Y la regla del vidrio pesa sobre la forma B.</p></div>

<div class="dc">{bloque_decision("comportamiento", "Comportamiento", [(k, t) for k, t, _, _ in COMPORTAMIENTO], "A",
        "La discreta encaja con el tono adulto de Yala: habla cuando hay algo útil que decir y luego se calla. " + " ".join(f"<b>{k} · {E(t)}:</b> {E(d)}" for k, t, d, _ in COMPORTAMIENTO))}</div>
</div></section>

<section class="band" id="forma"><div class="wrap">
<div class="kicker">Parte 3</div><h2>Forma</h2>
<p class="lead">Tres gotas y una alternativa que deja de serlo, todas con las mismas ocho expresiones. Responden a tu duda: la gota gusta, pero no habla de dinero.</p>
<div class="formas">{seccion_formas()}</div>
<div class="dc" style="margin-top:20px">{bloque_decision("forma", "Forma", [("A", "Gota lisa"), ("B", "Gota de vidrio"), ("C", "Gota alcancía"), ("D", "Moneda")], "C",
        "La alcancía conserva la gota que elegiste y le da una relación con el dinero sin hablar de ahorrar: tus registros entran por la ranura. La de vidrio choca con la regla medida del vidrio en listas, y la Moneda reabre lo decidido el 14-nov.")}</div>
</div></section>

<section class="band" id="nombre"><div class="wrap">
<div class="kicker">Parte 4</div><h2>Nombre</h2>
<p class="lead">Diez nombres con su razón, cómo suenan y una revisión rápida de marcas.</p>
<div class="note small"><b>Esto no es asesoría legal.</b> Es una búsqueda preliminar hecha el {E(N["fecha"])} en {E(N["fuentes"])}. {E(N["aviso"])}</div>
<div class="dc" style="overflow-x:auto"><table class="t stack"><thead><tr><th>Nombre</th><th>Cómo suena</th><th>Revisión preliminar</th><th>Riesgo y abogado</th></tr></thead><tbody>{seccion_nombres(N)}</tbody></table></div>
<div class="dc">{bloque_decision("nombre", "Nombre", nombres_opts, nombre_def, E(N["por_que"]))}</div>
</div></section>

<section class="band" id="personal"><div class="wrap">
<div class="kicker">Parte 5</div><h2>Personalización</h2>
<p class="lead">Decidiste que fuera personalizable. Esta es la propuesta de qué cambia, dónde y qué cuesta.</p>
<div class="dc"><div class="cust">
<div><h3 style="margin-bottom:10px">Pruébala</h3>
<p class="small" style="margin-bottom:6px">Color</p><div class="sw" id="sw" role="group" aria-label="Color"></div>
<p class="small" style="margin:14px 0 6px">Accesorio</p><select id="sel-acc" class="ctl" style="font:15px var(--f-b);border:1px solid var(--line);background:var(--bg);color:var(--ink);border-radius:10px;padding:7px 10px">{"".join(f'<option value="{a}">{E(ACC_NOMBRE[a])}</option>' for a in ACCESORIOS)}</select>
<p class="small" style="margin:14px 0 6px">Nombre propio</p><input type="text" id="in-nombre" maxlength="16" placeholder="{E(nombre_def)}" aria-label="Nombre propio de la mascota"></div>
<div class="prev2"><div class="cl"><div id="pv-cl"></div><span class="nmv"></span><span class="small" style="color:#5D5B78">Claro</span></div>
<div class="os"><div id="pv-os"></div><span class="nmv"></span><span class="small" style="color:#A3A1BF">Oscuro</span></div></div>
</div></div>
<div class="grid2">
<div class="dc"><h3>Qué cambia y qué no</h3><table class="t"><tbody>
<tr><td><b>Cambia</b></td><td>Color (ocho de la paleta de Yala), accesorio (cuatro y ninguno), nombre propio, dónde aparece y si aparece.</td></tr>
<tr><td><b>No cambia</b></td><td>La forma, las expresiones, el tamaño y lo que dice: una sola forma se reconoce en cualquier sitio y los textos los escribe Yala.</td></tr>
<tr><td><b>Dónde</b></td><td>Ajustes › Personalización › Mascota. Mantenerla pulsada lleva ahí.</td></tr></tbody></table></div>
<div class="dc"><h3>Gratis y Pro</h3><table class="t"><tbody>
<tr><td><span class="pill g">Gratis</span></td><td>Los ocho colores, los cuatro accesorios, el nombre propio y apagarla.</td></tr>
<tr><td><span class="pill">Pro, más adelante</span></td><td>Accesorios de temporada (Navidad, Fiestas Patrias), junto con las rachas de la 2.5, como dice el roadmap. Nunca una función.</td></tr>
</tbody></table></div></div>
<div class="dc">{bloque_decision("personalizacion", "Personalización", [(k, t) for k, t, _ in PERSONALIZACION], "A",
        "Lo que hace tuya a la mascota es gratis; Pro solo suma cosmética opcional, como pide el roadmap. Cobrar el nombre o el color la volvería un anuncio.")}</div>
</div></section>

<section class="band" id="refs"><div class="wrap">
<div class="kicker">Inspiración</div><h2>Referencias de otras apps</h2>
<p class="lead">Quince pantallas de apps publicadas, consultadas en Inspicado el {E(N["fecha"])}. No son diseños nuestros: cada una enlaza a su fuente y guardamos una copia local.</p>
<div class="refs">{refs}</div>
</div></section>

<section class="band" id="decidir"><div class="wrap">
<div class="kicker">Para decidir</div><h2>Recomendación</h2>
<ol class="final">
<li><b>Que aparezca en los siete sitios</b>, así como se ve arriba: en pantallas vacías, errores ajenos, el primer registro, la Bandeja al día, Presupuestos, la espera de Yala IA y su pantalla en Ajustes.</li>
<li><b>Discreta:</b> habla en nueve momentos, una vez por pantalla, y se duerme donde la ignores. Nunca regaña ni usa rojo.</li>
<li><b>La Gota alcancía:</b> la gota que ya te gusta, con una ranura por donde entran tus registros.</li>
<li><b>El nombre {E(nombre_def)}</b>, pero solo después de que un abogado revise los nombres marcados.</li>
<li><b>Color, accesorio y nombre propio gratis</b>; accesorios de temporada como Pro cuando lleguen las rachas.</li>
<li><b>Los extras, después:</b> widget con las rachas, Compartido cuando funcione en lo personal, y sin Live Activity.</li></ol>
<div class="dc"><h3>Tus elecciones</h3><div class="decs" id="decs"></div>
<div class="btns"><button type="button" id="allrec">Marcar lo recomendado</button><button type="button" id="save">Guardar</button><span id="st" role="status"></span></div></div>
</div></section>
<p class="foot">Maquetas de Frank para Yala · 14 de diciembre de 2026 · Capturas de Yala Dev en el simulador con datos de prueba. La mascota es un dibujo propio; las referencias son de sus autores.</p>
<script>
const EST={json.dumps(est_js, ensure_ascii=False)};
const SV={json.dumps(sv, ensure_ascii=False)};
const CU={json.dumps(cu, ensure_ascii=False)};
const COLS={json.dumps(cols, ensure_ascii=False)};
const NOMBRE_DEF={json.dumps(nombre_def, ensure_ascii=False)};
{JS.replace("__FORMA__", FORMA_REC)}
</script>
</body>
</html>
'''
    doc = re.sub(r"\n{3,}", "\n\n", doc)
    with open(os.path.join(RAIZ, "index.html"), "w", encoding="utf-8") as f:
        f.write(doc)
    n_dec = doc.count('class="pick"')
    print(f"index.html: {len(doc.encode()):,} bytes · decisiones: {n_dec}")


if __name__ == "__main__":
    construir()
