"""Genera index.html de la segunda vuelta «Yala IA, más presente» (14-dic-2026).

    python3 docs/propuestas/2026-12-14-mascota-yala-lugares/fuente/build.py

Lee las formas de formas.py, los lugares de lugares.py, las referencias de referencias.json, las capturas de ../img/ y
el estilo base de la primera vuelta (estilo_base.css, copiado). El HTML resultante es un solo fichero con imágenes por
ruta relativa: es la copia del artifact publicado. La primera vuelta (../../2026-12-14-mascota-yala/) no se toca.
"""
import html
import json
import os

from formas import (ACC_NOMBRE, ESTADOS, FORMAS, GRUPOS_ESTADO, NOMBRE, chispa_svg, demo, insignia, mascota)
from lugares import ETAPAS, LUGARES

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
REPO = os.path.abspath(os.path.join(RAIZ, "..", "..", ".."))
E = html.escape
F2 = [f for f, _, _ in FORMAS]
NOMF = {f: n for f, n, _ in FORMAS}
ARTIFACT_1 = "https://claude.ai/artifact/3MLc72AsxtckvH5BeMyrAq"


# ------------------------------------------------------------------ piezas HTML

def radios(dec_id, opciones, rec):
    out = []
    for k, t in opciones:
        out.append(f'<label class="r"><input type="radio" name="r-{dec_id}" value="{E(k)}"> '
                   f'<span>{E(k)} · {E(t)}{" <em>(recomendada)</em>" if k == rec else ""}</span></label>')
    return "".join(out)


def bloque_decision(dec_id, titulo, opciones, rec, por_que, grande=False):
    return (f'<div class="pick{" big" if grande else ""}" data-dec="{dec_id}" data-rec="{E(rec)}"><div class="pick-h"><b>Tu elección · {E(titulo)}</b>'
            f'<span class="pill">Recomendada: {E(rec)}</span></div><p class="small why">{por_que}</p>'
            f'<div class="ch">{radios(dec_id, opciones, rec)}</div>'
            f'<textarea id="n-{dec_id}" maxlength="600" placeholder="Nota (opcional)" aria-label="Nota sobre {E(titulo)}"></textarea></div>')


def par(fn, cls="par"):
    """Lo mismo en Gota y en Moneda, lado a lado. fn(forma) → HTML."""
    return f'<div class="{cls}">' + "".join(
        f'<div class="pa"><div class="pa-h">{E(NOMF[f])}</div>{fn(f)}</div>' for f in F2) + '</div>'


# ------------------------------------------------------------------ mapa

def seccion_mapa():
    cols = []
    for et_id, et_nombre, et_desc in ETAPAS:
        tiles = []
        for L in [x for x in LUGARES if x["etapa"] == et_id]:
            tag = '<span class="mt-dec">14-nov</span>' if not L["nuevo"] else '<span class="mt-new">Nuevo</span>'
            foco = "".join(f'<span class="mt-f f-{k}">{k}</span>' for k in L.get("foco", []))
            tiles.append(f'<a class="mt" href="#lugar-{L["id"]}">{demo("gota", L["estado"], cls="mt-svg")}'
                         f'<span class="mt-n">{L["n"]}</span><b>{E(L["t"])}</b>{tag}{foco}</a>')
        cols.append(f'<div class="mc"><div class="mc-h"><b>{E(et_nombre)}</b><span>{E(et_desc)}</span></div>{"".join(tiles)}</div>')
    return "".join(cols)


# ------------------------------------------------------------------ lugares

def figura_lugar(L, f):
    if L.get("mock"):
        return f'<figure><figcaption>{E(NOMF[f])}</figcaption>{L["mock"](f)}</figure>'
    return (f'<figure><figcaption>{E(NOMF[f])}</figcaption><div class="shot"><img src="img/{L["img"]}" alt="" loading="lazy">'
            f'{L["ov"](f)}</div></figure>')


def seccion_lugares():
    out = []
    etapa_prev = None
    for L in LUGARES:
        if L["etapa"] != etapa_prev:
            et = next(e for e in ETAPAS if e[0] == L["etapa"])
            out.append(f'<h3 class="et-h" id="etapa-{et[0]}">{E(et[1])}<span>{E(et[2])}</span></h3>')
            etapa_prev = L["etapa"]
        if L.get("img"):
            hoy = (f'<figure><figcaption>Hoy</figcaption><div class="shot"><img src="img/{L["img"]}" alt="{E(L["hoy"])}" loading="lazy"></div>'
                   f'</figure>')
        else:
            hoy = f'<figure><figcaption>Hoy</figcaption>{L["hoy_mock"]()}</figure>'
        filas = "".join(f'<div><dt>{a}</dt><dd>{E(L[b])}</dd></div>' for a, b in
                        (("Qué hace", "muestra"), ("Qué dice", "dice"), ("Cuándo sale", "sale"),
                         ("Cuándo se calla", "calla"), ("Por qué aporta", "valor"), ("Gota o Moneda aquí", "mejor")))
        foco = "".join(f'<span class="mt-f f-{k}">{k}</span>' for k in L.get("foco", []))
        tag = '<span class="tag">Decidido el 14-nov</span>' if not L["nuevo"] else '<span class="tag new">Nuevo</span>'
        dec = bloque_decision("l-" + L["id"], f'{L["n"]} · {L["t"]}', L.get("ops", [("A", "Sí, así"), ("B", "Solo el texto, sin mascota"), ("C", "Aquí no")]),
                              L.get("rec", "A"), E(L.get("por_que", L["valor"])))
        out.append(f'<article class="dc lugar" id="lugar-{L["id"]}"><h3><span class="num">{L["n"]}</span>{E(L["t"])} {tag}{foco}</h3>'
                   f'<p class="small hoy">Hoy: {E(L["hoy"])}</p>'
                   f'<div class="trio">{hoy}{figura_lugar(L, "gota")}{figura_lugar(L, "moneda")}</div>'
                   f'<dl class="ficha">{filas}</dl>{dec}</article>')
    return "".join(out)


# ------------------------------------------------------------------ mini pantallas para IA, PRO y Grupos

def mini(contenido, titulo="", cls=""):
    t = f'<div class="mn-t">{E(titulo)}</div>' if titulo else ""
    return f'<div class="mn {cls}">{t}{contenido}</div>'


def fila_reg(icono, nombre, sub, monto, chispa_=False, f=None, neg=True):
    ch = (f'<span class="rg-ia" title="Lo hizo {E(NOMBRE)}">{insignia(f, cls="rg-ins")}</span>' if (chispa_ and f) else "")
    return (f'<div class="rg"><span class="rg-ic">{icono}</span><span class="rg-tx"><b>{E(nombre)}{ch}</b><span>{E(sub)}</span></span>'
            f'<span class="rg-m{" neg" if neg else ""}">{E(monto)}</span></div>')


def burbuja_mini(f, state, texto, nombre=True):
    quien = f'<span class="bb-n">{chispa_svg("chs-in")} {E(NOMBRE)}</span>' if nombre else ""
    return f'<div class="mb">{demo(f, state, cls="mb-svg")}<div class="mb-b">{quien}{E(texto)}</div></div>'


IA_KIT = [
    ("chat", "En el chat", "La mascota es el avatar de cada respuesta de Yala IA, como la foto de un contacto.",
     lambda f: mini('<div class="ch-u">¿Cuánto gasté en comida este mes?</div>'
                    + f'<div class="ch-a">{demo(f, "reposo", cls="ch-av")}<div><span class="bb-n">{chispa_svg("chs-in")} {E(NOMBRE)}</span>'
                      'S/ 842 en Comidas, 12 % menos que en noviembre.</div></div>', "Yala IA")),
    ("pensando", "Al pensar", "Mientras prepara la respuesta, la mascota piensa y dice qué está haciendo, paso a paso.",
     lambda f: mini('<div class="ch-u">¿Cuánto gasté en comida este mes?</div>'
                    + f'<div class="ch-a">{demo(f, "pensando", cls="ch-av lg")}<div class="dim">Leyendo tus registros de diciembre…<br>Sumando Comidas…</div></div>', "Yala IA")),
    ("propone", "Al proponer", "Lo que la IA propone llega como borrador con la mascota: nada se guarda sin que lo revises.",
     lambda f: mini(burbuja_mini(f, "propone", "Te propongo dos registros. Revísalos antes de guardar.")
                    + fila_reg("🍕", "Pizzería Toscana", "Comidas · hoy", "S/ 48.00", True, f)
                    + fila_reg("🚕", "Taxi", "Movilidad · hoy", "S/ 15.00", True, f)
                    + '<div class="mn-btns"><span class="chip-ov">Guardar los dos</span><span class="chip-ov ghost">Editar</span></div>', "Yala IA")),
    ("crear", "Al crear con el asistente", "Presupuestos, metas, recordatorios y grupos creados con Yala IA: la mascota guía en pasos cortos.",
     lambda f: mini(burbuja_mini(f, "propone", "Con lo que gastas, te propongo S/ 900 al mes para Comidas.")
                    + '<div class="cr-steps"><span class="on">1 · Qué</span><span class="on">2 · Cuánto</span><span>3 · Revisar</span></div>'
                    + '<div class="cr-card"><b>Comidas</b><span>S/ 900 / mes</span><div class="cr-bar"><i style="width:62%"></i></div></div>', "Nuevo presupuesto")),
    ("resultado", "En el resultado", "Al guardar, una burbuja corta y la chispa se queda en lo creado. Después, silencio.",
     lambda f: mini(burbuja_mini(f, "creado", "Listo. Lleva la chispa para que sepas que lo preparé yo.")
                    + fila_reg("🍕", "Pizzería Toscana", "Comidas · hoy", "S/ 48.00", True, f), "Registros")),
    ("error", "En el error", "Si la IA no puede, lo dice sin culpar y ofrece otra forma. Nunca culpa a la red del usuario.",
     lambda f: mini(burbuja_mini(f, "ia-error", "No entendí bien el recibo. ¿Me dices el monto?")
                    + '<div class="mn-btns"><span class="chip-ov">Escribir el monto</span><span class="chip-ov ghost">Reintentar</span></div>', "Yala IA")),
]


def seccion_ia_kit():
    out = []
    for k, t, d, fn in IA_KIT:
        out.append(f'<div class="dc kit"><h3>{E(t)}</h3><p class="small">{E(d)}</p>{par(fn)}</div>')
    return '<div class="kits">' + "".join(out) + '</div>'


def marca_ia(f):
    return mini(
        fila_reg("🛒", "Wong", "Supermercado · ayer", "S/ 132.40")
        + fila_reg("🍕", "Pizzería Toscana", "Comidas · hoy · categoría puesta por Yala IA", "S/ 48.00", True, f)
        + fila_reg("💡", "Luz del Sur", "Servicios · 12 dic", "S/ 96.10")
        + f'<div class="cat-chip">{chispa_svg("chs-in")} Comidas <span>· sugerida</span></div>'
        + f'<div class="cr-card sm"><b>Movilidad</b><span>Propuesto por {E(NOMBRE)}</span></div>'
        + '<p class="mn-leg">Toca la chispa: «Lo preparó Yala IA el 14 dic. Puedes cambiarlo.»</p>', "Registros")


NIVELES = {
    "ia": dict(titulo="Presencia de Yala IA", rec="B", ops=[
        ("A", "Firma", "La chispa en lo que hizo la IA y la mascota pequeña solo dentro del chat.",
         "Lo mínimo. Se sabe qué hizo la IA, pero la mascota apenas se ve: es el «poquito» que no querías."),
        ("B", "Cara de Yala IA", "La mascota es el avatar del chat, aparece al pensar, al proponer, al crear con el asistente, en el resultado y en el error; la chispa marca todo lo hecho por la IA en la app; la entrada a Yala IA lleva su cara.",
         "Bien presente donde la IA trabaja, y callada donde no. Es la recomendada."),
        ("C", "Protagonista", "Además, un botón flotante con la mascota en todas las pestañas, saludo en el Panel cada mañana y un comentario tras cada registro que preparó la IA.",
         "Máxima presencia; el riesgo es que se vuelva ruido en pantallas de dinero y que el Panel deje de ser tuyo."),
    ], por_que="La mascota se llama Yala IA: es la IA. Con «Cara de Yala IA» está en cada momento en que la IA trabaja, que es lo que pediste, sin meterse en las pantallas donde solo miras tu dinero."),
    "pro": dict(titulo="Presencia en Yala Pro", rec="B", ops=[
        ("A", "Sello", "Una insignia «Pro» con la mascota diminuta junto a cada función Pro. No habla.",
         "Claro y sin presión, pero se queda corto: lo Pro no se siente distinto."),
        ("B", "Presenta", "La mascota con su insignia Pro presenta la oferta, explica cada función Pro la primera vez que la tocas, da las gracias una vez al suscribirte y luce la cosmética Pro.",
         "Pro se reconoce por la mascota en todas partes, sin cuentas atrás ni culpa. Es la recomendada."),
        ("C", "Anfitriona", "Además, la mascota con accesorio Pro en todas las pantallas para quien paga y recordatorios mensuales de lo que te dio Pro.",
         "Mucho brillo para quien paga; para quien no, la sensación de que todo está a la venta."),
    ], por_que="«Presenta» hace que todo lo Pro tenga la misma cara y explique qué te da, y nunca aparece en el cobro, al cancelar ni con una cuenta atrás."),
    "grupos": dict(titulo="Presencia en Grupos", rec="B", ops=[
        ("A", "Mediadora callada", "Solo en el grupo vacío y al quedar en cero («Cuentas claras»).",
         "Nada puede sentirse como señalar a alguien, pero casi no se ve."),
        ("B", "Presente", "Al crear e invitar, al dividir, en el resumen de saldos (con la balanza, sin tomar partido) y al saldar. Si Yala IA dividió o leyó el recibo, la chispa lo dice.",
         "Acompaña todo el ciclo del grupo y cuenta, nunca juzga. Es la recomendada."),
        ("C", "Integrante", "Además, aparece como un miembro más en la lista del grupo y comenta cada gasto nuevo.",
         "Muy visible; el riesgo es que parezca que Yala opina de quién gastó qué delante de los demás."),
    ], por_que="«Presente» pone a la mascota en cada paso del grupo con una regla que la hace segura: cuenta, no opina, y nunca señala a quién debe."),
}


def bloque_niveles(clave, demo_fn):
    N = NIVELES[clave]
    cols = "".join(
        f'<div class="nv{" rec" if k == N["rec"] else ""}"><div class="nv-h"><b>{E(k)} · {E(t)}</b>'
        f'{"<span class=pill>Recomendada</span>" if k == N["rec"] else ""}</div>{demo_fn(k)}'
        f'<p class="small"><b>Qué ves:</b> {E(d)}</p><p class="small"><b>Qué implica:</b> {E(r)}</p></div>'
        for k, t, d, r in N["ops"])
    dec = bloque_decision("n-" + clave, N["titulo"], [(k, t) for k, t, _, _ in N["ops"]], N["rec"], E(N["por_que"]), grande=True)
    return f'<div class="dc"><h3>{E(N["titulo"])}: tres niveles</h3><div class="nvs">{cols}</div>{dec}</div>'


def nivel_ia_demo(k):
    f = "gota"
    if k == "A":
        return mini(fila_reg("🍕", "Pizzería Toscana", "Comidas · hoy", "S/ 48.00", True, f)
                    + '<div class="ia-entry plain">Preguntar a Yala IA</div>', "Registros", "sm")
    if k == "B":
        return mini(burbuja_mini(f, "creado", "Listo, guardé tu gasto.")
                    + fila_reg("🍕", "Pizzería Toscana", "Comidas · hoy", "S/ 48.00", True, f)
                    + f'<div class="ia-entry">{demo(f, "reposo", cls="ie-svg")} Preguntar a Yala IA</div>', "Registros", "sm")
    return mini(burbuja_mini(f, "bienvenida", "Buenos días. Ayer guardé 3 gastos por ti.")
                + fila_reg("🍕", "Pizzería Toscana", "Comidas · hoy", "S/ 48.00", True, f)
                + f'<div class="fab">{demo(f, "reposo", cls="fab-svg")}</div>', "Registros", "sm")


def nivel_pro_demo(k):
    f = "gota"
    if k == "A":
        return mini(f'<div class="pro-row"><span>Exportar a Excel</span><span class="pro-b">{insignia(f, cls="pb-ins", con_chispa=False)} Pro</span></div>'
                    '<div class="pro-row"><span>Presupuestos con IA</span><span class="pro-b">Pro</span></div>', "Ajustes", "sm")
    if k == "B":
        return mini(burbuja_mini(f, "pro", "Exportar a Excel es parte de Yala Pro. Te cuento qué incluye.")
                    + '<div class="mn-btns"><span class="chip-ov">Ver Yala Pro</span><span class="chip-ov ghost">Ahora no</span></div>', "Exportar", "sm")
    return mini(f'<div class="pro-host">{mascota(f, "feliz", accesorio_="chullo", cls="ph-svg")}<span>Gracias por ser Pro. Este mes te ahorré 2 h de registros.</span></div>', "Panel", "sm")


def nivel_grupos_demo(k):
    f = "gota"
    if k == "A":
        return mini(f'<div class="gr-zero">{demo(f, "saldado", cls="gz-svg")}<b>Cuentas claras</b><span>Nadie debe nada.</span></div>', "Viaje a Cusco", "sm")
    if k == "B":
        return mini(burbuja_mini(f, "grupo", "Ana recibe S/ 40. Luis y tú ponen S/ 20 cada uno.")
                    + '<div class="gr-row"><span>Ana</span><span class="pos">recibe S/ 40</span></div>'
                    + '<div class="gr-row"><span>Luis</span><span>pone S/ 20</span></div><div class="gr-row"><span>Tú</span><span>pones S/ 20</span></div>',
                    "Viaje a Cusco", "sm")
    return mini(f'<div class="gr-row mem">{demo(f, "reposo", cls="gm-svg")}<span>Yala IA · integrante</span></div>'
                + '<div class="gr-row"><span>Ana</span><span class="pos">recibe S/ 40</span></div>'
                + burbuja_mini(f, "ayuda", "Luis añadió «Taxi al aeropuerto», S/ 60."), "Viaje a Cusco", "sm")


PRO_KIT = [
    ("La oferta de Yala Pro", "La mascota con su insignia presenta la oferta. Promete avisarte antes de cobrar. Sin cuenta atrás.",
     lambda f: mini(f'<div class="pw">{demo(f, "pro", cls="pw-svg")}<b>Prueba Yala Pro 7 días</b>'
                    '<span>Yala IA sin límite, presupuestos con IA, exportar y temas.</span>'
                    '<span class="dim">Te aviso 2 días antes de que termine la prueba.</span>'
                    '<span class="chip-ov">Empezar la prueba</span><span class="lnk">Ahora no</span></div>', "Yala Pro")),
    ("Una función Pro", "En vez de un candado gris, la mascota explica qué hace la función y qué incluye Pro. Una vez por función.",
     lambda f: mini(burbuja_mini(f, "pro", "Exportar a Excel es parte de Yala Pro: bajas tus registros con categorías y cuentas.")
                    + '<div class="mn-btns"><span class="chip-ov">Ver Yala Pro</span><span class="chip-ov ghost">Ahora no</span></div>', "Exportar")),
    ("La insignia", "Donde se lee «Pro» (Ajustes, tu plan, cada función) va la mascota diminuta con la insignia. Es la misma en toda la app.",
     lambda f: mini(f'<div class="pro-row"><span>Tu plan</span><span class="pro-b">{insignia(f, cls="pb-ins", con_chispa=False)} Yala Pro</span></div>'
                    f'<div class="pro-row"><span>Presupuestos con IA</span><span class="pro-b">{insignia(f, cls="pb-ins", con_chispa=False)} Pro</span></div>'
                    f'<div class="pro-row"><span>Temas de color</span><span class="pro-b">{insignia(f, cls="pb-ins", con_chispa=False)} Pro</span></div>', "Ajustes")),
    ("Al suscribirte", "Un gracias, una vez. Sin confeti a pantalla completa.",
     lambda f: mini(burbuja_mini(f, "hito", "Gracias por pasarte a Yala Pro. Ya tienes todo desbloqueado.")
                    + '<p class="mn-leg">Se va sola en 3 s.</p>', "Yala Pro")),
    ("La cosmética Pro", "Los accesorios de temporada son lo que se paga, no funciones que hagan falta. La forma y el nombre no cambian.",
     lambda f: mini('<div class="acc-row">' + "".join(f'<div>{mascota(f, "feliz", accesorio_=a, cls="acc-svg")}<span>{E(ACC_NOMBRE[a])}</span></div>'
                                                  for a in ("chalina", "chullo", "lentes")) + '</div>'
                    + '<p class="mn-leg">Chalina gratis; chullo y lentes, Pro.</p>', "Mascota")),
    ("Al cancelar", "Aquí la mascota no aparece. Cancelar es un botón claro y punto, sin «¿seguro?» ni caras tristes.",
     lambda f: mini('<div class="pro-row"><span>Cancelar Yala Pro</span><span class="dim">›</span></div>'
                    '<p class="mn-leg">Sin mascota a propósito.</p>', "Tu plan")),
]

GRUPOS_KIT = [
    ("Crear un grupo", "Al crear, la mascota explica en una línea cómo funciona y qué falta.",
     lambda f: mini(burbuja_mini(f, "ayuda", "Cada gasto del grupo se divide entre todos. Invita a quien comparta los gastos.")
                    + '<div class="mn-btns"><span class="chip-ov">Invitar personas</span></div>', "Nuevo grupo")),
    ("Invitar", "Prepara el enlace y dice qué verá quien lo abra. El mensaje que se comparte habla de ti en tercera persona.",
     lambda f: mini(burbuja_mini(f, "invita", "Te preparo el enlace. Quien lo abra entra a «Viaje a Cusco».")
                    + '<div class="share">«Jürgen te invita a dividir los gastos de Viaje a Cusco en Yala.»</div>', "Invitar")),
    ("Dividir", "Si Yala IA leyó el recibo o propuso la división, la chispa lo dice. Tú confirmas.",
     lambda f: mini(burbuja_mini(f, "propone", "Leí el recibo: S/ 180 entre 3, S/ 60 cada uno.")
                    + fila_reg("🍽️", "Cena en Cusco", "Dividido entre 3 · Yala IA leyó el recibo", "S/ 180.00", True, f), "Viaje a Cusco")),
    ("Saldos sin tomar partido", "La balanza: cuenta quién recibe y quién pone. Sin rojo, sin «debe» señalado, sin caras.",
     lambda f: mini(burbuja_mini(f, "grupo", "Ana recibe S/ 40. Luis y tú ponen S/ 20 cada uno.")
                    + '<div class="gr-row"><span>Ana</span><span class="pos">recibe S/ 40</span></div>'
                    + '<div class="gr-row"><span>Luis</span><span>pone S/ 20</span></div><div class="gr-row"><span>Tú</span><span>pones S/ 20</span></div>', "Viaje a Cusco")),
    ("Saldar", "Al quedar en cero, una vez: «Cuentas claras».",
     lambda f: mini(f'<div class="gr-zero">{demo(f, "saldado", cls="gz-svg")}<b>Cuentas claras</b><span>Nadie debe nada en Viaje a Cusco.</span></div>', "Viaje a Cusco")),
    ("Recordar un pago", "El recordatorio lo firma quien lo manda, no la mascota. La mascota solo lo prepara.",
     lambda f: mini(burbuja_mini(f, "invita", "Te preparo el recordatorio. Lo mandas tú.")
                    + '<div class="share">«Jürgen te recuerda los S/ 20 de Viaje a Cusco.»</div>', "Recordar")),
]


def seccion_kit(kit):
    return '<div class="kits">' + "".join(
        f'<div class="dc kit"><h3>{E(t)}</h3><p class="small">{E(d)}</p>{par(fn)}</div>' for t, d, fn in kit) + '</div>'


# ------------------------------------------------------------------ formas

def tabla_estados():
    filas = []
    for g in GRUPOS_ESTADO:
        for e in [x for x in ESTADOS if x[3] == g]:
            filas.append(f'<tr><td><span class="tag">{E(g)}</span> <b>{E(e[1])}</b></td>'
                         f'<td class="tsv">{demo("gota", e[0], cls="ts-svg")}</td><td class="tsv">{demo("moneda", e[0], cls="ts-svg")}</td>'
                         f'<td>{E(e[4])}</td><td>{E(e[5]) if e[5] else "—"}</td></tr>')
    return "".join(filas)


def tamanos():
    tam = [16, 24, 32, 64, 120]

    def fila(fondo):
        return (f'<div class="tz {fondo}">' + "".join(
            f'<div class="tz-c">{"".join(f"<div class=tz-i style=width:{t}px>{mascota(f, "reposo", sombra=False)}</div>" for f in F2)}'
            f'<span>{t} pt</span></div>' for t in tam) + '</div>')
    return fila("cl") + fila("os")


COMPARA = [
    ("Qué comunica", "Algo líquido, amable y propio. No dice «dinero» sola; la ranura lo sugiere.", "Dinero, sin explicarlo. También dice «pagar», «cobrar»."),
    ("Como cara de una IA", "Funciona: una forma blanda parece alguien que te ayuda.", "Rara: una moneda que piensa y propone parece un juego de casino o un banco."),
    ("Chica (insignia, 16-24 pt)", "Se reconoce por la silueta aunque no se vea la cara.", "Se vuelve un círculo con rayitas: se confunde con un icono de moneda o de precio."),
    ("Grande (bienvenida, oferta)", "Elegante; la ranura y el brillo se leen bien.", "Muy vistosa; el borde acuñado luce."),
    ("Claro y oscuro", "Buena en los dos; el índigo es de Yala.", "El oro se apaga sobre blanco; mejor en oscuro."),
    ("En Grupos", "Neutral: no recuerda quién pone la plata.", "Pone el dinero en el centro, justo donde más incomoda hablar de él."),
    ("En PRO", "La insignia Pro se lee como un sello.", "Moneda + Pro se lee como «paga»: más presión de venta."),
    ("Parecido con otras", "Hay gotas en otras apps, pero ninguna alcancía-gota conocida en finanzas.", "Monedas con cara existen en juegos y bancos; cuesta distinguirla."),
]


def tabla_compara():
    return "".join(f'<tr><td><b>{E(a)}</b></td><td>{E(b)}</td><td>{E(c)}</td></tr>' for a, b, c in COMPARA)


def tabla_por_lugar():
    return "".join(f'<tr><td>{E(L["n"])} · {E(L["t"])}</td><td>{E(L["mejor"])}</td></tr>' for L in LUGARES)


# ------------------------------------------------------------------ nombre

NOMBRE_OPS = [
    ("A", "No se puede", "En Ajustes › Personalización › Yala IA ve «Yala IA» y nada más. Personaliza color y accesorio, no el nombre.",
     "Un solo nombre en todas partes: en la app, en la ayuda, en los avisos y en Grupos. «Yala IA» se aprende como marca.",
     "Algunos querrán bautizarla. Es menos «mía» que una mascota con nombre propio.", True),
    ("B", "Apodo solo para él", "Puede ponerle un apodo («Pepa») que ve en sus burbujas. Los avisos, la ayuda, la App Store y los Grupos siguen diciendo «Yala IA».",
     "Cariño personal sin perder la marca hacia afuera.",
     "Dos nombres para lo mismo: «Pepa» en la burbuja y «Yala IA» en el aviso confunde, y soporte no sabe de quién habla.", False),
    ("C", "Se puede del todo", "El nombre que elija sale en toda su app, también en avisos y en Live Activity.",
     "Máxima personalización.",
     "«Yala IA» deja de ser un nombre que todos reconocen; un aviso de «Pepa» en la pantalla bloqueada no se entiende; en Grupos, cada persona vería otro nombre y habría que decidir cuál manda.", False),
]

NOMBRE_DONDE = [
    ("En la app", "«Yala IA» en cada burbuja y en el chat.", "El apodo en las burbujas; «Yala IA» en el chat y en la ayuda.", "El nombre elegido en todas partes."),
    ("En avisos y Live Activity", "«Yala IA».", "«Yala IA»: lo ve cualquiera en la pantalla bloqueada.", "El nombre elegido."),
    ("En Grupos", "«Yala IA» para todos.", "«Yala IA» para todos.", "¿El de quién? Cada persona vería otro, o manda el de quien creó el grupo."),
]


def seccion_nombre():
    cols = "".join(
        f'<div class="nv{" rec" if r else ""}"><div class="nv-h"><b>{E(k)} · {E(t)}</b>{"<span class=pill>Recomendada</span>" if r else ""}</div>'
        f'{mock_nombre(k)}<p class="small"><b>Qué ve:</b> {E(v)}</p><p class="small"><b>Qué se gana:</b> {E(g)}</p>'
        f'<p class="small"><b>Qué se arriesga:</b> {E(a)}</p></div>' for k, t, v, g, a, r in NOMBRE_OPS)
    tabla = "".join(f'<tr><td><b>{E(a)}</b></td><td>{E(b)}</td><td>{E(c)}</td><td>{E(d)}</td></tr>' for a, b, c, d in NOMBRE_DONDE)
    return cols, tabla


def mock_nombre(k):
    f = "gota"
    v = {"A": '<span class="dim">Yala IA</span>', "B": '<span class="dim">Apodo: Pepa ›</span>', "C": '<span class="dim">Pepa ›</span>'}[k]
    b = {"A": "Hola, soy Yala IA.", "B": "Hola, soy Pepa.", "C": "Hola, soy Pepa."}[k]
    return mini(f'<div class="pro-row"><span>Nombre</span>{v}</div>' + burbuja_mini(f, "bienvenida", b, nombre=False), "Yala IA", "sm")


# ------------------------------------------------------------------ referencias

def seccion_refs():
    R = json.load(open(os.path.join(AQUI, "referencias.json"), encoding="utf-8"))
    tema = {"ia": "IA", "permisos": "Permisos", "pro": "PRO", "onboarding": "Bienvenida", "nombre": "Nombre", "grupos": "Grupos", "widget": "Widget"}
    lbl = {"tomar": "Tomamos", "evitar": "Evitamos", "referencia": "Para decidir"}
    return "".join(
        f'<a class="ref {k}" href="https://inspicado.com/reference/{aid}/{sid}" target="_blank" rel="noopener">'
        f'<img src="referencias/{fn}.jpg" alt="{E(app)}: {E(t)}" loading="lazy"><div><span class="lbl">{lbl[k]} · {tema[g]}</span>'
        f'<b>{E(t)}</b><span class="app">{E(app)}</span><p class="small" style="margin:6px 0 0">{E(d)}</p></div></a>'
        for fn, app, aid, sid, ed, t, d, k, g in R), len(R)


# ------------------------------------------------------------------ estilo y guion

def css_animaciones():
    ruta = os.path.join(REPO, "docs", "ux", "mascota-yalitto-2.3", "fuente", "estilo.css")
    txt = open(ruta, encoding="utf-8").read()
    base = txt[txt.index("/* ---------- animaciones de los estados ---------- */"):txt.index("/* tablas que pasan a tarjetas en el móvil */")]
    base = base.replace("body.slow{--d:8s}", "")
    extra = """
.yl{--d:4.8s}.slow .yl{--d:8s}
.st-primero .y-all,.st-hito .y-all,.st-bienvenida .y-all,.st-saldado .y-all,.st-creado .y-all{animation:hop var(--d) infinite}
.st-primero .x-pop,.st-hito .x-pop,.st-bienvenida .x-pop,.st-saldado .x-pop,.st-creado .x-pop,.st-propone .x-pop,.st-pro .x-pop,.st-invita .x-pop,.st-permiso .x-pop,.st-ia-error .x-pop{animation:pop var(--d) infinite}
.st-primero .x-draw{stroke-dasharray:32;animation:draw var(--d) infinite}
.yl .x-slip,.yl .x-tw,.yl .x-spin,.yl .x-wave rect,.yl .x-bal{transform-box:fill-box;transform-origin:50% 50%}
.st-primero .x-slip{animation:slip var(--d) ease-in infinite}
@keyframes slip{0%,10%{transform:translateY(-30px);opacity:0}16%{opacity:1}34%{transform:translateY(56px);opacity:1}40%,100%{transform:translateY(66px);opacity:0}}
.st-pausa .y-body{animation:breathe 6s ease-in-out infinite}
.yl .x-z{transform-box:fill-box}
.st-pausa .x-z{animation:zz 3s ease-in-out infinite}
@keyframes zz{0%{transform:translateY(4px);opacity:0}30%,70%{opacity:1}100%{transform:translateY(-8px);opacity:0}}
.x-tw{animation:tw 2.4s ease-in-out infinite}@keyframes tw{0%,100%{transform:scale(.7) rotate(0);opacity:.6}50%{transform:scale(1.1) rotate(20deg);opacity:1}}
.st-sincroniza .x-spin{animation:spin 1.6s linear infinite}@keyframes spin{to{transform:rotate(360deg)}}
.st-sincroniza .y-all{animation:sway 2.6s ease-in-out infinite}
.st-escucha .x-wave rect{animation:wv 1s ease-in-out infinite}.st-escucha .x-wave .w1{animation-delay:.1s}.st-escucha .x-wave .w2{animation-delay:.2s}.st-escucha .x-wave .w3{animation-delay:.3s}.st-escucha .x-wave .w4{animation-delay:.4s}
@keyframes wv{0%,100%{transform:scaleY(.5)}50%{transform:scaleY(1.2)}}
.st-escucha .y-all{animation:look var(--d) ease-in-out infinite}
.st-propone .y-all,.st-invita .y-all,.st-permiso .y-all{animation:lean var(--d) ease-in-out infinite}
.st-ia-error .y-all{animation:sink var(--d) ease-in-out infinite}
.st-pro .y-all{animation:nod var(--d) infinite}
.st-grupo .x-bal{animation:bal 3.6s ease-in-out infinite}@keyframes bal{0%,100%{transform:rotate(-4deg)}50%{transform:rotate(4deg)}}
@media (prefers-reduced-motion:reduce){.yl *{animation:none!important}}
.rm .yl *{animation:none!important}.rm .yl .f.main{opacity:1!important}.rm .yl .f:not(.main){opacity:0!important}
"""
    return base + extra


CSS_EXTRA = r"""
.mn .bb-n,.pm .bb-n{font-size:10.5px;gap:4px;margin-bottom:2px}
.pm{display:flex;flex-direction:column;gap:10px;font-size:12.5px;line-height:1.4;position:relative;max-width:none}
.pm .chip-ov{font-size:12px;padding:6px 12px;align-self:flex-start}.mn .chip-ov{padding:4px 9px}
.pm-h{font:700 20px var(--f-d);color:#fff;margin-top:26px}.pm-p{margin:0;color:#B9B7D3}
.pm-m{display:grid;place-items:center}.pm-svg{width:96px;height:auto}.pm-svg.sm{width:48px;flex:none}
.pm-bb{background:#1C1B36;border-radius:4px 14px 14px 14px;padding:8px 10px;color:#ECEBF7}.pm-row{display:flex;gap:8px;align-items:flex-start}
.pm-l{color:#A3A1BF;text-align:center}.pm-ol{margin:0;padding-left:18px;color:#D6D4EC;display:grid;gap:4px}
.pm-alert{position:absolute;left:12%;right:12%;top:40%;background:rgba(40,40,48,.96);border-radius:14px;text-align:center;padding:12px 10px 0;display:grid;gap:4px;box-shadow:0 10px 30px rgba(0,0,0,.5)}
.pm-alert b{font-size:12.5px;color:#fff}.pm-alert span{color:#C9C9D2;font-size:11px}.pm-ab{display:grid;grid-template-columns:1fr 1fr;border-top:1px solid #444;margin-top:6px}
.pm-ab span{padding:8px;color:#4EA1FF;font-size:12.5px}.pm-ab span+span{border-left:1px solid #444;font-weight:600}
.pm.lock{background:linear-gradient(160deg,#3b2f5c,#1a1530 60%,#0d0b18)}
.pm-lock{text-align:center;color:#fff;display:grid;margin:24px 0 10px}.pm-lock span{font-size:13px;opacity:.85}.pm-lock b{font:600 54px/1 var(--f-d)}
.pm-push{display:flex;gap:8px;background:rgba(255,255,255,.14);backdrop-filter:blur(8px);border-radius:16px;padding:9px 10px;color:#fff}
.pm-push>div{display:grid;gap:1px}.pm-push b{font-size:12.5px}.pm-push span{font-size:12px;display:flex;gap:4px;align-items:center}
.pm-q{font-size:10px!important;opacity:.7;text-transform:uppercase;letter-spacing:.04em}
.pm-ic{width:26px;height:26px;border-radius:7px;background:#5B5EE4;color:#fff;display:grid!important;place-items:center;font:700 14px var(--f-d);flex:none}
.pm-note{font-size:11px;color:#D6D4EC;margin:auto 0 0}
.xw{display:grid;justify-items:center;gap:8px;padding:40px 0}
.xw-w{width:170px;height:170px;border-radius:26px;background:linear-gradient(160deg,#2A2870,#121130);color:#fff;padding:14px;display:flex;flex-direction:column;justify-content:flex-end;gap:2px;box-shadow:0 10px 30px rgba(0,0,0,.25)}
.xw-w b{font:700 20px var(--f-d)}.xw-w span{font-size:12px;color:#D6D4EC}.xw-k{display:flex;align-items:center;gap:4px;font-size:10.5px!important;color:#A3A1BF!important}
.xw-svg{width:54px;height:auto;margin-bottom:auto}
.hero2{display:grid;grid-template-columns:1.25fr 1fr;gap:28px;align-items:center}
.hero-duo{display:grid;grid-template-columns:1fr 1fr;gap:10px;background:var(--card);border:1px solid var(--line);border-radius:22px;padding:18px}
.hero-duo figure{margin:0;text-align:center}.hero-duo svg{width:100%;height:auto;max-width:170px}.hero-duo figcaption{font:600 14px var(--f-d)}
.dec-nueva{background:light-dark(#FFF7E8,#2A2112);border:1px solid light-dark(#F3D9A6,#5A4420);border-radius:14px;padding:12px 16px;margin:14px 0;font-size:15px}
.mapa{display:grid;grid-template-columns:repeat(4,1fr);gap:12px}
.mc{background:var(--card);border:1px solid var(--line);border-radius:18px;padding:12px;display:flex;flex-direction:column;gap:6px}
.mc-h b{display:block;font:700 15px var(--f-d)}.mc-h span{font-size:12px;color:var(--muted)}
.mt{display:grid;grid-template-columns:34px 1fr;grid-template-rows:auto auto;column-gap:8px;align-items:center;text-decoration:none;color:inherit;border:1px solid var(--line);border-radius:12px;padding:6px 8px;background:var(--bg)}
.mt:hover{border-color:var(--acc)}.mt-svg{width:34px;height:auto;grid-row:1/3}
.mt b{font:600 13px/1.2 var(--f-b)}.mt-n{display:none}
.mt-dec,.mt-new{font:600 10.5px var(--f-b);text-transform:uppercase;letter-spacing:.05em;justify-self:start;padding:1px 6px;border-radius:5px;grid-column:2}
.mt-dec{background:var(--line);color:var(--muted)}.mt-new{background:var(--acc-soft);color:var(--acc)}
.mt-f{display:inline-block;font:700 10px var(--f-b);padding:1px 5px;border-radius:5px;margin-left:4px;vertical-align:middle;text-transform:uppercase}
.f-IA{background:light-dark(#FFF1DD,#3A2A12);color:var(--warn)}.f-PRO{background:#16152B;color:#F5C451}.f-Grupos{background:light-dark(#E3F4EA,#163323);color:var(--good)}
.mt .mt-f{grid-column:2;justify-self:start;margin:2px 0 0}
.leyenda{display:flex;gap:14px;flex-wrap:wrap;font-size:13px;color:var(--muted);margin:10px 0 0}
.et-h{font-size:22px;margin:30px 0 12px;display:flex;align-items:baseline;gap:10px;flex-wrap:wrap}.et-h span{font:400 14px var(--f-b);color:var(--muted)}
.tag.new{background:var(--acc-soft);color:var(--acc)}
.hoy{margin:-6px 0 12px}
.trio{display:grid;grid-template-columns:repeat(3,minmax(0,280px));gap:16px;justify-content:start}
.trio figure{margin:0}.trio .shot,.trio .phone{border-radius:30px}
.ov-svg{display:block;width:100%;height:auto}
.ov-bb{position:absolute;border-radius:3.4cqw;padding:2.2cqw 3cqw;font:500 3.2cqw/1.35 var(--f-b);box-shadow:0 1cqw 3cqw rgba(0,0,0,.25)}
.ov-bb.dk{background:#24234A;color:#ECEBF7;border:1px solid #3A3870}.ov-bb.lt{background:#fff;color:#16152B;border:1px solid #E2E1EE}
.bb-n{display:flex;align-items:center;gap:1cqw;font:700 2.6cqw var(--f-b);letter-spacing:.02em;opacity:.8;margin-bottom:.6cqw}
.chs{width:16px;height:16px;display:inline-block;vertical-align:middle}.chs-in{width:1.15em;height:1.15em;display:inline-block;flex:none}
.ov-ins{position:absolute}.ov-ins svg{width:100%;height:auto;display:block}
.chip-ov.abs{position:absolute;white-space:nowrap}
.ov-t{position:absolute;font:500 3.3cqw/1.35 var(--f-b);color:#ECEBF7}.ov-t.lt{color:#16152B}.ov-t.c{text-align:center}.ov-t b{font-weight:700}.ov-t .dim{color:#A3A1BF}
.kits{display:grid;grid-template-columns:repeat(auto-fit,minmax(340px,1fr));gap:18px}.kits .dc{margin:0}
.par{display:grid;grid-template-columns:1fr 1fr;gap:10px}.pa-h{font:600 12px var(--f-b);color:var(--muted);margin-bottom:4px;text-transform:uppercase;letter-spacing:.06em}
.mn{background:#0E0D1C;color:#ECEBF7;border-radius:18px;padding:10px;font-size:12px;line-height:1.35;min-height:190px;border:1px solid var(--line)}
.mn.sm{min-height:150px}
.mn-t{font:700 13px var(--f-d);margin:0 0 8px;color:#fff}
.mn .dim,.dim{color:#A3A1BF}
.ch-u{background:#5B5EE4;color:#fff;border-radius:12px 12px 2px 12px;padding:6px 9px;margin:0 0 8px auto;max-width:85%;width:fit-content}
.ch-a{display:flex;gap:6px;align-items:flex-start}.ch-a>div{background:#1C1B36;border-radius:2px 12px 12px 12px;padding:6px 9px}
.ch-av{width:26px;flex:none;height:auto}.ch-av.lg{width:40px}
.mb{display:flex;gap:6px;align-items:flex-start;margin-bottom:8px}.mb-svg{width:38px;flex:none;height:auto}
.mb-b{background:#1C1B36;border-radius:2px 12px 12px 12px;padding:6px 9px}
.rg{display:flex;gap:7px;align-items:center;padding:6px 2px;border-bottom:1px solid #2B2945}.rg-ic{width:22px;height:22px;border-radius:7px;background:#25234A;display:grid;place-items:center;font-size:12px;flex:none}
.rg-tx{flex:1;display:grid}.rg-tx b{font-weight:600;display:flex;align-items:center;gap:4px}.rg-tx span{color:#A3A1BF;font-size:10.5px}
.rg-m{font-weight:600;white-space:nowrap}.rg-ia{display:inline-flex}.rg-ins{width:17px;height:auto}
.mn-btns{display:flex;gap:6px;flex-wrap:wrap;margin-top:8px}.mn .chip-ov{font-size:11px;padding:4px 9px}
.mn-leg{font-size:10.5px;color:#A3A1BF;margin:8px 0 0}
.cr-steps{display:flex;gap:4px;margin:4px 0 8px}.cr-steps span{flex:1;font-size:10px;text-align:center;border-radius:6px;padding:3px;background:#25234A;color:#A3A1BF}.cr-steps .on{background:#5B5EE4;color:#fff}
.cr-card{background:#18172B;border:1px solid #2B2945;border-radius:12px;padding:8px 10px;display:grid;gap:3px}.cr-card span{color:#A3A1BF;font-size:11px}
.cr-card.sm{margin-top:8px}.cr-bar{height:6px;border-radius:9px;background:#25234A;overflow:hidden}.cr-bar i{display:block;height:100%;background:#6063F1}
.cat-chip{display:inline-flex;align-items:center;gap:4px;margin-top:8px;border:1px solid #4E4BD8;border-radius:99px;padding:3px 9px;font-size:11px}.cat-chip span{color:#A3A1BF}
.ia-entry{display:flex;align-items:center;gap:6px;margin-top:8px;background:#25234A;border-radius:99px;padding:5px 10px;font-weight:600}.ia-entry.plain{justify-content:center}
.ie-svg{width:22px;height:auto}
.fab{position:relative;margin:8px 0 0 auto;width:44px;height:44px;border-radius:50%;background:#25234A;display:grid;place-items:center;border:1px solid #3A3870}.fab-svg{width:34px;height:auto}
.pro-row{display:flex;justify-content:space-between;align-items:center;padding:7px 0;border-bottom:1px solid #2B2945}
.pro-b{display:inline-flex;align-items:center;gap:4px;background:#16152B;color:#F5C451;border:1px solid #3a3420;border-radius:99px;padding:2px 8px 2px 4px;font-weight:700;font-size:11px}.pb-ins{width:16px;height:auto}
.pro-host{display:flex;gap:8px;align-items:center}.ph-svg{width:60px;flex:none;height:auto}
.pw{display:grid;justify-items:center;text-align:center;gap:6px}.pw-svg{width:86px;height:auto}.pw b{font:700 15px var(--f-d)}.pw .lnk{color:#A3A1BF;font-size:11px}
.acc-row{display:grid;grid-template-columns:repeat(3,1fr);gap:4px;text-align:center}.acc-svg{width:100%;height:auto}.acc-row span{font-size:10.5px;color:#A3A1BF}
.gr-row{display:flex;justify-content:space-between;align-items:center;padding:6px 0;border-bottom:1px solid #2B2945}.gr-row .pos{color:#5BD08F}
.gr-row.mem{justify-content:flex-start;gap:6px}.gm-svg{width:24px;height:auto}
.gr-zero{display:grid;justify-items:center;text-align:center;gap:4px;padding:10px 0}.gz-svg{width:80px;height:auto}.gr-zero span{color:#A3A1BF}
.share{background:#18172B;border:1px dashed #3A3870;border-radius:10px;padding:7px 9px;font-style:italic;margin-top:6px}
.nvs{display:grid;grid-template-columns:repeat(3,1fr);gap:14px}
.nv{border:1px solid var(--line);border-radius:16px;padding:12px;background:var(--bg)}.nv.rec{border:2px solid var(--acc)}
.nv-h{display:flex;justify-content:space-between;align-items:center;gap:6px;margin-bottom:8px;flex-wrap:wrap}
.nv .mn{margin-bottom:8px}
.pick.big{border-top:2px solid var(--acc)}
.duo-st{display:grid;grid-template-columns:1fr 1fr;gap:14px}
.stage2{border-radius:22px;padding:18px;display:grid;grid-template-columns:1fr 1fr;gap:10px;justify-items:center;border:1px solid var(--line)}
.stage2.claro{background:#F4F4F6;color:#16152B}.stage2.oscuro{background:#0E0D1C;color:#ECEBF7}
.stage2 .cell{display:grid;justify-items:center;gap:6px;width:100%}.stage2 .cell b{font:600 13px var(--f-d)}
.stage2 svg{width:min(190px,38vw);height:auto}
.stage2 .bb2{grid-column:1/-1;max-width:420px;text-align:center;border-radius:14px;padding:8px 12px;font-size:14px;background:#1C1B36;color:#ECEBF7}
.stage2.claro .bb2{background:#fff;color:#16152B;box-shadow:0 4px 14px rgba(20,20,60,.08)}
.seg .grp{font:600 11px var(--f-b);text-transform:uppercase;letter-spacing:.06em;color:var(--muted);width:100%;margin-top:6px}
.tsv svg{width:58px;height:auto}
.tz{display:flex;gap:18px;align-items:flex-end;padding:14px 16px;flex-wrap:wrap}.tz.cl{background:#F4F4F6;color:#16152B}.tz.os{background:#0E0D1C;color:#ECEBF7}
.tz-c{display:grid;justify-items:center;gap:4px;font-size:11px}.tz-c>div{display:flex;gap:6px;align-items:flex-end}.tz-i svg{width:100%;height:auto;display:block}
.tzw{border:1px solid var(--line);border-radius:18px;overflow:hidden}
.reglas{display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));gap:14px}
.final2{display:grid;gap:10px}.final2 .rf{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:12px 16px}
@media (max-width:700px){.pm{padding:8px 6px;font-size:7px;gap:5px}.pm-h{font-size:10px;margin-top:10px}.pm-p,.pm-ol,.pm-l{font-size:7px}
 .pm-svg{width:40px}.pm-svg.sm{width:20px}.pm .chip-ov{font-size:7px;padding:3px 6px}.pm-bb{padding:4px 5px;font-size:7px}
 .pm-lock{margin:8px 0 4px}.pm-lock b{font-size:22px}.pm-lock span,.pm-push b,.pm-push span{font-size:7px}.pm-push{padding:4px;gap:4px;border-radius:8px}
 .pm-alert{padding:5px 4px 0}.pm-alert b,.pm-alert span,.pm-ab span{font-size:6.5px}.pm-ab span{padding:4px}
 .pm-note,.pm .bb-n,.pm-q{font-size:6px!important}.pm-ic{width:14px;height:14px;font-size:8px}
 .xw{padding:10px 0}.xw-w{width:100%;height:auto;aspect-ratio:1;border-radius:16px;padding:8px}.xw-w b{font-size:11px}.xw-w span{font-size:7px}.xw-svg{width:28px}}
@media (max-width:1000px){.mapa{grid-template-columns:repeat(2,1fr)}.nvs{grid-template-columns:1fr}.hero2{grid-template-columns:1fr}}
@media (max-width:700px){.trio{grid-template-columns:repeat(3,minmax(0,1fr));gap:6px}.trio figcaption{font-size:11px}.kits{grid-template-columns:1fr}.mapa{grid-template-columns:1fr}
 .par{gap:6px}.mn{padding:8px;font-size:11px}}
"""

JS = r"""
const $=s=>document.querySelector(s);
const esc=s=>String(s).replace(/[&<>"]/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;"}[c]));
document.querySelectorAll(".theme button").forEach(b=>b.onclick=()=>{const v=b.dataset.t;
 if(v==="auto")document.documentElement.removeAttribute("data-theme");else document.documentElement.dataset.theme=v;
 document.querySelectorAll(".theme button").forEach(x=>x.setAttribute("aria-pressed",x===b));});
/* reproductor: las dos formas a la vez */
let estado="reposo";const stage=$("#stage"),info=$("#st-info");
function pinta(){const e=EST.find(x=>x.id===estado);stage.querySelector(".c-gota .sv").innerHTML=SV["gota|"+estado];stage.querySelector(".c-moneda .sv").innerHTML=SV["moneda|"+estado];
 const bb=stage.querySelector(".bb2");bb.textContent=e.dice||"";bb.hidden=!e.dice;
 info.innerHTML=`<div><b>Cuándo sale</b>${esc(e.sale)}</div><div><b>Qué dice</b>${e.dice?esc("«"+e.dice+"»"):"Nada: la cara basta."}</div><div><b>Cuándo se calla</b>${esc(e.calla)}</div>`;}
let h="";let g0="";EST.forEach(e=>{if(e.g!==g0){h+=`<span class="grp">${esc(e.g==="Base"?"Base":e.g)}</span>`;g0=e.g;}h+=`<button type="button" data-k="${e.id}" aria-pressed="${e.id===estado}">${esc(e.nombre)}</button>`;});
$("#seg-est").innerHTML=h;
$("#seg-est").onclick=ev=>{const b=ev.target.closest("button");if(!b)return;estado=b.dataset.k;
 $("#seg-est").querySelectorAll("button").forEach(x=>x.setAttribute("aria-pressed",x===b));pinta();};
$("#chk-lento").onchange=e=>document.body.classList.toggle("slow",e.target.checked);
$("#chk-rm").onchange=e=>document.body.classList.toggle("rm",e.target.checked);
$("#sel-fondo").onchange=e=>{stage.className="stage2 "+e.target.value;};
pinta();
/* decisiones */
const DEC=[...document.querySelectorAll(".pick")].map(p=>({id:p.dataset.dec,rec:p.dataset.rec,t:p.querySelector(".pick-h b").textContent.replace("Tu elección · ","")}));
const elec={};
function resumen(){$("#decs").innerHTML=DEC.map(d=>`<div><b>${esc(d.t)}</b>${elec[d.id]?`<span>${esc(elec[d.id])}</span>`:'<em class="small">Sin elegir</em>'}</div>`).join("");
 const n=DEC.filter(d=>elec[d.id]).length;$("#cuenta").textContent=`${n} de ${DEC.length} elegidas`;}
const setRadio=(id,k)=>{const r=document.querySelector(`input[name="r-${id}"][value="${CSS.escape(k)}"]`);if(r){r.checked=true;elec[id]=k;}};
document.querySelectorAll('.pick input[type=radio]').forEach(r=>r.onchange=()=>{elec[r.name.slice(2)]=r.value;resumen();});
resumen();
let db=null;const stat=t=>{$("#st").textContent=t;};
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
    est_js = [dict(id=e[0], nombre=e[1], g=e[3], sale=e[4], dice=e[5], calla=e[6]) for e in ESTADOS]
    sv = {f"{f}|{e[0]}": demo(f, e[0], cls="st-svg", label=f"{NOMF[f]}, estado {e[1]}") for f in F2 for e in ESTADOS}
    refs, nrefs = seccion_refs()
    nombre_cols, nombre_tabla = seccion_nombre()
    css_base = open(os.path.join(AQUI, "estilo_base.css"), encoding="utf-8").read()
    anim = css_animaciones()
    n_nuevos = sum(1 for L in LUGARES if L["nuevo"])
    n_dec = sum(1 for L in LUGARES if not L["nuevo"])
    n_cap = sum(1 for L in LUGARES if L["nuevo"] and L.get("img"))
    hero = "".join(f'<figure>{demo(f, "bienvenida")}<figcaption>{E(NOMF[f])}</figcaption></figure>' for f in F2)

    doc = f'''<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Yala IA, más presente: lugares, IA, PRO, Grupos y Gota o Moneda</title>
<meta name="claude:search" content="Segunda vuelta de la mascota de una app de finanzas personales para iPhone, que se llama Yala IA: mapa de {len(LUGARES)} lugares de la app (bienvenida, primeros pasos, permisos, asistente de IA, voz, borradores, hitos, oferta Pro, Grupos, avisos, widget, Live Activity) con capturas reales y la mascota dibujada encima en dos formas, Gota y Moneda; tres niveles de presencia para IA, Pro y Grupos; comparación de las dos formas; si el usuario puede cambiarle el nombre; y referencias de otras apps. Cada punto con recomendación y selector que guarda la elección.">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&family=Space+Grotesk:wght@500;600;700&display=swap">
<style>{css_base}{CSS_EXTRA}{anim}</style>
</head>
<body>
<nav class="top" aria-label="Secciones"><div class="wrap">
<a href="#mapa">Mapa</a><a href="#lugares">1 · Lugares</a><a href="#ia">2 · IA</a><a href="#pro">3 · PRO</a><a href="#grupos">4 · Grupos</a>
<a href="#forma">5 · Gota o Moneda</a><a href="#nombre">6 · Nombre</a><a href="#refs">Referencias</a><a href="#decidir">Decidir</a>
<div class="theme" role="group" aria-label="Tema de la página"><button data-t="auto" aria-pressed="true">Auto</button><button data-t="light" aria-pressed="false">Claro</button><button data-t="dark" aria-pressed="false">Oscuro</button></div>
</div></nav>

<header class="band"><div class="wrap hero2">
<div><div class="kicker">Segunda vuelta · 14 de diciembre de 2026 · solo maquetas</div>
<h1>Yala IA, más presente</h1>
<p class="lead">La mascota se llama <b>Yala IA</b> y es la cara de la IA. Aquí está en {len(LUGARES)} lugares de la app, cada uno con la pantalla de hoy y la propuesta en <b>Gota</b> y en <b>Moneda</b>, lado a lado. Además: cómo vive en todo lo de IA, PRO y Grupos, cuál de las dos formas rinde mejor y si se le puede cambiar el nombre.</p>
<div class="dec-nueva"><b>Lo que decidiste el 14-dic y cambia respecto a la primera vuelta:</b> la Gota y la Moneda siguen vivas las dos; todo lo de IA, todo lo PRO y Grupos lo comunica la mascota, bien presente y no apenas un poco; los lugares ya no son solo siete; y se llama «Yala IA», sin nombre aparte. Eso reemplaza el «discreta» y el nombre Yali que recomendaba la <a href="{ARTIFACT_1}" target="_blank" rel="noopener">primera vuelta</a>.</div>
<div class="sum"><div><b>Recomendación en una línea:</b> la <b>Gota</b> en toda la app, como <b>cara de Yala IA</b> en todo lo de IA, <b>presentando</b> lo PRO y <b>presente sin tomar partido</b> en Grupos, en los {len(LUGARES)} lugares salvo donde se indica, y con el nombre «Yala IA» <b>sin poder cambiarlo</b>.</div></div>
</div>
<div class="hero-duo" aria-label="Las dos formas">{hero}</div>
</div></header>

<section class="band" id="mapa"><div class="wrap">
<div class="kicker">De un vistazo</div><h2>El mapa: dónde aparece Yala IA</h2>
<p class="lead">{len(LUGARES)} lugares: los {n_dec} decididos el 14-nov y {n_nuevos} nuevos, ordenados por el momento de uso. Toca uno para ir a su propuesta.</p>
<div class="mapa">{seccion_mapa()}</div>
<div class="leyenda"><span><span class="mt-dec">14-nov</span> decidido el 14 de noviembre</span><span><span class="mt-new">Nuevo</span> propuesto ahora</span><span><span class="mt-f f-IA">IA</span><span class="mt-f f-PRO">PRO</span><span class="mt-f f-Grupos">Grupos</span> lugares donde tiene que estar bien presente</span></div>
</div></section>

<section class="band" id="presente"><div class="wrap">
<div class="grid2">
<div class="dc"><h3>Muy presente, sin volverse molesta</h3><ul class="t">
<li><b>Donde trabaja la IA, está la mascota.</b> Donde la IA dejó algo, está la chispa <span class="chs">{chispa_svg("chs")}</span>.</li>
<li><b>Lo que es PRO lleva su insignia</b>, y la mascota lo explica una vez por función.</li>
<li><b>En Grupos cuenta, no opina.</b> Nunca señala a quién debe.</li>
<li>Habla una vez por momento y se calla. Cada animación dura 1-3 s y queda quieta.</li>
<li>Si la ignoras dos veces seguidas en un sitio, se duerme ahí siete días. Fuera de IA, PRO y Grupos, una burbuja por pantalla y sesión.</li></ul></div>
<div class="dc"><h3>Dónde se calla igual</h3><ul class="t">
<li>Encima de un importe, del teclado o de «Guardar». El Panel es tuyo: ahí solo con «Protagonista».</li>
<li>Con «Ocultar montos» puesto no dice cifras: «Movilidad pasó de su presupuesto».</li>
<li>En la hoja de cobro de Apple, al cancelar Pro y en errores de un formulario.</li>
<li>En lo que se comparte con otras personas: ahí habla Yala de ti en tercera persona.</li>
<li>Se apaga en Ajustes › Personalización › Yala IA, entera o por sitio, y con «Reducir movimiento» no se mueve.</li></ul></div>
</div></div></section>

<section class="band" id="lugares"><div class="wrap">
<div class="kicker">Parte 1</div><h2>Los lugares, uno por uno</h2>
<p class="lead">Cada lugar trae la captura de hoy (Yala Dev en el simulador, datos de prueba) y la propuesta dibujada encima en Gota y en Moneda. {n_cap} de los nuevos tienen captura real; los que viven fuera de la app (widget) se dibujan.</p>
{seccion_lugares()}
</div></section>

<section class="band" id="ia"><div class="wrap">
<div class="kicker">Parte 2</div><h2>Yala IA, bien presente</h2>
<p class="lead">Como la mascota se llama Yala IA, no acompaña a la IA: <b>es</b> la IA. Aparece en cada momento en que la IA trabaja, y la chispa marca en toda la app lo que la IA hizo.</p>
{seccion_ia_kit()}
<div class="dc"><h3>«Esto lo hizo la IA», en toda la app</h3><p class="small">Un registro, una categoría o un presupuesto que puso Yala IA lleva la mascota diminuta con la chispa. Al tocarla: qué hizo, cuándo y cómo cambiarlo. Desaparece si lo editas tú.</p>{par(marca_ia)}</div>
{bloque_niveles("ia", nivel_ia_demo)}
</div></section>

<section class="band" id="pro"><div class="wrap">
<div class="kicker">Parte 3</div><h2>Yala Pro, bien presente</h2>
<p class="lead">Todo lo Pro tiene la misma cara: la mascota con su insignia. Explica qué te da, una vez, sin cuenta atrás, sin culpa y sin aparecer cuando pagas o cancelas.</p>
{seccion_kit(PRO_KIT)}
{bloque_niveles("pro", nivel_pro_demo)}
</div></section>

<section class="band" id="grupos"><div class="wrap">
<div class="kicker">Parte 4</div><h2>Grupos, bien presente</h2>
<p class="lead">En Grupos la mascota acompaña todo el ciclo —crear, invitar, dividir, saldar— con una regla: cuenta, no juzga. Usa el color por defecto para todos, así nadie ve «su» mascota contra la de otro.</p>
{seccion_kit(GRUPOS_KIT)}
{bloque_niveles("grupos", nivel_grupos_demo)}
</div></section>

<section class="band" id="forma"><div class="wrap">
<div class="kicker">Parte 5</div><h2>Gota frente a Moneda</h2>
<p class="lead">Las dos con las mismas caras y los mismos {len(ESTADOS)} estados. Elige un estado para verlas moverse a la vez; en la app cada animación dura 1-3 s y luego se queda quieta.</p>
<div class="dc"><div class="player">
<div><div id="stage" class="stage2 oscuro"><div class="cell c-gota"><b>Gota</b><div class="sv"></div></div><div class="cell c-moneda"><b>Moneda</b><div class="sv"></div></div><div class="bb2"></div></div>
<div class="ctl"><label>Fondo <select id="sel-fondo"><option value="oscuro">Oscuro</option><option value="claro">Claro</option></select></label>
<label><input type="checkbox" id="chk-lento"> Más lento</label><label><input type="checkbox" id="chk-rm"> Simular Reducir movimiento</label></div></div>
<div><div class="seg" id="seg-est" role="group" aria-label="Estados"></div><div class="st-info" id="st-info"></div></div>
</div></div>
<div class="dc"><h3>Chica y grande, en claro y oscuro</h3><p class="small">De la insignia (16 pt) a la bienvenida (120 pt). A 16-24 pt es donde se juega la chispa de «lo hizo la IA» y la insignia Pro.</p><div class="tzw">{tamanos()}</div></div>
<div class="dc"><h3>Comparación honesta</h3><div style="overflow-x:auto"><table class="t stack"><thead><tr><th></th><th>Gota</th><th>Moneda</th></tr></thead><tbody>{tabla_compara()}</tbody></table></div></div>
<div class="dc"><h3>Todos los estados</h3><div style="overflow-x:auto"><table class="t stack"><thead><tr><th>Estado</th><th>Gota</th><th>Moneda</th><th>Cuándo sale</th><th>Qué dice</th></tr></thead><tbody>{tabla_estados()}</tbody></table></div></div>
<div class="dc"><h3>¿Mezclarlas? Lugar por lugar</h3><p class="small">Dónde rinde mejor cada una. Aun así, la recomendación es <b>una sola forma en toda la app</b>: si en el chat es una gota y en la oferta Pro una moneda, deja de ser la misma Yala IA.</p>
<div style="overflow-x:auto"><table class="t stack"><thead><tr><th>Lugar</th><th>Qué forma rinde mejor y por qué</th></tr></thead><tbody>{tabla_por_lugar()}</tbody></table></div>
{bloque_decision("forma", "Forma", [("A", "Gota en toda la app"), ("B", "Moneda en toda la app"), ("C", "Mezclar: Gota en general y Moneda en dinero y PRO")], "A",
        "La Gota rinde mejor como cara de una IA, se lee chica y no pone el dinero en el centro de Grupos ni de PRO. La Moneda dice «finanzas» sola, pero Yala ya lo dice: es una app de finanzas. Mezclar rompe el reconocimiento.", grande=True)}</div>
</div></section>

<section class="band" id="nombre"><div class="wrap">
<div class="kicker">Parte 6</div><h2>El nombre: Yala IA. ¿Se puede cambiar?</h2>
<p class="lead">Decidiste que se llama «Yala IA», sin un nombre aparte. Los diez nombres de la <a href="{ARTIFACT_1}#nombre" target="_blank" rel="noopener">primera vuelta</a> quedan descartados. Lo que queda por decidir es si cada persona puede cambiárselo. El color y el accesorio se siguen personalizando como en la <a href="{ARTIFACT_1}#personal" target="_blank" rel="noopener">primera vuelta</a>.</p>
<div class="dc"><div class="nvs">{nombre_cols}</div>
<h3 style="margin-top:18px">Cómo se nombra en cada sitio</h3><div style="overflow-x:auto"><table class="t stack"><thead><tr><th></th><th>A · No se puede</th><th>B · Apodo</th><th>C · Del todo</th></tr></thead><tbody>{nombre_tabla}</tbody></table></div>
{bloque_decision("nombre", "Cambiar el nombre", [(k, t) for k, t, *_ in NOMBRE_OPS], "A",
        "Yala IA es el nombre de un producto, no de una mascota tuya: sale en avisos, en la ayuda, en la App Store y delante de otras personas en Grupos. Un solo nombre se aprende; dos confunden.", grande=True)}</div>
</div></section>

<section class="band" id="refs"><div class="wrap">
<div class="kicker">Inspiración, no diseños de Yala</div><h2>Referencias</h2>
<p class="lead">{nrefs} pantallas nuevas de apps publicadas, consultadas una a una en Inspicado el 14-dic (sin repetir las quince de la primera vuelta). Cada una enlaza a su fuente y tiene copia local. Tomamos ideas, no personajes ni marcas.</p>
<div class="refs">{refs}</div>
</div></section>

<section class="band" id="decidir"><div class="wrap">
<div class="kicker">Cierre</div><h2>Recomendación y decisión</h2>
<div class="final2">
<div class="rf"><b>Forma · Gota en toda la app.</b> Es más bonita y rinde mejor como cara de una IA, se lee chica en insignias y no pone el dinero en el centro de Grupos ni de PRO. Deja decidida la forma para el ticket de construcción.</div>
<div class="rf"><b>IA · Cara de Yala IA.</b> La mascota en cada momento en que la IA trabaja y la chispa en todo lo que hizo. Deja decidido que el chat, la voz, los borradores, los presupuestos y todo lo que se crea con el asistente llevan la mascota.</div>
<div class="rf"><b>PRO · Presenta.</b> La insignia en todo lo Pro y una explicación por función, sin cuenta atrás ni culpa, nunca al pagar ni al cancelar. Deja decidido cómo se ven la oferta, las funciones Pro y la cosmética.</div>
<div class="rf"><b>Grupos · Presente.</b> Crear, invitar, dividir, saldos con la balanza y «Cuentas claras». Deja decidido que la mascota entra en Grupos ya, no «después», como decía la primera vuelta.</div>
<div class="rf"><b>Nombre · Yala IA, sin cambiarlo.</b> Deja fuera el campo «nombre» de Personalización; color y accesorio siguen.</div>
<div class="rf"><b>Lugares · sí en todos, salvo los marcados.</b> Cada lugar tiene su elección abajo; lo recomendado está marcado.</div>
</div>
<div class="dc" style="margin-top:18px"><div class="pick-h"><b>Tus elecciones</b><span id="cuenta" class="pill"></span></div>
<div class="decs" id="decs"></div>
<div class="btns"><button id="allrec" type="button">Marcar todo lo recomendado</button><button id="save" type="button">Guardar mis elecciones</button><span id="st" role="status"></span></div></div>
</div></section>

<p class="foot">Propuesta para decidir; no cambia la app. Fuente: docs/propuestas/2026-12-14-mascota-yala-lugares/ en el repo de Yala. Capturas de Yala Dev con datos de prueba.</p>
<script>const EST={json.dumps(est_js, ensure_ascii=False)};const SV={json.dumps(sv, ensure_ascii=False)};</script>
<script>{JS}</script>
</body>
</html>
'''
    salida = os.path.join(RAIZ, "index.html")
    with open(salida, "w", encoding="utf-8") as f:
        f.write(doc)
    print(salida, len(doc.encode()), "bytes,", len(LUGARES), "lugares,", n_nuevos, "nuevos")


if __name__ == "__main__":
    construir()
