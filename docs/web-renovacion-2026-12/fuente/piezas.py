"""Piezas con las que se dibujan las maquetas: íconos, filas de la app, teléfonos y capturas de hoy.

Todo sale de aquí para que las alternativas se comparen con los MISMOS datos de ejemplo.
"""

ICONOS = {
    "check": '<path d="M5 13l4 4L19 7"/>',
    "mail": '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 7l9 6 9-6"/>',
    "card": '<rect x="2" y="5" width="20" height="14" rx="3"/><path d="M2 10h20"/>',
    "bell": '<path d="M6 8a6 6 0 0112 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10 21h4"/>',
    "image": '<rect x="3" y="3" width="18" height="18" rx="3"/><circle cx="8.5" cy="8.5" r="1.5"/><path d="M21 15l-5-5L5 21"/>',
    "mic": '<rect x="9" y="2" width="6" height="12" rx="3"/><path d="M5 11a7 7 0 0014 0"/><path d="M12 18v4"/>',
    "spark": '<path d="M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9z"/><path d="M19 16l.7 1.8L21.5 18.5l-1.8.7L19 21l-.7-1.8-1.8-.7 1.8-.7z"/>',
    "users": '<circle cx="9" cy="8" r="3.5"/><path d="M2 20c0-3.5 3-6 7-6s7 2.5 7 6"/><circle cx="17.5" cy="9" r="2.5"/><path d="M18 14c2.5.3 4 2 4 5"/>',
    "user": '<circle cx="12" cy="8" r="4"/><path d="M4 21c0-4 3.5-7 8-7s8 3 8 7"/>',
    "receipt": '<path d="M6 2h12v20l-3-2-3 2-3-2-3 2z"/><path d="M9 7h6M9 11h6M9 15h3"/>',
    "globe": '<circle cx="12" cy="12" r="9"/><path d="M3 12h18"/><path d="M12 3c3 3 3 15 0 18c-3-3-3-15 0-18"/>',
    "cart": '<path d="M3 4h2l2.5 11h10L20 7H6.5"/><circle cx="9" cy="19" r="1.5"/><circle cx="17" cy="19" r="1.5"/>',
    "car": '<path d="M3 13l2-6h14l2 6v5H3z"/><circle cx="7.5" cy="18" r="1.5"/><circle cx="16.5" cy="18" r="1.5"/>',
    "cup": '<path d="M4 8h13v6a5 5 0 01-5 5H9a5 5 0 01-5-5z"/><path d="M17 10h2a2 2 0 010 5h-2"/>',
    "bolt": '<path d="M13 2L4 14h7l-1 8 9-12h-7z"/>',
    "pencil": '<path d="M4 20l4-1L19 8l-3-3L5 16z"/>',
    "lock": '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V7a4 4 0 018 0v4"/>',
    "cloud": '<path d="M7 18a5 5 0 010-10 6 6 0 0111.5 1.5A4.5 4.5 0 0118 18z"/>',
    "iphone": '<rect x="7" y="2" width="10" height="20" rx="2.5"/><path d="M11 18h2"/>',
    "arrow": '<path d="M5 12h14M13 6l6 6-6 6"/>',
    "x": '<path d="M6 6l12 12M18 6L6 18"/>',
    "grid": '<rect x="3" y="3" width="8" height="8" rx="2"/><rect x="13" y="3" width="8" height="8" rx="2"/><rect x="3" y="13" width="8" height="8" rx="2"/><rect x="13" y="13" width="8" height="8" rx="2"/>',
    "chart": '<path d="M4 20V10M10 20V4M16 20v-7M2 20h20"/>',
    "minus": '<circle cx="12" cy="12" r="9"/><path d="M8 12h8"/>',
    "import": '<path d="M12 3v12M7 10l5 5 5-5M4 21h16"/>',
    "play": '<path d="M8 5l11 7-11 7z"/>',
    "search": '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>',
    "link": '<path d="M10 14a4 4 0 005.7 0l3-3a4 4 0 00-5.7-5.7l-1 1"/><path d="M14 10a4 4 0 00-5.7 0l-3 3a4 4 0 005.7 5.7l1-1"/>',
    "qr": '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><path d="M14 14h3v3M21 14v7h-4M14 21v-1"/>',
    "menu": '<path d="M4 6h16M4 12h16M4 18h16"/>',
    "plus": '<path d="M12 5v14M5 12h14"/>',
}


def ic(nombre, s=18):
    return (f'<svg class="ic" width="{s}" height="{s}" viewBox="0 0 24 24" fill="none" stroke="currentColor" '
            f'stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">{ICONOS[nombre]}</svg>')


# Colores de categoría de la app (los de `nature` y marca de Web/tailwind.config.mjs)
AMBAR, VIOLETA, ROSA, TEAL, INDIGO, GRIS = "#F59E0B", "#8B5CF6", "#FB7185", "#00C2CB", "#6366F1", "#64748B"


def ar(icono, color, titulo, meta, monto="", extra=""):
    """Fila de registro como la de la app: ícono de categoría, nombre, detalle e importe."""
    m = f'<span class="aa">{monto}</span>' if monto else ""
    return (f'<div class="ar"><span class="ai" style="background:{color}">{ic(icono, 16)}</span>'
            f'<span class="ab"><span class="at">{titulo}</span><span class="am">{meta}</span>{extra}</span>{m}</div>')


def fuente(icono, texto, clase=""):
    """Etiqueta de origen de un borrador de la Bandeja."""
    return f'<span class="src {clase}">{ic(icono, 13)}{texto}</span>'


def tel_img(nombre, alt, ancho=240):
    return (f'<div class="phone" style="width:{ancho}px"><img src="app/{nombre}-es.jpg" alt="{alt}" '
            f'width="620" height="1348"></div>')


def tel(titulo, cuerpo, ancho=264, pie=""):
    """Teléfono dibujado con piezas de la app, para pantallas que la web aún no tiene en captura."""
    return (f'<div class="phone" style="width:{ancho}px"><div class="scr"><div class="scr-h">{titulo}</div>'
            f'{cuerpo}{pie}</div></div>')


def tag(tipo):
    return {"pro": '<span class="tag pro">PRO</span>', "free": '<span class="tag free">GRATIS</span>',
            "soon": '<span class="tag soon">EN CAMINO</span>', "new": '<span class="tag new">NUEVO</span>'}[tipo]


def btn(texto="Descargar gratis", clase=""):
    return f'<span class="btn {clase}">{texto}</span>'


def cap(nombre, alt, alto=False, solo_movil=False):
    """Captura real de hoy: escritorio o móvil según el ancho, oscuro o claro según el tema de la página."""
    cls = "cap tall" if alto else "cap"
    v = [("cmd", "movil-oscuro"), ("cml", "movil-claro")]
    if not solo_movil:
        v += [("cdd", "escritorio-oscuro"), ("cdl", "escritorio-claro")]
    else:
        v += [("cdd", "movil-oscuro"), ("cdl", "movil-claro")]
    imgs = "".join(f'<img class="{c}" src="capturas/{nombre}-{s}.jpg" alt="{alt}" loading="lazy">' for c, s in v)
    return f'<div class="{cls}">{imgs}</div>'


def lista(items):
    return "<ul>" + "".join(f"<li>{i}</li>" for i in items) + "</ul>"


# Datos de ejemplo compartidos por todas las maquetas
BANDEJA = [
    ar("cart", AMBAR, "Wong", "Supermercado · ··4821",
       "S/ 86.40", '<span class="srcs">' + fuente("card", "Apple Pay") + fuente("mail", "Correo del banco") + "</span>"),
    ar("car", VIOLETA, "Taxi al aeropuerto", "Transporte", "S/ 18.50",
       '<span class="srcs">' + fuente("spark", "Tu IA · Claude") + "</span>"),
    ar("bolt", ROSA, "Recibo de luz", "Servicios", "S/ 142.00",
       '<span class="srcs">' + fuente("image", "Captura") + "</span>"),
]

SALDOS = (
    '<div class="rows">'
    '<div class="rw"><span>Beto le debe a Ana</span><b>S/ 30.00</b></div>'
    '<div class="rw"><span>Ana le debe a Camila</span><b>S/ 80.00</b></div>'
    '<div class="rw teal"><span>Beto le debe a Camila</span><b>S/ 110.00</b></div>'
    '</div>'
)


def nav(enlaces, extra="", cta="Descargar"):
    e = "".join(f'<span class="nl">{x}</span>' for x in enlaces)
    return (f'<div class="mnav"><img class="logo ld" src="app/logo-oscuro.png" alt="Yala">'
            f'<img class="logo ll" src="app/logo-claro.png" alt="Yala"><span class="nls">{e}</span>'
            f'<span class="nr"><span class="pill">ES</span>{extra}<span class="btn sm">{cta}</span></span></div>')
