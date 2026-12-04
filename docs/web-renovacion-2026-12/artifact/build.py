#!/usr/bin/env python3
"""Arma el artifact del rediseño: index.html + una captura por sección, en la carpeta que se le pasa.

    python3 docs/web-renovacion-2026-12/artifact/build.py <carpeta de salida> <URL del preview>

Las capturas (s-<id>-dark.jpg y s-<id>-light.jpg, 390 px de ancho) las deja antes el guion de capturas en esa
misma carpeta; si falta alguna, la sección sale sin imagen. El contenido está en secciones.py.
El veredicto de cada sección se guarda en la base del artifact (colección `veredictos`): Jürgen marca y anota
desde el celular y la sesión lo lee con db_list.
"""
import html, json, pathlib, sys

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from secciones import SECCIONES  # noqa: E402

out = pathlib.Path(sys.argv[1]); preview = sys.argv[2]
e = html.escape

CSS = """
:root {
  /* Navy de Yala, un índigo para acciones y el rosa de la barra una sola vez. Columna única, capturas de teléfono a la derecha en pantallas anchas. */
  --bg: #F6F6F8; --ink: #0F172A; --ink-2: #334155; --ink-3: #4B5768; --line: #D9DDE5; --surface: #FFFFFF;
  --action: #4F46E5; --pink: #FF0080; --ok: #15803D; --warn: #B45309;
  --display: "Bricolage Grotesque", -apple-system, "Segoe UI", sans-serif;
  --body: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
}
@media (prefers-color-scheme: dark) { :root:not([data-theme="light"]) {
  --bg: #0F172A; --ink: #F8FAFC; --ink-2: #CBD5E1; --ink-3: #94A3B8; --line: #2A3650; --surface: #141E36;
  --action: #6366F1; --ok: #4ADE80; --warn: #FBBF24; color-scheme: dark; } }
:root[data-theme="dark"] {
  --bg: #0F172A; --ink: #F8FAFC; --ink-2: #CBD5E1; --ink-3: #94A3B8; --line: #2A3650; --surface: #141E36;
  --action: #6366F1; --ok: #4ADE80; --warn: #FBBF24; color-scheme: dark; }
* { box-sizing: border-box; }
html { -webkit-text-size-adjust: 100%; }
body { margin: 0; background: var(--bg); color: var(--ink); font-family: var(--body); font-size: 17px; line-height: 1.5; }
.wrap { max-width: 68rem; margin: 0 auto; padding: 0 20px; }
h1, h2, h3 { font-family: var(--display); font-weight: 800; letter-spacing: -0.03em; line-height: 1; text-wrap: balance; margin: 0; }
h1 { font-size: clamp(2.75rem, 11vw, 5.5rem); }
h1 span { color: var(--pink); }
h2 { font-size: clamp(1.875rem, 6vw, 2.75rem); }
h3 { font-size: 1.375rem; }
p { margin: 0; text-wrap: pretty; }
a { color: var(--action); }
.muted { color: var(--ink-3); font-size: 0.9375rem; }
header.top { padding: 40px 0 28px; display: grid; gap: 18px; }
.lede { font-size: 1.1875rem; color: var(--ink-2); max-width: 40em; }
.btn { display: inline-flex; align-items: center; min-height: 52px; padding: 0 22px; border-radius: 999px; background: #4F46E5; color: #fff; font-weight: 650; text-decoration: none; }
.cta { display: flex; flex-wrap: wrap; gap: 12px 18px; align-items: center; }
.facts { display: grid; grid-template-columns: repeat(2, 1fr); gap: 0 24px; border-top: 1px solid var(--line); margin-top: 8px; }
.facts div { padding: 14px 0; border-bottom: 1px solid var(--line); }
.facts b { display: block; font-family: var(--display); font-weight: 800; font-size: 1.75rem; letter-spacing: -0.03em; line-height: 1.1; }
@media (min-width: 760px) { .facts { grid-template-columns: repeat(4, 1fr); } }
nav.idx { display: flex; flex-wrap: wrap; gap: 6px 14px; padding: 18px 0; border-bottom: 1px solid var(--line); font-size: 0.9375rem; }
nav.idx a { color: var(--ink-2); padding: 6px 0; }
section.blk { padding: 44px 0; border-bottom: 1px solid var(--line); display: grid; gap: 22px; }
.sec { display: grid; gap: 24px; padding: 40px 0; border-bottom: 1px solid var(--line); }
.sec-txt { display: grid; gap: 14px; align-content: start; min-width: 0; }
.num { font-family: var(--display); font-weight: 800; font-size: 0.9375rem; color: var(--ink-3); letter-spacing: 0; }
.elige { font-weight: 650; }
.row { display: grid; gap: 4px; padding-top: 12px; border-top: 1px solid var(--line); }
.row b { font-size: 0.9375rem; }
.row p { color: var(--ink-2); }
.shots { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; align-items: start; min-width: 0; }
.shots figure { margin: 0; }
.shots img { display: block; width: 100%; height: auto; border-radius: 14px; border: 1px solid var(--line); background: var(--surface); }
.shots figcaption { font-size: 0.8125rem; color: var(--ink-3); margin-top: 6px; }
@media (min-width: 900px) { .sec { grid-template-columns: minmax(0, 1fr) minmax(0, 26rem); column-gap: 56px; } }
.vote { display: grid; gap: 10px; padding: 14px; border-radius: 14px; background: var(--surface); border: 1px solid var(--line); }
.vote-q { font-weight: 650; }
.vote-btns { display: flex; flex-wrap: wrap; gap: 8px; }
.vote-btns button { min-height: 44px; padding: 0 16px; border-radius: 999px; border: 1.5px solid var(--ink-3); background: transparent; color: var(--ink); font: inherit; font-weight: 600; cursor: pointer; }
.vote-btns button[aria-pressed="true"] { background: var(--ink); color: var(--bg); border-color: var(--ink); }
.vote textarea { width: 100%; min-height: 72px; padding: 10px 12px; border-radius: 10px; border: 1.5px solid var(--line); background: var(--bg); color: var(--ink); font: inherit; resize: vertical; }
.vote-state { font-size: 0.8125rem; color: var(--ink-3); min-height: 1.2em; }
:focus-visible { outline: 2px solid var(--action); outline-offset: 3px; border-radius: 6px; }
table { width: 100%; border-collapse: collapse; font-size: 0.9375rem; }
th, td { text-align: left; padding: 10px 12px 10px 0; border-bottom: 1px solid var(--line); vertical-align: top; }
th { font-weight: 650; }
.tw { overflow-x: auto; }
ul.plain { margin: 0; padding-left: 1.1em; display: grid; gap: 8px; color: var(--ink-2); }
.ba { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; max-width: 34rem; }
.ba img { width: 100%; border-radius: 14px; border: 1px solid var(--line); display: block; }
footer { padding: 32px 0 56px; color: var(--ink-3); font-size: 0.875rem; }
"""

JS = """
(async () => {
  const state = {};
  const paint = (id) => {
    const box = document.querySelector('[data-vote="' + id + '"]'); if (!box) return;
    const v = state[id] || {};
    box.querySelectorAll('button[data-v]').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.v === v.veredicto)));
    const ta = box.querySelector('textarea'); if (document.activeElement !== ta) ta.value = v.nota || '';
  };
  const say = (id, t) => { const el = document.querySelector('[data-vote="' + id + '"] .vote-state'); if (el) el.textContent = t; };
  let db = null;
  try { db = await window.claude.use('db'); } catch (e) { db = null; }
  if (!db) { document.querySelectorAll('.vote-state').forEach((el) => { el.textContent = 'Para guardar tu comentario, abre esta página con tu sesión de Claude.'; }); }
  // Una escritura a la vez por documento: cada guardado espera al anterior de esa sección.
  const cola = {};
  const save = (id) => {
    if (!db) return;
    say(id, 'Guardando…');
    cola[id] = (cola[id] || Promise.resolve()).then(async () => {
      try { await db.doc('veredictos/' + id).set({ ...state[id], seccion: id, cuando: new Date().toISOString() }); say(id, 'Guardado.'); }
      catch (e) { say(id, 'No se pudo guardar. Inténtalo otra vez.'); }
    });
  };
  if (db) {
    try {
      const snap = await db.collection('veredictos').get();
      const docs = snap.docs || snap || [];
      docs.forEach((d) => { const data = typeof d.data === 'function' ? d.data() : d.data; if (data && d.id) state[d.id] = data; });
    } catch (e) { /* sin datos todavía */ }
  }
  document.querySelectorAll('[data-vote]').forEach((box) => {
    const id = box.dataset.vote; paint(id);
    box.querySelectorAll('button[data-v]').forEach((b) => b.addEventListener('click', () => {
      state[id] = { ...(state[id] || {}), veredicto: b.dataset.v }; paint(id); save(id);
    }));
    const ta = box.querySelector('textarea'); let t;
    ta.addEventListener('input', () => { state[id] = { ...(state[id] || {}), nota: ta.value }; clearTimeout(t); t = setTimeout(() => save(id), 900); });
  });
})();
"""

def shots(s):
    parts = []
    for tema, nombre in (("dark", "Oscuro"), ("light", "Claro")):
        f = out / f"s-{s['id']}-{tema}.jpg"
        if f.exists():
            parts.append(f'<figure><img src="{f.name}" alt="{e(s["titulo"])}, tema {nombre.lower()}, en el preview" loading="lazy"><figcaption>{nombre}</figcaption></figure>')
    return f'<div class="shots">{"".join(parts)}</div>' if parts else ""

def vote(s):
    i = s["id"]
    return f"""<div class="vote" data-vote="{i}">
  <p class="vote-q">{e(s["comenta"])}</p>
  <div class="vote-btns" role="group" aria-label="Tu veredicto sobre {e(s["titulo"])}">
    <button type="button" data-v="bien" aria-pressed="false">Así está bien</button>
    <button type="button" data-v="cambiar" aria-pressed="false">Cambiar</button>
    <button type="button" data-v="despues" aria-pressed="false">Lo veo después</button>
  </div>
  <label class="muted" for="nota-{i}">Tu comentario</label>
  <textarea id="nota-{i}" placeholder="Qué cambiarías"></textarea>
  <p class="vote-state" aria-live="polite"></p>
</div>"""

def seccion(s):
    return f"""<article class="sec" id="{s['id']}">
  <div class="sec-txt">
    <p class="num">Sección {s['n']} de 13</p>
    <h2>{e(s['titulo'])}</h2>
    <p class="elige">Elegiste: {e(s['elige'])}</p>
    <div class="row"><b>Cómo quedó</b><p>{e(s['quedo'])}</p></div>
    <div class="row"><b>Lo que se descartó</b><p>{e(s['descartado'])}</p></div>
    {vote(s)}
  </div>
  {shots(s)}
</article>"""

extra = json.loads((out / "extra.json").read_text()) if (out / "extra.json").exists() else {}
idx = "".join(f'<a href="#{s["id"]}">{e(s["titulo"])}</a>' for s in SECCIONES)
ba = ""
if (out / "antes-hero.jpg").exists() and (out / "s-hero-dark.jpg").exists():
    ba = '<section class="blk" id="antes"><h2>Antes y después</h2><div class="ba"><figure style="margin:0"><img src="antes-hero.jpg" alt="El hero de la web de hoy" loading="lazy"><figcaption class="muted">Hoy en yala-app.pe</figcaption></figure><figure style="margin:0"><img src="s-hero-dark.jpg" alt="El hero del rediseño" loading="lazy"><figcaption class="muted">El rediseño</figcaption></figure></div></section>'

page = f"""<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Rediseño web de Yala</title>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Bricolage+Grotesque:opsz,wght@12..96,800&display=swap">
<style>{CSS}</style>
</head>
<body>
<div class="wrap">
<header class="top">
  <p class="muted">Preview para comentar · 4 de diciembre de 2026 · no está en producción</p>
  <h1>La web nueva de Yala</h1>
  <p class="lede">Construí tus elecciones de las 13 secciones sobre la web real y las dejé en un preview que abre en el celular. Aquí está cada sección con su captura, lo que se descartó y un lugar para tu comentario.</p>
  <div class="cta"><a class="btn" href="{e(preview)}">Abrir el preview</a><span class="muted">Se abre sin iniciar sesión. Cambia el tema y el idioma en el pie.</span></div>
  <div class="facts">
    <div><b>13</b><span class="muted">secciones construidas</span></div>
    <div><b>2</b><span class="muted">idiomas, con interruptor a 6</span></div>
    <div><b>{e(str(extra.get('medios', '—')))}</b><span class="muted">capturas y clips de la app real</span></div>
    <div><b>6</b><span class="muted">guías paso a paso; 2 ya con video</span></div>
  </div>
</header>
<nav class="idx" aria-label="Secciones">{idx}<a href="#idiomas">Idiomas</a><a href="#guias">Tutoriales y guías</a><a href="#pendiente">Pendiente</a></nav>
{"".join(seccion(s) for s in SECCIONES)}
{ba}
<section class="blk" id="idiomas">
  <h2>Idiomas: dos, con interruptor a seis</h2>
  <p class="lede">El preview sale en español e inglés. Los otros nueve conservan su política y sus términos, y su portada y su ayuda redirigen a inglés.</p>
  <div class="tw"><table>
    <thead><tr><th></th><th>Dos idiomas</th><th>Seis idiomas</th></tr></thead>
    <tbody>
      <tr><td>Versiones de cada captura o video</td><td>4</td><td>12</td></tr>
      <tr><td>Peso de los medios</td><td>{e(str(extra.get('peso', '—')))}</td><td>el triple: no cabe en 25 MB</td></tr>
      <tr><td>Textos nuevos que mantener</td><td>unas 400 cadenas × 2</td><td>× 6, con revisión por idioma</td></tr>
      <tr><td>Regrabar tras un cambio de la app</td><td>4 pasadas por pieza</td><td>12 pasadas por pieza</td></tr>
    </tbody>
  </table></div>
  <ul class="plain">
    <li>Tú ya habías dejado en español e inglés las páginas por función y los textos de la ficha de la 2.2.</li>
    <li>Holandés, polaco, japonés y chino entraron a la web el 1 de diciembre: llevaban tres días.</li>
    <li>No encontré cifras de descargas por país en el repo, y App Store Connect pide el número de proveedor para darlas. Si me lo pasas, lo confirmo en minutos.</li>
    <li>No borré ninguna traducción. Pasar a seis es una variable al compilar; a esos cuatro idiomas les faltaría traducir lo nuevo.</li>
  </ul>
  {vote(dict(id="idiomas", titulo="Idiomas", comenta="¿Nos quedamos con español e inglés?"))}
</section>
<section class="blk" id="guias">
  <h2>Tutoriales y guías</h2>
  <p class="lede">De las 12 guías de la app, a la web van las que pasan en parte fuera de Yala o las que deciden una descarga. Las de personalización se quedan en la app.</p>
  <div class="tw"><table>
    <thead><tr><th>Guía</th><th>Estado</th><th>Por qué</th></tr></thead>
    <tbody>
      <tr><td>Dividir una boleta</td><td>Hecha: video de 45 s y PDF</td><td>Es lo que más se reenvía</td></tr>
      <tr><td>La Bandeja: revisar y guardar</td><td>Hecha: video de 35 s y PDF</td><td>Es el centro de la app</td></tr>
      <tr><td>Apple Pay</td><td>Pasos y PDF; falta el video</td><td>Pasa por la app Atajos: se graba en tu iPhone 14</td></tr>
      <tr><td>Aviso del banco</td><td>Pasos y PDF; falta el video</td><td>Igual</td></tr>
      <tr><td>Correo del banco por reenvío</td><td>Pasos y PDF; falta el video</td><td>Se confirma en Gmail</td></tr>
      <tr><td>Conecta tu IA</td><td>Pasos y PDF; falta el video</td><td>Pasa en Claude, ChatGPT o Grok</td></tr>
    </tbody>
  </table></div>
  <p class="muted">Todos los clips y capturas de la web se grabaron hoy con la 2.3.1, en claro y en oscuro, en español y en inglés.</p>
  {vote(dict(id="guias", titulo="Tutoriales y guías", comenta="Pediste una guía de «el anuncio dentro de la app». La entendí como el aviso del banco. ¿Era eso?"))}
</section>
<section class="blk" id="pendiente">
  <h2>Lo que no alcancé y lo que queda en ti</h2>
  <ul class="plain">{"".join(f"<li>{e(x)}</li>" for x in extra.get('pendiente', []))}</ul>
</section>
<footer>Yala · rediseño de la web · rama encargo/2026-12-04-web-rediseno-con-preview. Nada de esto está publicado en yala-app.pe.</footer>
</div>
<script>{JS}</script>
</body>
</html>"""
(out / "index.html").write_text(page, encoding="utf-8")
print("index.html", len(page) // 1024, "KB")
