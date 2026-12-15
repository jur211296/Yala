"""Genera index.html de la tercera vuelta «Yala IA sobre pantallas fieles» (14-dic-2026).

    python3 docs/propuestas/2026-12-14-mascota-yala-fiel/fuente/build.py

Cada maqueta parte de una captura real de Yala Dev en el tema de fábrica (../img/) y se recompone con piezas de piezas.py. Los
lugares y las variantes viven en lugares.py. Las vueltas anteriores (../../2026-12-14-mascota-yala/ y
../../2026-12-14-mascota-yala-lugares/) no se tocan. La página carga las imágenes por ruta relativa: se publica como
artifact desde ficheros (index.html + img/ + referencias/).
"""
import html
import json
import os

from formas import ESTADOS, demo
from lugares import BANDEJA, ESTADO_TXT, LUGARES, PARTES, VARIANTES

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
REPO = os.path.abspath(os.path.join(RAIZ, "..", "..", ".."))
E = html.escape
ARTIFACT_2 = "https://claude.ai/artifact/WaX3NizqgHxriw1PBkF2CL"


# ------------------------------------------------------------------ bloques de respuesta

def bloque_ok(dec_id, titulo):
    """Lo aceptado: «se ve bien» o «ajustar», con comentario."""
    return (f'<div class="pick" data-dec="{dec_id}" data-rec="Se ve bien" data-t="{E(titulo)}">'
            f'<div class="ch">'
            f'<label class="r"><input type="radio" name="r-{dec_id}" value="Se ve bien"> <span>Se ve bien</span></label>'
            f'<label class="r"><input type="radio" name="r-{dec_id}" value="Ajustar"> <span>Ajustar</span></label></div>'
            f'<textarea id="n-{dec_id}" maxlength="600" placeholder="Comentario (opcional)" aria-label="Comentario sobre {E(titulo)}"></textarea></div>')


def bloque_var(dec_id, titulo, opciones, rec, por_que):
    radios = "".join(
        f'<label class="r"><input type="radio" name="r-{dec_id}" value="{E(k)}"> <span>{E(k)} · {E(n)}'
        f'{" <em>(recomendada)</em>" if k == rec else ""}</span></label>' for k, n in opciones)
    return (f'<div class="pick" data-dec="{dec_id}" data-rec="{E(rec)}" data-t="{E(titulo)}">'
            f'<div class="pick-h"><b>Tu elección · {E(titulo)}</b><span class="pill">Recomendada: {E(rec)}</span></div>'
            f'<p class="small why">{por_que}</p><div class="ch">{radios}</div>'
            f'<textarea id="n-{dec_id}" maxlength="600" placeholder="Comentario (opcional)" aria-label="Comentario sobre {E(titulo)}"></textarea></div>')


def fig(titulo, contenido, cls=""):
    return f'<figure class="{cls}"><figcaption>{titulo}</figcaption>{contenido}</figure>'


# ------------------------------------------------------------------ mapa

ESTADO_CLS = {"aceptado": "g", "ajustado": "a", "pendiente": "w", "despues": "d"}


def seccion_mapa():
    filas = []
    for L in LUGARES:
        est = L["estado_final"]
        filas.append(f'<a class="mt e-{ESTADO_CLS[est]}" href="#lugar-{L["id"]}">{demo("gota", L["cara"], cls="mt-svg")}'
                     f'<span class="mt-n">{L["n"]}</span><b>{E(L["t"])}</b><span class="mt-e">{E(ESTADO_TXT[est])}</span></a>')
    filas.append(f'<a class="mt e-w" href="#bandeja-compacta">{demo("gota", "reposo", cls="mt-svg")}'
                 f'<span class="mt-n">+</span><b>Encabezado compacto de la Bandeja</b><span class="mt-e">Por elegir</span></a>')
    cuenta = {k: sum(1 for L in LUGARES if L["estado_final"] == k) for k in ESTADO_CLS}
    return "".join(filas), cuenta


# ------------------------------------------------------------------ lugares

def tarjeta_lugar(L):
    hoy = fig("Hoy · captura real de Yala Dev" if L.get("hoy_real", True) else "Hoy · dibujado (ver nota)", L["hoy"]())
    props = L["prop"]()
    if isinstance(props, str):
        props = [("Propuesta", props)]
    rec = VARIANTES[L["var"]]["rec"] + " ·" if L.get("var") else None
    figs = hoy + "".join(fig(E(n) + (" · recomendada" if rec and n.startswith(rec) else ""), c,
                             "prop" + (" rec" if rec and n.startswith(rec) else "")) for n, c in props)
    nota = f'<p class="note small">{L["nota"]}</p>' if L.get("nota") else ""
    filas = "".join(f'<div><dt>{a}</dt><dd>{L[b]}</dd></div>' for a, b in
                    (("Qué hace", "hace"), ("Qué dice", "dice"), ("Cuándo sale y cuándo se calla", "cuando")) if L.get(b))
    ajuste = (f'<p class="ajuste"><b>Tu ajuste:</b> «{E(L["pidio"])}»<br><b>Qué cambié:</b> {L["cambio"]}</p>'
              if L.get("pidio") else "")
    if L["estado_final"] == "pendiente" and L.get("var"):
        V = VARIANTES[L["var"]]
        dec = bloque_var("l-" + L["id"], f'{L["n"]} · {L["t"]}', V["ops"], V["rec"], V["por_que"])
    else:
        dec = bloque_ok("l-" + L["id"], f'{L["n"]} · {L["t"]}')
    tag = f'<span class="tag t-{ESTADO_CLS[L["estado_final"]]}">{E(ESTADO_TXT[L["estado_final"]])}</span>'
    n = len(props) + 1
    return (f'<article class="dc lugar" id="lugar-{L["id"]}"><h3><span class="num">{L["n"]}</span>{E(L["t"])} {tag}</h3>'
            f'{ajuste}<div class="fila f{min(n, 4)}">{figs}</div>{nota}'
            f'<dl class="ficha">{filas}</dl>{dec}</article>')


def seccion_grupo(clave):
    return "".join(tarjeta_lugar(L) for L in LUGARES if L["grupo"] == clave)


def seccion_bandeja():
    B = BANDEJA
    figs = fig("Hoy · captura real de Yala Dev", B["hoy"]()) + "".join(
        fig(f'{E(k)} · {E(n)}{" · recomendada" if k == B["rec"] else ""}', c, "prop" + (" rec" if k == B["rec"] else ""))
        for k, n, c in B["vars"])
    medidas = "".join(f'<div class="bar"><span>{E(et)}</span><i style="width:{v / B["max"] * 100:.1f}%"></i><b>{v} pt</b></div>'
                      for et, v in B["medidas"])
    detalle = "".join(f'<div><dt>{E(k)}</dt><dd>{d}</dd></div>' for k, d in B["detalle"])
    dec = bloque_var("bandeja-encabezado", "Encabezado de la Bandeja", [(k, n) for k, n, _ in B["vars"]], B["rec"], B["por_que"])
    return (f'<article class="dc" id="bandeja-compacta"><h3><span class="num">+</span>Encabezado compacto de la Bandeja '
            f'<span class="tag t-w">Por elegir</span></h3>'
            f'<p class="ajuste"><b>Tu pedido:</b> «{E(B["pidio"])}»</p>'
            f'<div class="fila f4">{figs}</div>'
            f'<h4>Dónde empieza el primer registro</h4><p class="small">Medido en la captura, desde arriba de la pantalla '
            f'(874 pt de alto en el iPhone 17 Pro). Menos es mejor.</p><div class="bars">{medidas}</div>'
            f'<dl class="ficha">{detalle}</dl>{dec}</article>')


# ------------------------------------------------------------------ animaciones

def seccion_animaciones():
    usados = ["reposo", "bienvenida", "escucha", "pensando", "propone", "creado", "ia-error", "ayuda", "error",
              "sincroniza", "hito", "pasado", "pro", "invita", "grupo", "saldado", "primero", "permiso"]
    nombre = {e[0]: e[1] for e in ESTADOS}
    cuando = {e[0]: e[4] for e in ESTADOS}
    return "".join(f'<figure class="an">{demo("gota", s, cls="an-svg", label=nombre[s])}<figcaption><b>{E(nombre[s])}</b>'
                   f'<span>{E(cuando[s])}</span></figcaption></figure>' for s in usados)


def seccion_referencias():
    refs = json.load(open(os.path.join(AQUI, "referencias.json"), encoding="utf-8"))
    out = []
    for r in refs:
        out.append(f'<figure class="ref"><a href="{E(r["url"])}"><img src="referencias/{E(r["f"])}" alt="{E(r["app"])}" loading="lazy"></a>'
                   f'<figcaption><b>{E(r["app"])}</b> <span class="pill">Punto {E(r["punto"])}</span><span>{E(r["toma"])}</span>'
                   f'<a href="{E(r["url"])}">Ver en Inspicado</a></figcaption></figure>')
    return "".join(out)


def seccion_partes():
    return "".join(f'<div class="pt"><b>{E(a)}</b><span class="pill g">{E(b)}</span><p class="small">{E(c)}</p></div>'
                   for a, b, c in PARTES)


# ------------------------------------------------------------------ estilo y guion

def css_animaciones():
    ruta = os.path.join(REPO, "docs", "ux", "mascota-yalitto-2.3", "fuente", "estilo.css")
    txt = open(ruta, encoding="utf-8").read()
    base = txt[txt.index("/* ---------- animaciones de los estados ---------- */"):txt.index("/* tablas que pasan a tarjetas en el móvil */")]
    base = base.replace("body.slow{--d:8s}", "")
    return base + open(os.path.join(AQUI, "animaciones.css"), encoding="utf-8").read()


def construir():
    css = open(os.path.join(AQUI, "estilo.css"), encoding="utf-8").read() + css_animaciones()
    js = open(os.path.join(AQUI, "guion.js"), encoding="utf-8").read()
    mapa, cuenta = seccion_mapa()
    plantilla = open(os.path.join(AQUI, "plantilla.html"), encoding="utf-8").read()
    reemplazos = {
        "{{CSS}}": css, "{{JS}}": js, "{{MAPA}}": mapa,
        "{{N_ACEPTADO}}": str(cuenta["aceptado"]), "{{N_AJUSTADO}}": str(cuenta["ajustado"]),
        "{{N_PENDIENTE}}": str(cuenta["pendiente"] + 1), "{{N_DESPUES}}": str(cuenta["despues"]),
        "{{BANDEJA}}": seccion_bandeja(), "{{PENDIENTES}}": seccion_grupo("pendiente"),
        "{{AJUSTADOS}}": seccion_grupo("ajustado"), "{{ACEPTADOS}}": seccion_grupo("aceptado"),
        "{{ANIM}}": seccion_animaciones(), "{{REFS}}": seccion_referencias(),
        "{{PARTES}}": seccion_partes(), "{{ARTIFACT_2}}": ARTIFACT_2,
        "{{HERO}}": demo("gota", "bienvenida", cls="hero-svg", label="Yala IA saluda"),
    }
    for k, v in reemplazos.items():
        plantilla = plantilla.replace(k, v)
    with open(os.path.join(RAIZ, "index.html"), "w", encoding="utf-8") as fh:
        fh.write(plantilla)
    print("index.html:", len(plantilla) // 1024, "KB")


if __name__ == "__main__":
    construir()
