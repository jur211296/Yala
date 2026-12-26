#!/usr/bin/env python3
"""Genera el PDF de cada guía (A4, tema claro, una captura por paso) en Web/public/guias/<guía>-es.pdf.

    python3 docs/web-renovacion-2026-12/video-fuente/guias/pdf.py [--sin-capturas] [guía …]

Los pasos salen de Web/src/content/guides.ts (la misma fuente que la página), así el PDF y la web no divergen.
Las capturas: <esta carpeta>/<source de la guía>/light/paso<n>-*.jpg (tema claro, 720 px de ancho). Si falta la de un paso, ese
paso sale solo con texto; `--sin-capturas` los deja todos así (Avisos de apps y Apple Pay: sus capturas son de la app
2.3). Imprime con Chrome sin cabeza; no usa el Chrome de nadie (perfil propio en /tmp).
"""
import base64, html, json, pathlib, subprocess, sys, tempfile

AQUI = pathlib.Path(__file__).resolve().parent
REPO = AQUI.parents[3]
SALIDA = REPO / "Web/public/guias"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

def guias():
    js = "import('./Web/src/content/guides.ts').then(m => console.log(JSON.stringify(m.guides)))"
    out = subprocess.run(["node", "--experimental-strip-types", "--no-warnings", "-e", js], cwd=REPO, capture_output=True, text=True, check=True)
    return json.loads(out.stdout)

def data_uri(p: pathlib.Path) -> str:
    return "data:image/jpeg;base64," + base64.b64encode(p.read_bytes()).decode()

LOGO = REPO / "Web/public/images/logo-light.png"

CSS = """
@page { size: A4; margin: 16mm 16mm 18mm; }
* { box-sizing: border-box; }
body { margin: 0; font-family: -apple-system, "SF Pro Text", "Helvetica Neue", Arial, sans-serif; color: #0F172A; font-size: 10.5pt; line-height: 1.45; }
@font-face { font-family: "Bricolage Grotesque"; font-weight: 800; src: url(FONT) format("woff2"); }
header { display: flex; justify-content: space-between; align-items: center; border-bottom: 1px solid #D9DDE5; padding-bottom: 5mm; }
header img { height: 9mm; }
header span { font-size: 9pt; color: #4B5768; }
h1 { font-family: "Bricolage Grotesque", sans-serif; font-weight: 800; font-size: 28pt; letter-spacing: -0.03em; line-height: 1; margin: 6mm 0 2.5mm; }
.lede { font-size: 12.5pt; color: #334155; max-width: 150mm; margin: 0 0 2mm; }
.meta { font-size: 9pt; color: #4B5768; margin: 0 0 6mm; }
ol.pasos { list-style: none; margin: 0; padding: 0; display: grid; grid-template-columns: 1fr 1fr; gap: 0 8mm; }
ol.pasos > li { break-inside: avoid; display: grid; grid-template-columns: 26mm 1fr; gap: 4mm; padding: 3.5mm 0; border-top: 1px solid #D9DDE5; align-items: start; }
ol.pasos > li.solo { grid-template-columns: 1fr; }
ol.pasos > li img { width: 26mm; border-radius: 3mm; border: 1px solid #D9DDE5; display: block; }
.n { font-family: "Bricolage Grotesque", sans-serif; font-weight: 800; font-size: 16pt; line-height: 1; }
h2 { font-size: 10.5pt; margin: 1.5mm 0 1mm; line-height: 1.25; }
ol.pasos > li p { margin: 0; color: #334155; font-size: 9.5pt; }
.notas { break-inside: avoid; margin-top: 5mm; border-top: 1px solid #0F172A; padding-top: 3mm; }
.notas h3 { font-size: 10.5pt; margin: 0 0 1.5mm; }
.notas ul { margin: 0; padding-left: 4.5mm; color: #334155; font-size: 9.5pt; }
.notas li { margin-bottom: 1mm; }
footer { margin-top: 6mm; font-size: 8.5pt; color: #4B5768; display: flex; justify-content: space-between; }
"""

def pagina(g, con_capturas=True) -> str:
    font = "data:font/woff2;base64," + base64.b64encode((REPO / "Web/public/fonts/bricolage-800-latin.woff2").read_bytes()).decode()
    pasos = []
    for i, paso in enumerate(g["steps"], 1):
        hallados = sorted((AQUI / g["source"] / "light").glob(f"paso{i}-*.jpg")) if con_capturas else []
        figura = f'<img src="{data_uri(hallados[0])}" alt="">' if hallados else ""
        pasos.append(
            f'<li class="{"" if figura else "solo"}">{figura}<div><div class="n">{i}</div>'
            f'<h2>{html.escape(paso["title"])}</h2><p>{html.escape(paso["text"])}</p></div></li>')
    notas = "".join(f"<li>{html.escape(n)}</li>" for n in g["notes"])
    return f"""<!doctype html><html lang="es"><head><meta charset="utf-8"><title>{html.escape(g['title'])} · Guía de Yala</title>
<style>{CSS.replace('FONT', font)}</style></head><body>
<header><img src="data:image/png;base64,{base64.b64encode(LOGO.read_bytes()).decode()}" alt="Yala"><span>Guía paso a paso · yala-app.pe/guias</span></header>
<h1>{html.escape(g['title'])}</h1>
<p class="lede">{html.escape(g['lede'])}</p>
<p class="meta">{html.escape(g['length'])} · {html.escape(g['plan'])}</p>
<ol class="pasos">{''.join(pasos)}</ol>
<div class="notas"><h3>Lo que conviene saber</h3><ul>{notas}</ul></div>
<footer><span>Yala · finanzas personales para iPhone</span><span>¿Dudas? admin@yala-app.pe</span></footer>
</body></html>"""

def main():
    con_capturas = "--sin-capturas" not in sys.argv
    quiero = set(sys.argv[1:]) - {"--sin-capturas"}
    SALIDA.mkdir(parents=True, exist_ok=True)
    for g in guias():
        if quiero and g["slug"] not in quiero:
            continue
        with tempfile.TemporaryDirectory() as tmp:
            src = pathlib.Path(tmp) / "guia.html"
            src.write_text(pagina(g, con_capturas), encoding="utf-8")
            pdf = SALIDA / f"{g['slug']}-es.pdf"
            subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--no-pdf-header-footer", f"--user-data-dir={tmp}/perfil",
                            f"--print-to-pdf={pdf}", src.as_uri()], check=True, capture_output=True)
            print(pdf.relative_to(REPO), f"{pdf.stat().st_size // 1024} KB")

if __name__ == "__main__":
    main()
