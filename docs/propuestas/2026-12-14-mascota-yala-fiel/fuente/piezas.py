"""Piezas para recomponer una captura real de Yala Dev (iPhone 17 Pro, tema de fábrica Liquid Glass).

Las capturas miden 520 × 1131 px (402 × 874 pt a 1,2935 px/pt). Las posiciones van en PÍXELES de la captura y
los tamaños de letra en puntos de iOS; todo se pinta en `cqw` del contenedor `.shot` (100cqw = 520 px), así que la
maqueta escala igual a 390 px que a 1280 px. Tres herramientas:

- `tramo`: un trozo de la MISMA captura, llevado a otra posición. Lo que no cambia se ve igual al píxel.
- `tapa`: un rectángulo del color de fondo real que borra lo que la propuesta quita.
- `html`: una pieza nueva (texto, botón, mascota) con la tipografía del sistema y los colores medidos en la captura.
"""
import html as _h

from formas import NOMBRE, chispa_svg, demo, insignia

E = _h.escape
W, H = 520, 1131
K = 100 / W  # 1 px de captura en cqw
PT = W / 402  # px de captura por punto de iOS

# Colores medidos en las capturas (n06-borradores-ia.jpg y n07-chat.jpg, tema Liquid Glass).
C = {
    "fondo": "#060612",
    "tarjeta": "#10101A",
    "chip": "#1B1A2A",
    "tinta": "#FFFFFF",
    "gris": "#9A9AAE",
    "primary": "#6366F1",
    "primary_osc": "#3C36B2",
    "acento": "#818CF8",
    "rosa": "#D6006E",
    "teal": "#0F7A80",
}


def q(v):
    return f"{v * K:.3f}cqw"


def caja(x, y, w=None, h=None):
    s = f"left:{q(x)};top:{q(y)}"
    if w is not None:
        s += f";width:{q(w)}"
    if h is not None:
        s += f";height:{q(h)}"
    return s


def shot(img, capas="", alto=H, cls="", recorte_y=0):
    """Una pantalla: la captura `img` de fondo y las capas encima. `alto` < 874 recorta por abajo."""
    return (f'<div class="shot {cls}" style="aspect-ratio:{W}/{alto}">'
            f'<div class="sh-in" style="background-image:url(img/{img});background-position:0 {q(-recorte_y)}"></div>{capas}</div>')


def lienzo(capas, fondo=None, alto=H, cls=""):
    """Pantalla sin captura de fondo (todo con tramos y piezas)."""
    return (f'<div class="shot {cls}" style="aspect-ratio:{W}/{alto};background:{fondo or C["fondo"]}">{capas}</div>')


def tramo(img, sx, sy, w, h, dx=None, dy=None):
    """Copia el rectángulo (sx, sy, w, h) de la captura y lo pone en (dx, dy)."""
    dx = sx if dx is None else dx
    dy = sy if dy is None else dy
    return (f'<div class="tr" style="{caja(dx, dy, w, h)};background-image:url(img/{img});'
            f'background-size:{q(W)} auto;background-position:{q(-sx)} {q(-sy)}"></div>')


def fondo_de(img, x, y, w, h, sx=None, r=0):
    """Tapa hecha con el propio fondo de la captura: estira una columna de 2 px a lo ancho, así el degradado
    vertical es el de la captura al píxel. Por defecto, la columna justo a la izquierda del hueco (o a la derecha
    si no hay sitio), que es la que mejor sigue el brillo del fondo."""
    if sx is None:
        sx = x - 4 if x >= 10 else x + w + 2
    f = w / 2
    return (f'<div class="tp" style="{caja(x, y, w, h)};background-image:url(img/{img});background-size:{q(W * f)} {q(H)};'
            f'background-position:{q(-sx * f)} {q(-y)};border-radius:{q(r)}"></div>')


def tapa(x, y, w, h, fondo=None, r=0):
    return f'<div class="tp" style="{caja(x, y, w, h)};background:{fondo or C["fondo"]};border-radius:{q(r)}"></div>'


def pieza(x, y, w, contenido, h=None, cls="", estilo=""):
    return f'<div class="pz {cls}" style="{caja(x, y, w, h)};{estilo}">{contenido}</div>'


def t(texto, pt=17, peso=400, color=None, extra=""):
    """Texto con el tamaño en puntos de iOS."""
    return (f'<span class="tx" style="font-size:{q(pt * PT)};font-weight:{peso};color:{color or C["tinta"]};{extra}">'
            f'{texto}</span>')


def m(state, cx, cy, w, cls=""):
    """La Gota centrada en (cx, cy), ancho w en puntos."""
    return (f'<div class="ov-m {cls}" style="left:{q(cx - w / 2)};top:{q(cy - w / 2)};width:{q(w)}">'
            f'{demo("gota", state, cls="ov-svg")}</div>')


def ins(x, y, s=16):
    return f'<div class="ov-ins" style="{caja(x, y, s, s)}">{insignia("gota")}</div>'


def chispa(x, y, s=14, col="#F5A524"):
    return f'<div class="ov-ins" style="{caja(x, y, s, s)}">{chispa_svg("chs-in", col)}</div>'


def burbuja(x, y, w, texto, pt=15, fondo=None, nombre=False, cola=True):
    """Burbuja del chat de Yala (tarjeta oscura, esquinas de 18 pt). x, y, w en px; pt en puntos."""
    quien = f'<b class="bb-n" style="font-size:{q(12 * PT)}">{chispa_svg("chs-in")} {E(NOMBRE)}</b>' if nombre else ""
    return (f'<div class="bb{" cola" if cola else ""}" style="{caja(x, y, w)};font-size:{q(pt * PT)};color:#fff;'
            f'background:{fondo or "#16161F"};padding:{q(11 * PT)} {q(16 * PT)};border-radius:{q(18 * PT)}">{quien}{texto}</div>')


def boton(x, y, w, h, texto, fondo=None, color="#fff", pt=17, peso=600, r=None, borde=None, icono=""):
    r = h / 2 if r is None else r
    b = f";box-shadow:inset 0 0 0 {q(1)} {borde}" if borde else ""
    return (f'<div class="bt" style="{caja(x, y, w, h)};background:{fondo or C["primary"]};color:{color};'
            f'font-size:{q(pt * PT)};font-weight:{peso};border-radius:{q(r)}{b}">{icono}{texto}</div>')


def marca(y, texto=""):
    """Línea guía para medir altura: dónde empieza el primer registro."""
    return (f'<div class="mk" style="top:{q(y)}"><span style="font-size:{q(11 * PT)}">{E(texto)}</span></div>')
