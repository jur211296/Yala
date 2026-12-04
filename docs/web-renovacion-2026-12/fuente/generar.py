#!/usr/bin/env python3
"""Genera `../index.html`: la página de propuestas para renovar yala-app.pe.

Una sola fuente para el repo y para el artifact. Uso: `python3 generar.py` desde esta carpeta.
Las maquetas viven en `contenido_a.py` y `contenido_b.py`; las piezas compartidas, en `piezas.py`.
"""
import html
import json
import pathlib

from contenido_a import SECCIONES_A
from contenido_b import SECCIONES_B
from piezas import lista

AQUI = pathlib.Path(__file__).parent
SECCIONES = SECCIONES_A + SECCIONES_B
TITULO = "Renovar yala-app.pe"

AUDITORIA = [
    ("Cuenta bien", [
        "«Ya la hiciste.» y una demo que se puede tocar en la primera pantalla.",
        "«A fin de mes, un número»: la salud financiera sobre 100.",
        "El ejemplo de deudas simplificadas entre Ana, Beto y Camila.",
        "Privacidad en frases cortas, sin letra pequeña.",
        "La invitación ya distingue a una persona de un grupo.",
        "Contraste AA en los dos temas de la portada.",
    ]),
    ("Sobra", [
        "Tres cifras sacadas de una captura de ejemplo, con su aclaración.",
        "«Por qué existe Yala» como bloque entero.",
        "Dos listas de dudas distintas: seis en la portada y nueve en la ayuda.",
        "Textos de versiones anteriores que ya no se pintan: problema, diferencias, galería y diez funciones, en cada idioma.",
    ]),
    ("Falta", [
        "La Bandeja, el correo del banco y los avisos de Apple Pay.",
        "Tu IA: conectar Claude, ChatGPT o Grok, gratis.",
        "Compartido con una persona y dividir una boleta sin crear grupo.",
        "«Solo gastos», importar sin duplicar, widgets y Siri.",
        "Decir que todo Compartido es gratis.",
        "Yala en el navegador, que llega con la 2.4.",
    ]),
    ("Promete de más o está roto", [
        "«Reportes avanzados» en Pro: en la portada y en dos textos de la ayuda. La app no los tiene.",
        "«Funciones nuevas antes que nadie», en la portada.",
        "«Respuesta rápida» y «Soporte personalizado» como insignias de la ayuda.",
        "La demo del hero enseña Yala IA, que es de pago.",
        "La página de ayuda no se lee en tema claro: texto oscuro sobre tarjetas oscuras.",
        "El menú dice «Grupos»; la app dice «Compartido».",
    ]),
]

LOTES = [
    ("1 · Arreglos que pueden salir ya", "Pequeño",
     "Quitar las promesas de Pro que la app no cumple (portada y ayuda, 11 idiomas), arreglar la ayuda en tema claro, "
     "poner «Compartido» donde dice «Grupos» y dejar al día las frases de privacidad.",
     "Precios C · Ayuda C · Privacidad C. Puede ir como arreglo sobre la rama publicada: tú decides."),
    ("2 · La portada, primera mitad", "Mediano a grande",
     "El orden nuevo, el hero, el bloque de la Bandeja, Compartido y el menú. Van juntos porque comparten orden, "
     "anclas y capturas nuevas del simulador (Bandeja y Compartido, en español e inglés).",
     "Hilo A · Hero A · Bandeja A · Compartido A · Navegación A"),
    ("3 · La portada, segunda mitad", "Mediano",
     "El tablero de funciones, las dos puertas de IA, los planes con sus ocho funciones, los dos modos de privacidad y el cierre firmado.",
     "Funciones A · IA A · Precios A · Privacidad A · Cierre A"),
    ("4 · Ayuda e invitación", "Mediano",
     "La página de ayuda por temas con una sola lista de dudas, y la invitación con miembros, «es gratis» y QR en escritorio.",
     "Ayuda A · Invitación A"),
    ("5 · Páginas por función", "Mediano a grande",
     "Plantilla con captura y clip, y cinco páginas nuevas en español e inglés.", "Páginas A"),
    ("6 · Para después", "Grande",
     "La boleta viva, los clips de la app en la web y encender la franja de Yala web el día que salga la 2.4.",
     "Compartido B · Ayuda B · Cierre A (encendido)"),
]


def e(t):
    return html.escape(t, quote=True)


def marco(a):
    return f'<div class="fr"><div class="fr-in">{a["html"]}</div></div>'


def alternativa(sec, a):
    rec = '<span class="recb">RECOMENDADA</span>' if a["rec"] else ""
    return (
        f'<article class="alt{" rec" if a["rec"] else ""}" id="{sec["id"]}-{a["l"].lower()}">'
        f'<div class="alt-h"><span class="letra">{a["l"]}</span><b>{a["nombre"]}</b>{rec}</div>'
        f'<div class="mini">{marco(a)}</div>'
        f'<button class="ver" type="button">Ver a tamaño real</button>'
        f'<dl class="meta"><div><dt>Qué cambia</dt><dd>{a["que"]}</dd></div>'
        f'<div><dt>Tamaño</dt><dd>{a["tam"]}</dd></div>'
        f'<div><dt>11 idiomas</dt><dd>{a["idiomas"]}</dd></div></dl></article>')


def selector(sec):
    ops = [(a["l"], f'{a["l"]} · {a["nombre"]}') for a in sec["alts"]] + [("hoy", "Dejar como hoy"), ("despues", "Después")]
    radios = "".join(
        f'<label><input type="radio" name="sel-{sec["id"]}" id="sel-{sec["id"]}-{v}" value="{v}"><span>{e(t)}</span></label>'
        for v, t in ops)
    pend = lista(sec["decide"])
    return (
        f'<form class="sel" data-id="{sec["id"]}"><fieldset><legend>Tu decisión para esta sección</legend>{radios}</fieldset>'
        f'<div class="pend"><b>También te toca decidir:</b>{pend}</div>'
        f'<label for="nota-{sec["id"]}" class="est">Nota para quien lo construya (opcional)</label>'
        f'<textarea id="nota-{sec["id"]}" name="nota"></textarea><span class="est" aria-live="polite"></span></form>')


def seccion(i, sec):
    quitar = lista(sec["quitar"])
    return (
        f'<section class="sec" id="{sec["id"]}"><h2><small>Sección {i} de {len(SECCIONES)}</small>{sec["titulo"]}</h2>'
        f'<div class="hoy"><div class="caja"><h3>Hoy · captura real</h3><p class="s">{sec["hoy_nota"]}</p>{sec["hoy"]}</div>'
        f'<div class="caja aqe">'
        f'<div class="mas"><h4><i>+</i>Añadir</h4>{lista(sec["anadir"])}</div>'
        f'<div class="men"><h4><i>−</i>Quitar</h4>{quitar}</div>'
        f'<div class="foc"><h4><i>◎</i>Enfocar</h4><p>{sec["enfocar"]}</p></div></div></div>'
        f'<div class="pas"><span>Desliza para comparar: {" · ".join(a["l"] for a in sec["alts"])}</span>'
        f'<button type="button" class="tema" data-paso="-1" aria-label="Alternativa anterior">‹</button>'
        f'<button type="button" class="tema" data-paso="1" aria-label="Alternativa siguiente">›</button></div>'
        f'<div class="bloque {"impar" if len(sec["alts"]) % 2 else "par"}">'
        f'<div class="alts">{"".join(alternativa(sec, a) for a in sec["alts"])}</div>'
        f'<div class="dec"><p class="reco"><b>Recomendación.</b> {sec["reco"]}</p>{selector(sec)}</div></div></section>')


def pagina():
    css = (AQUI / "estilos.css").read_text()
    js = (AQUI / "pagina.js").read_text()
    n_alt = sum(len(s["alts"]) for s in SECCIONES)
    indice = "".join(f'<a href="#{s["id"]}">{s["titulo"].split(":")[0].split(" (")[0]}</a>' for s in SECCIONES)
    audit = "".join(f"<div><h3>{t}</h3>{lista(xs)}</div>" for t, xs in AUDITORIA)
    lotes = "".join(f"<tr><td>{a}</td><td>{b}</td><td>{c}</td><td>{d}</td></tr>" for a, b, c, d in LOTES)
    resumen = "".join(
        f'<tr><td>{s["titulo"].split(":")[0].split(" (")[0]}</td>'
        f'<td>{next(a["l"] + " · " + a["nombre"] for a in s["alts"] if a["rec"])}</td>'
        f'<td data-res="{s["id"]}">Sin elegir</td></tr>' for s in SECCIONES)
    datos = json.dumps({s["id"]: {a["l"]: a["nombre"] for a in s["alts"]} for s in SECCIONES}, ensure_ascii=False).replace("<", "\\u003c")
    return f"""<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{TITULO}</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Bricolage+Grotesque:opsz,wght@12..96,800&family=Inter:wght@400;600;700&display=swap">
<style>
{css}</style>
</head>
<body>
<header class="top"><div class="wrap">
<span class="k">Propuestas por sección · 4 de diciembre de 2026</span>
<h1 class="d">Renovar yala-app.pe: <span class="pink">lo nuevo arriba.</span></h1>
<p>La web cuenta la Yala de septiembre: anotar a mano y una función de pago. La app de hoy hace que el gasto llegue solo
a una Bandeja, deja compartir gratis con quien sea y se conecta a la IA que ya usas. Aquí está cada sección de la web con
su captura de hoy y dos o tres alternativas para elegir. Nada de esto está construido: son maquetas.</p>
<div class="cifras">
<div class="cifra"><b>{len(SECCIONES)}</b><span>secciones con propuesta</span></div>
<div class="cifra"><b>{n_alt}</b><span>alternativas en maqueta</span></div>
<div class="cifra"><b>3</b><span>sitios donde la web promete «reportes avanzados»</span></div>
<div class="cifra"><b>0</b><span>veces que la portada nombra la Bandeja o Tu IA</span></div>
</div></div></header>
<div class="barra"><div class="wrap"><nav class="indice" aria-label="Secciones"><a href="#auditoria">Auditoría</a>{indice}<a href="#orden">Orden</a><a href="#decisiones">Decisiones</a></nav>
<button class="tema" type="button" id="tema" aria-label="Cambiar entre tema claro y oscuro">Tema</button></div></div>
<main class="wrap">
<section class="sec" id="auditoria"><h2><small>Antes de proponer</small>Qué dice hoy la web</h2>
<div class="audit" style="margin-top:18px">{audit}</div>
<p class="s" style="margin-top:12px">Medido el 4 de diciembre sobre la rama 2.3.1, que lleva la misma web que producción. Las capturas son de la
web levantada en local, en escritorio y teléfono, oscuro y claro: usa el botón «Tema» para cambiar todas a la vez.</p></section>
{"".join(seccion(i + 1, s) for i, s in enumerate(SECCIONES))}
<section class="sec" id="orden"><h2><small>Para construir</small>Orden sugerido y tamaño</h2>
<div class="tw" style="margin-top:18px"><table class="pl"><thead><tr><th>Lote</th><th>Tamaño</th><th>Qué entra</th><th>Alternativas</th></tr></thead>
<tbody>{lotes}</tbody></table></div>
<p class="s" style="margin-top:12px">Pequeño es una sesión; mediano, dos o tres; grande, una semana de sesiones. Cada lote cierra con sus textos
en los 11 idiomas de la web. Sin fechas: el orden es lo que importa. Los lotes 2 y 3 necesitan capturas nuevas del simulador.</p></section>
<section class="sec" id="decisiones"><h2><small>Lo que decides tú</small>Tus elecciones, sección por sección</h2>
<div class="tw" style="margin-top:18px"><table class="pl"><thead><tr><th>Sección</th><th>Recomendada</th><th>Tu elección</th></tr></thead>
<tbody>{resumen}</tbody></table></div>
<p class="s" id="estado-db" style="margin-top:12px">Tu elección se guarda en este navegador.</p></section>
</main>
<footer class="pie"><div class="wrap">Solo se afirma de la app lo comprobado en el código de la 2.3.1. Lo que el plan pone en la 2.3.1 o la 2.4 va
rotulado «en camino». Las pantallas de la Bandeja son maquetas con piezas de la app: al construir van capturas reales del simulador.
No cambió ninguna línea de la web.</div></footer>
<dialog id="dlg" aria-label="Maqueta a tamaño real"><div class="dlg-h"><b id="dlg-t"></b><button class="tema" type="button" id="dlg-x">Cerrar</button></div><div class="dlg-b" id="dlg-b"></div></dialog>
<script type="application/json" id="alts">{datos}</script>
<script>
{js}</script>
</body>
</html>
"""


if __name__ == "__main__":
    destino = AQUI.parent / "index.html"
    destino.write_text(pagina())
    print(f"{destino} · {destino.stat().st_size // 1024} KB · {len(SECCIONES)} secciones · {sum(len(s['alts']) for s in SECCIONES)} alternativas")
