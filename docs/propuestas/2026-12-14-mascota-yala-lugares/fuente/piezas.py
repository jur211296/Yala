"""Piezas para dibujar la mascota encima de las capturas. Coordenadas en puntos del iPhone 17 Pro (402 × 874)."""
import html

from formas import NOMBRE, chispa_svg, demo, insignia

E = html.escape
W, H = 402, 874


def _pct(x, y, w=None, h=None):
    s = f"left:{x / W * 100:.2f}%;top:{y / H * 100:.2f}%"
    if w is not None:
        s += f";width:{w / W * 100:.2f}%"
    if h is not None:
        s += f";height:{h / H * 100:.2f}%"
    return s


def tapa(x, y, w, h, fondo, r=0, extra="", cls=""):
    """Rectángulo que tapa una zona de la captura y, si se quiere, pone contenido nuevo encima."""
    return (f'<div class="tapa {cls}" style="{_pct(x, y, w, h)};background:{fondo};border-radius:{r / W * 100:.2f}cqw">'
            f'{extra}</div>')


def m(f, state, cx, cy, w):
    """Mascota centrada en (cx, cy) con ancho w, en puntos."""
    return (f'<div class="ov-m" style="{_pct(cx, cy)};width:{w / W * 100:.2f}%">'
            f'{demo(f, state, cls="ov-svg")}</div>')


def bb(texto, x, y, w, cola="izq", oscuro=True, nombre=True):
    """Burbuja de Yala IA en (x, y) esquina superior izquierda, ancho w."""
    quien = f'<span class="bb-n">{chispa_svg("chs-in")} {E(NOMBRE)}</span>' if nombre else ""
    return (f'<div class="ov-bb {"dk" if oscuro else "lt"} cola-{cola}" style="{_pct(x, y, w)}">{quien}{E(texto)}</div>')


def ins(f, x, y, s=18):
    """La insignia diminuta (mascota + chispa) en (x, y), lado s en puntos."""
    return f'<div class="ov-ins" style="{_pct(x, y, s)}">{insignia(f)}</div>'


def chip(texto, x, y, ghost=False):
    return f'<span class="chip-ov abs{" ghost" if ghost else ""}" style="{_pct(x, y)}">{E(texto)}</span>'


def linea(texto, x, y, w, cls=""):
    return f'<div class="ov-t {cls}" style="{_pct(x, y, w)}">{texto}</div>'


def inl(f, state, cls="ov-inl"):
    return demo(f, state, cls=cls)
