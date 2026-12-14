"""Lo que se dibuja encima de cada captura nueva. Coordenadas en puntos (402 × 874), medidas sobre ../img/ con una
rejilla de 50 pt. Los lugares sin captura (permiso de avisos, avisos de banco, push y widget) se dibujan enteros."""
from formas import NOMBRE, chispa_svg, demo
from piezas import E, bb, ins, linea, m, tapa


def bienvenida(f):
    return (tapa(68, 70, 46, 46, "#3a3590", r=23) + m(f, "bienvenida", 91, 92, 44)
            + tapa(120, 76, 60, 20, "#2c2870") + linea("<b>Yala IA</b>", 124, 76, 120)
            + tapa(12, 334, 220, 26, "#28235f") + linea("¡Hola! Soy Yala IA.", 16, 337, 220)
            + m(f, "bienvenida", 330, 365, 86))


def primeros_pasos(f):
    return (bb("Con tus cuentas, sé de dónde sale cada gasto.", 120, 218, 196, cola="der")
            + m(f, "ayuda", 352, 300, 66))


def voz(f):
    return (m(f, "escucha", 112, 478, 42) + ins(f, 302, 632, 18)
            + bb("Te escucho. Cuando termines, te enseño lo que entendí.", 66, 676, 270))


def borradores_ia(f):
    return (ins(f, 205, 490, 18) + ins(f, 196, 639, 18)
            + m(f, "creado", 52, 752, 62)
            + bb("Te dejé 2 borradores listos. Revísalos y guárdalos con un toque.", 92, 716, 290))


def chat(f):
    return m(f, "reposo", 336, 236, 52) + m(f, "bienvenida", 201, 640, 128)


def chat_propone(f):
    return (m(f, "propone", 252, 302, 44) + ins(f, 199, 348, 16) + ins(f, 190, 508, 16)
            + bb("Te propongo dos registros. Revísalos antes de guardar.", 60, 700, 300))


def crear_asistente(f):
    return (tapa(40, 370, 36, 38, "#1e1d47", r=8) + m(f, "propone", 58, 389, 42)
            + tapa(76, 362, 230, 22, "#1e1d47") + linea("<b>Yala IA te propone presupuestos</b>", 80, 363, 240))


def estadisticas_ia(f):
    return (tapa(28, 676, 34, 36, "#14132e", r=8) + m(f, "pensando", 45, 694, 36)
            + tapa(66, 682, 250, 24, "#14132e")
            + linea(f'{chispa_svg("chs-in")} <b>Yala IA</b> · Resumen de tu mes', 70, 684, 250))


def hito(f):
    return m(f, "hito", 318, 196, 78)


def oferta_pro(f):
    return (tapa(8, 143, 40, 42, "#131225", r=10) + m(f, "pro", 28, 164, 42)
            + bb("Te aviso 2 días antes de que termine la prueba.", 56, 76, 270))


def funcion_pro(f):
    return tapa(18, 166, 62, 62, "#0d0c19", r=14) + m(f, "pro", 49, 197, 64)


def grupos_inicio(f):
    return m(f, "ayuda", 201, 458, 92)


def grupo_creado(f):
    return tapa(160, 428, 82, 80, "#2b2a45", r=40) + m(f, "invita", 201, 466, 76)


def grupo_saldos(f):
    return (m(f, "grupo", 262, 140, 52)
            + bb("En total recibes S/ 490.81. Tú pones S/ 40 en Piso compartido.", 204, 210, 188))


def grupo_saldar(f):
    return (m(f, "saldado", 336, 432, 62)
            + bb("Cuando confirmes, te digo si quedan cuentas claras.", 196, 488, 196))


def carga(f):
    return (m(f, "sincroniza", 201, 610, 76)
            + linea("Traigo tus datos de iCloud; puede tardar un poco.", 70, 660, 262, "c dim"))


def live(f):
    return tapa(30, 520, 52, 32, "#33298a", r=8) + m(f, "escucha", 50, 536, 32)


# ------------------------------------------------------------------ dibujados (sin captura)

def _tel(contenido, cls=""):
    return f'<div class="phone pm {cls}">{contenido}</div>'


def _bb(texto):
    return f'<div class="pm-bb"><span class="bb-n">{chispa_svg("chs-in")} {E(NOMBRE)}</span>{E(texto)}</div>'


def permiso_hoy():
    return _tel('<div class="pm-h">Avisos</div><p class="pm-p">Activa los avisos para enterarte de tus pagos y presupuestos.</p>'
                '<span class="chip-ov">Activar avisos</span>'
                '<div class="pm-alert"><b>«Yala» quiere enviarte notificaciones</b><span>Pueden incluir alertas, sonidos e '
                'indicadores.</span><div class="pm-ab"><span>No permitir</span><span>Permitir</span></div></div>')


def permiso_prop(f):
    return _tel('<div class="pm-h">Avisos</div>' + f'<div class="pm-m">{demo(f, "permiso", cls="pm-svg")}</div>'
                + _bb("Te aviso cuando un presupuesto se acerque al límite o llegue un gasto del banco. Nada de publicidad.")
                + '<span class="chip-ov">Activar avisos</span><span class="pm-l">Ahora no</span>')


def banco_hoy():
    return _tel('<div class="pm-h">Avisos del banco</div><p class="pm-p">Reenvía a Yala los correos de tu banco y cada gasto '
                'llega solo a tu Bandeja.</p><ol class="pm-ol"><li>Elige tu correo</li><li>Crea el filtro</li><li>Espera tu '
                'primer gasto</li></ol><span class="chip-ov">Empezar</span>')


def banco_prop(f):
    return _tel('<div class="pm-h">Avisos del banco</div>'
                + f'<div class="pm-row">{demo(f, "ayuda", cls="pm-svg sm")}'
                + _bb("Leo los correos de tu banco y te dejo cada gasto listo en la Bandeja. No muevo dinero ni guardo tus claves.")
                + '</div><ol class="pm-ol"><li>Elige tu correo</li><li>Crea el filtro</li><li>Espera tu primer gasto</li></ol>'
                  '<span class="chip-ov">Empezar</span>')


def _push(titulo, cuerpo):
    return (f'<div class="pm-push"><span class="pm-ic">y</span><div><span class="pm-q">Yala · ahora</span>'
            f'<b>{E(titulo)}</b><span>{cuerpo}</span></div></div>')


def push_hoy():
    return _tel('<div class="pm-lock"><span>lun 14 dic</span><b>9:41</b></div>'
                + _push("Tienes 2 gastos por revisar", "Están en tu Bandeja.")
                + _push("Comidas fuera va en 90 %", "Te quedan S/ 87 hasta fin de mes."), "lock")


def push_prop(f):
    return _tel('<div class="pm-lock"><span>lun 14 dic</span><b>9:41</b></div>'
                + _push("Yala IA", f'{chispa_svg("chs-in")} Te dejé 2 borradores listos en la Bandeja.')
                + _push("Comidas fuera va en 90 %", "Te quedan S/ 87 hasta fin de mes.")
                + '<p class="pm-note">El primero lo escribió la IA y lo firma Yala IA. El segundo es del sistema y lo firma '
                  'Yala, sin mascota. El icono es siempre el de la app.</p>', "lock")


def widget_hoy():
    return ('<div class="xw"><div class="xw-w hoy"><span class="xw-k">Este mes</span><b>S/ 2,431</b><span>gastado</span>'
            '<span class="xw-k">Comidas 62 %</span></div><p class="small">Widget pequeño de hoy</p></div>')


def widget_prop(f):
    return (f'<div class="xw"><div class="xw-w">{demo(f, "reposo", cls="xw-svg")}<b>Hoy van 3</b>'
            f'<span>Comidas, en 62 %</span><span class="xw-k">{chispa_svg("chs-in")} Yala IA</span></div>'
            '<p class="small">Widget pequeño · propuesta</p></div>')
