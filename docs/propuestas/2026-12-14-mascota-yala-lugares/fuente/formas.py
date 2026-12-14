"""Las dos formas vivas de la mascota «Yala IA» para la segunda vuelta (14-dic-2026), en SVG propio.

Parte de la primera vuelta (docs/propuestas/2026-12-14-mascota-yala/fuente/formas.py, que no se toca) y de las caras
de la exploración del 7-nov (docs/ux/mascota-yalitto-2.3/fuente/yalittos.py). Las dos formas comparten exactamente las
mismas caras, estados y piezas animables, así que se comparan una al lado de otra en cualquier sitio.

Formas (Jürgen, 14-dic: quedan las dos como opciones vivas):
  gota    → Gota: la Gota alcancía (C) afinada. Silueta de gota, ranura más fina, brillo lateral. Elegante.
  moneda  → Moneda: la Moneda (D) afinada. Un sol de canto con borde acuñado, menos marcas para que se lea chica.
"""
import math
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(AQUI, "..", "..", "..", "ux", "mascota-yalitto-2.3", "fuente"))
from yalittos import face, mix, _f, EXPR_NOMBRE  # noqa: E402,F401

INK = "#17151f"
NOMBRE = "Yala IA"

COLORES = {
    "indigo": "#6063F1", "rosa": "#FF4FA8", "turquesa": "#00C2CB", "ambar": "#F5A524",
    "coral": "#FB7185", "lima": "#9BD35A", "lila": "#B39DFA", "grafito": "#8A8FA3",
    "oro": "#E9B949", "plata": "#C3C9D4", "cobre": "#D9895B",
}

FORMAS = [
    ("gota", "Gota", "La Gota alcancía afinada: silueta de gota, ranura fina arriba por donde «entran» tus registros y un brillo lateral. Es la más bonita y elegante; por sí sola no dice «dinero»."),
    ("moneda", "Moneda", "Una moneda de canto con borde acuñado, con menos marcas que en la primera vuelta para que se lea chica. Dice «dinero» sin explicarlo; es más dura y menos elegante."),
]
DEFAULT = {"gota": "indigo", "moneda": "oro"}

GOTA = "M100 28 C115 52 158 84 158 124 C158 158 132 182 100 182 C68 182 42 158 42 124 C42 84 85 52 100 28 Z"
CARA_GOTA = dict(cx=100, cy=134, gap=36, w=14, h=20, style="solid", col=INK, mouth_dy=22, brow_dy=21, top=28)
CARA_MONEDA = dict(cx=100, cy=108, gap=34, w=13, h=19, style="solid", col=INK, mouth_dy=22, brow_dy=20, top=42)


def _gota(uid, c):
    sombra = mix(c, "#000000", .24)
    defs = (f'<clipPath id="k{uid}"><path d="{GOTA}"/></clipPath>'
            f'<linearGradient id="g{uid}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{mix(c, "#ffffff", .14)}"/>'
            f'<stop offset="1" stop-color="{c}"/></linearGradient>')
    body = (f'<path d="{GOTA}" fill="url(#g{uid})"/>'
            f'<g clip-path="url(#k{uid})"><ellipse cx="130" cy="178" rx="70" ry="34" fill="{sombra}" opacity=".32"/></g>'
            f'<path d="M60 134 Q60 112 71 97" fill="none" stroke="#fff" stroke-width="6.5" stroke-linecap="round" opacity=".5"/>'
            f'<rect x="84" y="78" width="32" height="7" rx="3.5" fill="{mix(c, "#000000", .55)}"/>'
            f'<path d="M86 88.5 Q100 91.5 114 88.5" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round" opacity=".5"/>')
    return defs, body, CARA_GOTA


def _moneda(uid, c):
    canto = mix(c, "#000000", .32)
    cara = mix(c, "#ffffff", .18)
    aro = mix(c, "#000000", .16)
    defs = (f'<radialGradient id="m{uid}" cx="38%" cy="32%" r="75%"><stop offset="0" stop-color="{mix(c, "#ffffff", .45)}"/>'
            f'<stop offset="1" stop-color="{c}"/></radialGradient>')
    ticks = "".join(
        f'<path d="M{_f(100 + 66 * math.cos(a))} {_f(114 + 70 * math.sin(a))} L{_f(100 + 60 * math.cos(a))} {_f(114 + 64 * math.sin(a))}" '
        f'stroke="{aro}" stroke-width="3" stroke-linecap="round"/>' for a in [i * math.pi / 12 for i in range(24)])
    body = (f'<ellipse cx="108" cy="114" rx="66" ry="70" fill="{canto}"/>'
            f'<ellipse cx="100" cy="114" rx="66" ry="70" fill="url(#m{uid})"/>'
            f'{ticks}'
            f'<ellipse cx="100" cy="114" rx="52" ry="56" fill="{cara}" stroke="{aro}" stroke-width="3"/>'
            f'<path d="M66 84 Q74 68 92 62" fill="none" stroke="#fff" stroke-width="6" stroke-linecap="round" opacity=".6"/>')
    return defs, body, CARA_MONEDA


BODIES = {"gota": _gota, "moneda": _moneda}

ACC_PRO = ["ninguno", "chalina", "chullo", "lentes", "audifonos"]
ACC_NOMBRE = {"ninguno": "Sin accesorio", "chalina": "Chalina", "chullo": "Chullo", "lentes": "Lentes", "audifonos": "Audífonos"}


def accesorio(kind, fp, c):
    top, cy = fp["top"], fp["cy"]
    dark = mix(c, "#000000", .45)
    if kind == "chalina":
        y = cy + 32
        return (f'<path d="M56 {y} Q100 {y + 16} 144 {y} L142 {y + 12} Q100 {y + 28} 58 {y + 12} Z" fill="#F25F5C"/>'
                f'<path d="M118 {y + 14} l6 26 l12 -4 l-6 -24 z" fill="#F25F5C"/>'
                f'<path d="M70 {y + 6} l0 9 M86 {y + 10} l0 9 M102 {y + 12} l0 9 M118 {y + 10} l0 9" stroke="#fff" stroke-width="3" opacity=".7"/>')
    if kind == "chullo":
        t = top + (42 if top < 40 else 4)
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
            accesorio_=None, sombra=True):
    _uid[0] += 1
    uid = _uid[0]
    c = COLORES.get(color or DEFAULT[forma], color or DEFAULT[forma])
    defs, body, fp = BODIES[forma](uid, c)
    faces = faces or [expr]
    fhtml = "".join(face(e, fp["cx"], fp["cy"], fp["gap"], fp["w"], fp["h"], fp["style"], fp["col"],
                         mouth_dy=fp.get("mouth_dy", 24), brow_dy=fp.get("brow_dy", 22), show=(i == 0))
                    for i, e in enumerate(faces))
    acc = accesorio(accesorio_, fp, c) if accesorio_ and accesorio_ != "ninguno" else ""
    sh = '<ellipse class="y-shadow" cx="100" cy="190" rx="44" ry="5.5" fill="#000" opacity=".16"/>' if sombra else ""
    aria = f'role="img" aria-label="{label}"' if label else 'aria-hidden="true"'
    st = f" st-{state}" if state else ""
    sz = f' width="{size}" height="{size}"' if size else ""
    return (f'<svg class="yl yl-{forma}{st} {cls}" viewBox="0 0 200 200"{sz} {aria} xmlns="http://www.w3.org/2000/svg">'
            f'<defs>{defs}</defs>{sh}<g class="y-all"><g class="y-body">{body}</g><g class="y-face">{fhtml}</g>{acc}</g>{extra}</svg>')


def chispa(x, y, s=1.0, col="#F5A524"):
    """La chispa de cuatro puntas: la firma de «esto lo hizo Yala IA». Propia, curvada, no la de ninguna marca."""
    return (f'<path transform="translate({x} {y}) scale({s})" d="M0 -14 C2 -4 4 -2 14 0 C4 2 2 4 0 14 C-2 4 -4 2 -14 0 C-4 -2 -2 -4 0 -14Z" '
            f'fill="{col}"/>')


def chispa_svg(cls="chs", col="#F5A524"):
    return f'<svg class="{cls}" viewBox="-15 -15 30 30" aria-hidden="true">{chispa(0, 0, 1, col)}</svg>'


# ------------------------------------------------------------------ estados

ESTADOS = [
    # id, nombre, caras, grupo, cuándo sale, qué dice, cuándo se calla
    ("reposo", "Reposo", ["reposo"], "Base", "Está a la vista y no pasa nada.", "", "Respira dos veces y se queda quieta."),
    ("bienvenida", "Bienvenida", ["feliz", "reposo"], "Base", "La primera vez que abres Yala.",
     "Hola, soy Yala IA. Te ayudo a registrar y a entender tu dinero.", "Una sola vez."),
    ("primero", "Primer registro", ["feliz", "reposo"], "Base", "Al guardar tu primer registro.",
     "Listo: tu primer registro quedó guardado.", "Una sola vez."),
    ("ayuda", "Ayuda", ["curioso", "reposo"], "Base", "Pantalla vacía o tocas «?».",
     "¿Te explico qué cuenta este número?", "Al tener el primer dato."),
    ("permiso", "Pide un permiso", ["curioso", "reposo"], "Base", "Antes del diálogo de permisos del sistema.",
     "Te aviso cuando un presupuesto se acerque al límite. Nada más.", "Si dices «Ahora no», no lo vuelve a pedir en 30 días."),
    ("cerca", "Presupuesto cerca", ["mira", "reposo"], "Base", "Un presupuesto llega al 90 %.",
     "Comidas fuera va en 90 % y faltan 8 días.", "Una vez por presupuesto y período."),
    ("pasado", "Presupuesto pasado", ["sereno", "reposo"], "Base", "Un presupuesto pasa del 100 %.",
     "Comidas fuera pasó por S/ 45. ¿Lo ajustamos?", "Una vez por presupuesto y período. Nunca regaña."),
    ("error", "Error sin culpar", ["uy", "reposo"], "Base", "Falla algo que no depende de ti.",
     "No pudimos leer tus registros ahora. Lo intentamos de nuevo solos.", "Cuando se resuelve."),
    ("sincroniza", "Sincronizando", ["pensando", "reposo"], "Base", "Copia o lee tus datos de la nube.",
     "", "Al terminar. Si tarda más de 10 s, explica por qué."),
    ("hito", "Hito", ["feliz", "reposo"], "Base", "Un hito: 30 días registrando, una meta cumplida.",
     "30 días seguidos registrando.", "Una vez por hito."),
    ("pausa", "En pausa", ["dormido"], "Base", "Tras ignorarla dos veces en un sitio.", "", "Siete días en ese sitio."),
    ("escucha", "Escucha", ["mira", "reposo"], "IA", "Mientras dictas un registro.", "", "Al terminar de dictar."),
    ("pensando", "Pensando", ["pensando", "reposo"], "IA", "Yala IA prepara una respuesta o lee un recibo.",
     "", "Al llegar la respuesta."),
    ("propone", "Propone", ["curioso", "reposo"], "IA", "Yala IA tiene una propuesta para que la revises.",
     "Te propongo este presupuesto. Revísalo antes de guardarlo.", "Al aceptar, editar o descartar."),
    ("creado", "Lo hizo Yala IA", ["feliz", "reposo"], "IA", "Guardas algo que preparó Yala IA.",
     "Listo. Lleva la chispa para que sepas que lo preparé yo.", "Tras 3 s; la chispa queda en el registro."),
    ("ia-error", "Yala IA no pudo", ["uy", "reposo"], "IA", "Yala IA no responde o no entendió.",
     "No entendí bien. ¿Me lo dices de otra forma?", "Al reintentar."),
    ("pro", "Insignia Pro", ["feliz", "reposo"], "PRO", "En lo que es Pro: la oferta, las funciones Pro, tu plan.",
     "Esto es parte de Yala Pro.", "No habla sola: aparece si tocas algo Pro."),
    ("grupo", "Cuenta sin tomar partido", ["reposo"], "Grupos", "El resumen de saldos del grupo.",
     "Ana recibe S/ 40. Luis y tú ponen S/ 20 cada uno.", "No opina sobre quién debe: solo cuenta."),
    ("saldado", "Cuentas claras", ["feliz", "reposo"], "Grupos", "Cuando el grupo queda en cero.",
     "Cuentas claras: nadie debe nada.", "Una vez por saldo."),
    ("invita", "Invita", ["curioso", "reposo"], "Grupos", "Al invitar a alguien a un grupo.",
     "Te preparo el enlace; quien lo abra entra al grupo.", "Al enviar la invitación."),
]
GRUPOS_ESTADO = ["Base", "IA", "PRO", "Grupos"]


def estado_extra(state, forma):
    if state == "primero":
        if forma == "gota":
            return ('<g class="x-slip"><rect x="88" y="8" width="24" height="30" rx="4" fill="#fff" stroke="#d9d5ea" stroke-width="2"/>'
                    '<path d="M93 18 h14 M93 24 h10 M93 30 h12" stroke="#8a87a8" stroke-width="2.4" stroke-linecap="round"/></g>')
        return ('<g class="x-pop"><circle cx="166" cy="42" r="19" fill="#0f7a4b"/>'
                '<path class="x-draw" d="M157 42 l6 7 12 -13" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/></g>')
    if state == "ayuda":
        return ('<g class="x-pop"><rect x="146" y="20" width="40" height="38" rx="13" fill="#fff" stroke="#d9d5ea" stroke-width="2"/>'
                '<text x="166" y="48" text-anchor="middle" font-size="24" font-weight="700" fill="#4338ca" font-family="Helvetica,Arial,sans-serif">?</text></g>')
    if state == "permiso":
        return ('<g class="x-pop"><rect x="146" y="20" width="40" height="38" rx="13" fill="#fff" stroke="#d9d5ea" stroke-width="2"/>'
                '<path d="M156 46 q0 -16 10 -16 q10 0 10 16 l3 5 h-26 z M162 54 q4 5 8 0" fill="none" stroke="#4338ca" stroke-width="2.6" stroke-linejoin="round"/></g>')
    if state == "pensando":
        return ('<g class="x-dots">' + "".join(f'<circle class="d{i}" cx="{152 + i * 13}" cy="34" r="5" fill="#8a87a8"/>' for i in range(3))
                + '</g><g class="x-tw">' + chispa(40, 44, .8) + '</g>')
    if state == "sincroniza":
        return ('<g class="x-spin"><path d="M150 40 a16 16 0 1 1 6 12" fill="none" stroke="#8a87a8" stroke-width="4" stroke-linecap="round"/>'
                '<path d="M149 51 l7 1 l-1 -7" fill="none" stroke="#8a87a8" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/></g>')
    if state in ("error", "ia-error"):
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
    if state == "bienvenida":
        return '<g class="x-pop">' + chispa(166, 38, 1.1) + chispa(34, 70, .6, "#00C2CB") + '</g>'
    if state == "escucha":
        return ('<g class="x-wave">' + "".join(
            f'<rect class="w{i}" x="{150 + i * 9}" y="{40 - hh / 2}" width="5" height="{hh}" rx="2.5" fill="#6063F1"/>'
            for i, hh in enumerate((10, 22, 30, 18, 8))) + '</g>')
    if state == "propone":
        return ('<g class="x-pop"><rect x="140" y="14" width="50" height="40" rx="8" fill="#fff" stroke="#d9d5ea" stroke-width="2"/>'
                '<path d="M148 26 h26 M148 34 h20 M148 42 h24" stroke="#8a87a8" stroke-width="3" stroke-linecap="round"/></g>'
                + '<g class="x-tw">' + chispa(188, 14, .7) + '</g>')
    if state == "creado":
        return '<g class="x-pop">' + chispa(166, 40, 1.3) + chispa(144, 16, .55, "#00C2CB") + '</g>'
    if state == "pro":
        return ('<g class="x-pop"><rect x="136" y="22" width="56" height="28" rx="14" fill="#16152B"/>'
                '<text x="164" y="42" text-anchor="middle" font-size="16" font-weight="800" fill="#F5C451" font-family="Helvetica,Arial,sans-serif">PRO</text></g>')
    if state == "grupo":
        return ('<g class="x-bal"><path d="M166 16 v36 M144 24 h44" stroke="#56536a" stroke-width="3.4" stroke-linecap="round"/>'
                '<path d="M144 24 l-8 16 h16 z M188 24 l-8 16 h16 z" fill="none" stroke="#56536a" stroke-width="2.6" stroke-linejoin="round"/>'
                '<path d="M154 54 h24" stroke="#56536a" stroke-width="3.4" stroke-linecap="round"/></g>')
    if state == "saldado":
        return ('<g class="x-pop"><circle cx="166" cy="40" r="19" fill="#0f7a4b"/>'
                '<text x="166" y="47" text-anchor="middle" font-size="20" font-weight="800" fill="#fff" font-family="Helvetica,Arial,sans-serif">0</text></g>')
    if state == "invita":
        return ('<g class="x-pop"><rect x="144" y="24" width="42" height="30" rx="5" fill="#fff" stroke="#d9d5ea" stroke-width="2"/>'
                '<path d="M146 27 l19 15 l19 -15" fill="none" stroke="#6063F1" stroke-width="2.6" stroke-linejoin="round"/></g>')
    if state == "hito":
        return ('<g class="x-pop">' + "".join(
            f'<path transform="translate({x} {y}) scale({s})" d="M0 -10 l3 7 7 3 -7 3 -3 7 -3 -7 -7 -3 7 -3z" fill="{col}"/>'
            for x, y, s, col in ((40, 40, 1.1, "#F59E0B"), (164, 34, 1.3, "#00C2CB"), (178, 92, .8, "#FF4FA8"), (24, 96, .8, "#6063F1"))) + '</g>')
    if state == "pausa":
        return ('<g class="x-z"><text x="148" y="60" font-size="22" font-weight="700" fill="#8a87a8" font-family="Helvetica,Arial,sans-serif">z</text>'
                '<text x="166" y="42" font-size="16" font-weight="700" fill="#8a87a8" font-family="Helvetica,Arial,sans-serif">z</text></g>')
    return ""


def demo(forma, state, size=None, color=None, cls="", accesorio_=None, label=None, sombra=True):
    faces = next(e[2] for e in ESTADOS if e[0] == state)
    return mascota(forma, faces=faces, state=state, color=color, extra=estado_extra(state, forma), size=size, cls=cls,
                   accesorio_=accesorio_, label=label, sombra=sombra)


def insignia(forma, cls="", con_chispa=True):
    """La mascota diminuta (16-24 pt) como firma de «lo hizo Yala IA»: cara en reposo y la chispa."""
    extra = chispa(168, 36, 1.9) if con_chispa else ""
    return mascota(forma, "reposo", cls=cls, extra=extra, sombra=False)
