"""Las formas de la mascota para la propuesta del 14-dic-2026, en SVG propio.

Reutiliza las caras y utilidades de la exploración del 7-nov (docs/ux/mascota-yalitto-2.3/fuente/yalittos.py), así que
las cuatro formas tienen exactamente las mismas expresiones y se pueden comparar una al lado de otra.

Formas:
  lisa    → A · Gota lisa: la Gota del 7-nov afinada. Silueta de gota de verdad, color plano, sin degradado.
  vidrio  → B · Gota de vidrio: la misma silueta en vidrio translúcido, como los controles de iOS 26.
  ranura  → C · Gota alcancía: la Gota lisa con una ranura arriba. Los registros «entran» por ahí.
  moneda  → D · Moneda: alternativa con relación directa con el dinero. Un sol de canto, con borde acuñado.

Piezas comunes (las mismas que en el 7-nov, para que las animaciones valgan para todas):
  g.y-all, g.y-body, g.f-<expr>, g.eyes
"""
import math
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(AQUI, "..", "..", "..", "ux", "mascota-yalitto-2.3", "fuente"))
from yalittos import face, mix, _f, EXPR, EXPR_NOMBRE  # noqa: E402,F401

INK = "#17151f"

COLORES = {
    # acentos de Yala (los mismos del 7-nov) más tres metales para la moneda
    "indigo": "#6063F1", "rosa": "#FF4FA8", "turquesa": "#00C2CB", "ambar": "#F5A524",
    "coral": "#FB7185", "lima": "#9BD35A", "lila": "#B39DFA", "grafito": "#8A8FA3",
    "oro": "#E9B949", "plata": "#C3C9D4", "cobre": "#D9895B",
}
COLOR_NOMBRE = {"indigo": "Índigo", "rosa": "Rosa", "turquesa": "Turquesa", "ambar": "Ámbar", "coral": "Coral",
                "lima": "Lima", "lila": "Lila", "grafito": "Grafito", "oro": "Oro", "plata": "Plata", "cobre": "Cobre"}

FORMAS = [
    ("lisa", "A · Gota lisa", "La Gota del 7 de noviembre, afinada: silueta de gota de verdad, color plano y cara de trazos simples."),
    ("vidrio", "B · Gota de vidrio", "La misma gota en vidrio translúcido, con el brillo de los controles de iOS 26."),
    ("ranura", "C · Gota alcancía", "La Gota lisa con una ranura arriba: tus registros entran por ahí. Une la gota con el dinero sin hablar de ahorrar."),
    ("moneda", "D · Moneda", "Una moneda de canto con borde acuñado. La relación con el dinero es directa, pero deja de ser una gota."),
]
DEFAULT = {"lisa": "indigo", "vidrio": "turquesa", "ranura": "indigo", "moneda": "oro"}
PALETA_FORMA = {
    "lisa": ["indigo", "rosa", "turquesa", "ambar", "coral", "lima", "lila", "grafito"],
    "vidrio": ["turquesa", "indigo", "rosa", "ambar", "lima", "lila"],
    "ranura": ["indigo", "rosa", "turquesa", "ambar", "coral", "lima", "lila", "grafito"],
    "moneda": ["oro", "plata", "cobre", "turquesa", "indigo", "rosa"],
}

GOTA = "M100 30 C114 52 158 84 158 124 C158 158 132 182 100 182 C68 182 42 158 42 124 C42 84 86 52 100 30 Z"
CARA_GOTA = dict(cx=100, cy=130, gap=36, w=14, h=20, style="solid", col=INK, mouth_dy=22, brow_dy=21)


def _gota_lisa(uid, c):
    sombra = mix(c, "#000000", .22)
    defs = f'<clipPath id="k{uid}"><path d="{GOTA}"/></clipPath>'
    body = (f'<path d="{GOTA}" fill="{c}"/>'
            f'<g clip-path="url(#k{uid})"><ellipse cx="128" cy="176" rx="70" ry="34" fill="{sombra}" opacity=".35"/></g>'
            f'<path d="M78 92 Q84 76 96 66" fill="none" stroke="#fff" stroke-width="7" stroke-linecap="round" opacity=".55"/>')
    return defs, body, dict(CARA_GOTA, top=30)


def _gota_vidrio(uid, c):
    defs = (f'<linearGradient id="v{uid}" x1="0" y1="0" x2=".3" y2="1">'
            f'<stop offset="0" stop-color="{mix(c, "#ffffff", .62)}" stop-opacity=".96"/>'
            f'<stop offset=".6" stop-color="{mix(c, "#ffffff", .25)}" stop-opacity=".9"/>'
            f'<stop offset="1" stop-color="{c}" stop-opacity=".92"/></linearGradient>'
            f'<linearGradient id="r{uid}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".95"/>'
            f'<stop offset="1" stop-color="#fff" stop-opacity=".25"/></linearGradient>')
    body = (f'<path d="{GOTA}" fill="url(#v{uid})"/>'
            f'<path d="{GOTA}" fill="none" stroke="url(#r{uid})" stroke-width="3"/>'
            f'<path d="M72 104 Q76 82 92 66" fill="none" stroke="#fff" stroke-width="9" stroke-linecap="round" opacity=".8"/>'
            f'<circle cx="70" cy="122" r="4.5" fill="#fff" opacity=".8"/>'
            f'<ellipse cx="100" cy="174" rx="34" ry="5" fill="#fff" opacity=".35"/>')
    return defs, body, dict(CARA_GOTA, top=30)


def _gota_ranura(uid, c):
    # la lisa sin su brillo de arriba (cruzaba la ranura), con el brillo más abajo y una ranura con labio claro
    sombra = mix(c, "#000000", .22)
    defs = f'<clipPath id="k{uid}"><path d="{GOTA}"/></clipPath>'
    body = (f'<path d="{GOTA}" fill="{c}"/>'
            f'<g clip-path="url(#k{uid})"><ellipse cx="128" cy="176" rx="70" ry="34" fill="{sombra}" opacity=".35"/></g>'
            f'<path d="M62 132 Q62 112 72 98" fill="none" stroke="#fff" stroke-width="7" stroke-linecap="round" opacity=".5"/>'
            f'<rect x="80" y="76" width="40" height="10" rx="5" fill="{mix(c, "#000000", .58)}"/>'
            f'<rect x="83" y="78" width="34" height="3" rx="1.5" fill="#000" opacity=".3"/>'
            f'<path d="M82 89 Q100 93 118 89" fill="none" stroke="#fff" stroke-width="2.6" stroke-linecap="round" opacity=".5"/>')
    return defs, body, dict(CARA_GOTA, top=30, cy=134)


def _moneda(uid, c):
    canto = mix(c, "#000000", .32)
    cara = mix(c, "#ffffff", .18)
    aro = mix(c, "#000000", .14)
    defs = (f'<radialGradient id="m{uid}" cx="38%" cy="32%" r="75%"><stop offset="0" stop-color="{mix(c, "#ffffff", .45)}"/>'
            f'<stop offset="1" stop-color="{c}"/></radialGradient>')
    ticks = "".join(
        f'<path d="M{_f(100 + 66 * math.cos(a))} {_f(112 + 70 * math.sin(a))} L{_f(100 + 60 * math.cos(a))} {_f(112 + 64 * math.sin(a))}" '
        f'stroke="{aro}" stroke-width="2.4" stroke-linecap="round"/>' for a in [i * math.pi / 18 for i in range(36)])
    body = (f'<ellipse cx="108" cy="112" rx="66" ry="70" fill="{canto}"/>'
            f'<ellipse cx="100" cy="112" rx="66" ry="70" fill="url(#m{uid})"/>'
            f'{ticks}'
            f'<ellipse cx="100" cy="112" rx="52" ry="56" fill="{cara}" stroke="{aro}" stroke-width="3"/>'
            f'<path d="M66 82 Q74 66 92 60" fill="none" stroke="#fff" stroke-width="6" stroke-linecap="round" opacity=".6"/>')
    return defs, body, dict(cx=100, cy=106, gap=34, w=13, h=19, style="solid", col=INK, mouth_dy=22, brow_dy=20, top=42)


BODIES = {"lisa": _gota_lisa, "vidrio": _gota_vidrio, "ranura": _gota_ranura, "moneda": _moneda}

ACCESORIOS = ["ninguno", "chalina", "chullo", "lentes", "audifonos"]
ACC_NOMBRE = {"ninguno": "Sin accesorio", "chalina": "Chalina", "chullo": "Chullo", "lentes": "Lentes", "audifonos": "Audífonos"}


def accesorio(kind, fp, c):
    top, cy = fp["top"], fp["cy"]
    dark = mix(c, "#000000", .45)
    if kind == "chalina":
        y = cy + 34
        return (f'<path d="M56 {y} Q100 {y + 16} 144 {y} L142 {y + 12} Q100 {y + 28} 58 {y + 12} Z" fill="#F25F5C"/>'
                f'<path d="M118 {y + 14} l6 26 l12 -4 l-6 -24 z" fill="#F25F5C"/>'
                f'<path d="M70 {y + 6} l0 9 M86 {y + 10} l0 9 M102 {y + 12} l0 9 M118 {y + 10} l0 9" stroke="#fff" stroke-width="3" opacity=".7"/>')
    if kind == "chullo":
        t = top + (40 if top < 40 else 4)
        return (f'<path d="M62 {t + 22} Q64 {t - 18} 100 {t - 20} Q136 {t - 18} 138 {t + 22} Z" fill="#E0464E"/>'
                f'<path d="M64 {t + 10} H136" stroke="#fff" stroke-width="5" stroke-dasharray="6 5" opacity=".85"/>'
                f'<path d="M64 {t + 20} l-4 22 M136 {t + 20} l4 22" stroke="#E0464E" stroke-width="6" stroke-linecap="round"/>'
                f'<circle cx="100" cy="{t - 22}" r="7" fill="#F7C548"/>')
    if kind == "lentes":
        y, g = cy, fp["gap"]
        return (f'<g fill="none" stroke="{INK}" stroke-width="3.6"><circle cx="{_f(100 - g / 2)}" cy="{y}" r="15"/>'
                f'<circle cx="{_f(100 + g / 2)}" cy="{y}" r="15"/><path d="M{_f(100 - g / 2 + 15)} {y} H{_f(100 + g / 2 - 15)}"/></g>')
    if kind == "audifonos":
        y = cy - 6
        return (f'<path d="M46 {y + 8} Q46 {y - 66} 100 {y - 66} Q154 {y - 66} 154 {y + 8}" fill="none" stroke="{dark}" stroke-width="7" stroke-linecap="round"/>'
                f'<rect x="36" y="{y - 4}" width="18" height="32" rx="9" fill="{dark}"/><rect x="146" y="{y - 4}" width="18" height="32" rx="9" fill="{dark}"/>')
    return ""


_uid = [0]


def mascota(forma, expr="reposo", color=None, faces=None, size=None, state=None, extra="", label=None, cls="",
            accesorio_=None):
    _uid[0] += 1
    uid = _uid[0]
    c = COLORES.get(color or DEFAULT[forma], color or DEFAULT[forma])
    defs, body, fp = BODIES[forma](uid, c)
    faces = faces or [expr]
    fhtml = "".join(face(e, fp["cx"], fp["cy"], fp["gap"], fp["w"], fp["h"], fp["style"], fp["col"],
                         mouth_dy=fp.get("mouth_dy", 24), brow_dy=fp.get("brow_dy", 22), show=(i == 0))
                    for i, e in enumerate(faces))
    acc = accesorio(accesorio_, fp, c) if accesorio_ and accesorio_ != "ninguno" else ""
    sombra = '<ellipse class="y-shadow" cx="100" cy="190" rx="44" ry="5.5" fill="#000" opacity=".16"/>'
    aria = f'role="img" aria-label="{label}"' if label else 'aria-hidden="true"'
    st = f" st-{state}" if state else ""
    sz = f' width="{size}" height="{size}"' if size else ""
    return (f'<svg class="yl yl-{forma}{st} {cls}" viewBox="0 0 200 200"{sz} {aria} xmlns="http://www.w3.org/2000/svg">'
            f'<defs>{defs}</defs>{sombra}<g class="y-all"><g class="y-body">{body}</g><g class="y-face">{fhtml}</g>{acc}</g>{extra}</svg>')


# ------------------------------------------------------------------ estados

ESTADOS = [
    # id, nombre, caras (la primera queda sin movimiento), cuándo sale, qué dice, cuándo se calla
    ("reposo", "Reposo", ["reposo"], "Está a la vista y no pasa nada.",
     "", "Respira dos veces y se queda quieta. No hay bucle infinito."),
    ("saludo", "Saludo", ["feliz", "reposo"], "La primera vez que aparece, o al volver tras 14 días sin abrir Yala.",
     "Hola. Te ayudo a ordenar tus registros; el resto del tiempo me quedo quieta.", "Una vez. Si vuelves al día siguiente, no saluda."),
    ("primero", "Primer registro", ["feliz", "reposo"], "Al guardar el primer registro de tu vida en Yala.",
     "Listo: tu primer registro quedó guardado.", "Sale una sola vez. Del segundo registro en adelante, nada."),
    ("cerca", "Presupuesto cerca", ["mira", "reposo"], "Un presupuesto llega al 90 % antes de que acabe el período.",
     "Comidas fuera va en 90 % y faltan 8 días.", "Una vez por presupuesto y período."),
    ("pasado", "Presupuesto pasado", ["sereno", "reposo"], "Un presupuesto pasa del 100 %.",
     "Comidas fuera pasó por S/ 45. ¿Lo ajustamos o lo dejas así este mes?", "Una vez por presupuesto y período. Nunca regaña."),
    ("error", "Error sin culpar", ["uy", "reposo"], "Falla algo que no depende de ti: leer los datos, la red, el servidor.",
     "No pudimos leer tus registros ahora. Lo intentamos de nuevo solos.", "Cuando se resuelve. Nunca en errores de un formulario."),
    ("ayuda", "Ayuda", ["curioso", "reposo"], "Tocas «?» o llegas a una pantalla vacía.",
     "¿Te explico qué cuenta este número?", "Al cerrar la ayuda o al tener el primer dato."),
    ("pensando", "Pensando en Yala IA", ["pensando", "reposo"], "Yala IA prepara una respuesta.",
     "", "Al llegar la respuesta. Los tres puntos ya dicen que está trabajando."),
    ("meta", "Meta lograda", ["feliz", "reposo"], "Llegas a una meta de ahorro (las metas llegan en 2.4).",
     "Meta cumplida: Viaje a Cusco, S/ 2,000.", "Una vez por meta."),
    ("pausa", "En pausa", ["dormido"], "Tras ignorarla dos veces seguidas en un sitio.",
     "", "Siete días de silencio en ese sitio. Si la tocas, despierta."),
]


def estado_extra(state, forma):
    if state == "primero":
        if forma == "ranura":
            return ('<g class="x-slip"><rect x="88" y="10" width="24" height="30" rx="4" fill="#fff" stroke="#d9d5ea" stroke-width="2"/>'
                    '<path d="M93 20 h14 M93 26 h10 M93 32 h12" stroke="#8a87a8" stroke-width="2.4" stroke-linecap="round"/></g>')
        return ('<g class="x-pop"><circle cx="166" cy="42" r="19" fill="#0f7a4b"/>'
                '<path class="x-draw" d="M157 42 l6 7 12 -13" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/></g>')
    if state == "ayuda":
        return ('<g class="x-pop"><rect x="146" y="20" width="40" height="38" rx="13" fill="#fff" stroke="#d9d5ea" stroke-width="2"/>'
                '<text x="166" y="48" text-anchor="middle" font-size="24" font-weight="700" fill="#4338ca" font-family="Helvetica,Arial,sans-serif">?</text></g>')
    if state == "pensando":
        return '<g class="x-dots">' + "".join(f'<circle class="d{i}" cx="{152 + i * 13}" cy="34" r="5" fill="#8a87a8"/>' for i in range(3)) + '</g>'
    if state == "error":
        return ('<g class="x-pop"><circle cx="166" cy="40" r="20" fill="#fff" stroke="#d9d5ea" stroke-width="2"/>'
                '<path d="M155 45 q0 -9 9 -9 q3 -7 10 -4 q7 1 6 9 q5 1 4 6 z" fill="none" stroke="#56536a" stroke-width="2.6" stroke-linejoin="round"/>'
                '<path d="M152 54 L180 26" stroke="#56536a" stroke-width="2.6" stroke-linecap="round"/></g>')
    if state in ("cerca", "pasado"):
        pct = 90 if state == "cerca" else 100
        h = 120
        y = 60 + h * (1 - pct / 100)
        over = '' if state == "cerca" else '<rect class="x-over" x="182" y="44" width="12" height="18" rx="6" fill="#F59E0B"/>'
        return (f'<g class="x-bar"><rect x="182" y="60" width="12" height="{h}" rx="6" fill="#e3dfd6"/>'
                f'<rect class="x-fill" x="182" y="{_f(y)}" width="12" height="{_f(h * pct / 100)}" rx="6" fill="#6063F1"/>{over}</g>')
    if state == "saludo":
        return '<g class="x-pop"><path d="M160 30 l4 10 10 4 -10 4 -4 10 -4 -10 -10 -4 10 -4z" fill="#F59E0B"/></g>'
    if state == "meta":
        return ('<g class="x-pop">' + "".join(
            f'<path transform="translate({x} {y}) scale({s})" d="M0 -10 l3 7 7 3 -7 3 -3 7 -3 -7 -7 -3 7 -3z" fill="{col}"/>'
            for x, y, s, col in ((40, 40, 1.1, "#F59E0B"), (164, 34, 1.3, "#00C2CB"), (178, 92, .8, "#FF4FA8"), (24, 96, .8, "#6063F1"))) + '</g>')
    if state == "pausa":
        return ('<g class="x-z"><text x="148" y="60" font-size="22" font-weight="700" fill="#8a87a8" font-family="Helvetica,Arial,sans-serif">z</text>'
                '<text x="166" y="42" font-size="16" font-weight="700" fill="#8a87a8" font-family="Helvetica,Arial,sans-serif">z</text></g>')
    return ""


def demo(forma, state, size=None, color=None, cls="", accesorio_=None, label=None):
    faces = next(e[2] for e in ESTADOS if e[0] == state)
    return mascota(forma, faces=faces, state=state, color=color, extra=estado_extra(state, forma), size=size, cls=cls,
                   accesorio_=accesorio_, label=label)
