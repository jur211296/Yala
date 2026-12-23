#!/usr/bin/env python3
"""
Páginas DENSAS (64-90 movimientos) de estados de cuenta FICTICIOS, para elegir el modelo de `statement.read` (YAL-708).

`make_statements.py` se queda en 40 filas por página; las que fallaban al conciliar pasan de 60. Aquí cada página es un PDF
A4 con texto vectorial y sale en las dos formas en que la app la manda:

- `<id>.txt`: el texto digital, con el MISMO código de la app (`PDFPageImport.columnText`, que parte de `PDFPage.string` y
  devuelve cada valor a su columna). Se extrae del Swift del repo, no se copia.
- `<id>.jpg`: la página escaneada, o sea pintada a 2x, reducida a 1536 px de lado mayor y en JPEG al 80 %, sin texto.

Dos cuentas (cargos, abonos y saldo en columnas) y dos tarjetas (S/ y US$ en columnas, consumos en positivo, pagos y
devoluciones con «-»). Las trampas: saldo corrido, saldo anterior y final, subtotales por tarjeta, totales, deuda y pago
mínimo, fechas sin año, y un cobro repetido de verdad (mismo día, comercio e importe). Banco, titular, comercios, importes y
fechas son inventados. La verdad sale de los mismos datos que pintan la página, y el script comprueba que el texto la trae.

Uso (macOS con Xcode; Chrome o el Chromium de Playwright):  python3 gateway/bench/fixtures/make_dense_statements.py
"""
import glob
import json
import os
import random
import re
import subprocess
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.normpath(os.path.join(HERE, "..", "cases", "conciliacion-pdf"))
SWIFT_APP = os.path.join(REPO, "Yala/App/Logic/PDFPageImport.swift")
TODAY = "2026-12-22"
MESES = "ENE FEB MAR ABR MAY JUN JUL AGO SET OCT NOV DIC".split()

COMERCIOS = [
    "SUPERMERCADO EL TRIGAL", "GRIFO RUTA SUR", "FARMACIA BUENAVIDA", "RESTAURANTE LA HIGUERA", "PANADERIA DON LINO",
    "CINE LUMBRE", "LIBRERIA EL ATICO", "TAXI YA VAMOS", "MERCADO LAS FLORES", "FERRETERIA TORNILLO", "CAFE NUBE ALTA",
    "VETERINARIA HUELLITAS", "GIMNASIO PULSO", "POLLERIA EL CARBON", "BODEGA ROSITA", "ZAPATERIA ANDARIEGA",
    "OPTICA CLARIDAD", "LAVANDERIA ESPUMA", "HELADERIA COPO", "JUGUETERIA TROMPO",
]
SERVICIOS = ["LUZ VALLE CLARO", "AGUA DEL VALLE", "INTERNET VELOZNET", "TELEFONIA ANDARIA", "SEGURO PROTEGE MAS"]
EN_DOLARES = ["STREAMING PLUSVISTA", "NUBE ARCHIVO", "TIENDA ONLINE LEJANA", "MUSICA ONDA", "HOTEL PUERTO GRIS"]


def m(v):
    return f"{v:,.2f}"


def fecha(iso):
    return f"{iso[8:10]}{MESES[int(iso[5:7]) - 1]}"


def dias(rnd, n, inicio, fin):
    from datetime import date, timedelta
    a, b = date.fromisoformat(inicio), date.fromisoformat(fin)
    return sorted((a + timedelta(days=rnd.randint(0, (b - a).days))).isoformat() for _ in range(n))


def cuenta(n, semilla):
    rnd = random.Random(semilla)
    filas = []
    for i, d in enumerate(dias(rnd, n, "2026-11-01", "2026-11-30")):
        t = rnd.random()
        if i == n // 3:
            desc, v = "ABONO HABERES TALLERES EJEMPLO SAC", 6240.00
        elif t < 0.62:
            desc, v = f"COMPRA {rnd.choice(COMERCIOS)}", -round(rnd.uniform(5, 240), 2)
        elif t < 0.72:
            desc, v = f"PAGO SERV {rnd.choice(SERVICIOS)}", -round(rnd.uniform(35, 210), 2)
        elif t < 0.82:
            desc, v = f"TRANSF A {rnd.choice(['P. INVENTADO', 'C. FICTICIA', 'R. EJEMPLO'])}", -round(rnd.uniform(20, 400), 2)
        elif t < 0.94:
            desc, v = f"TRANSF DE {rnd.choice(['L. SUPUESTA', 'M. IMAGINARIO', 'T. PRUEBA'])}", round(rnd.uniform(20, 480), 2)
        else:
            desc, v = "ITF", -round(rnd.uniform(0.05, 0.4), 2)
        filas.append({"date": d, "desc": desc, "amount": v, "currency": "PEN"})
    filas[n // 2 + 1] = dict(filas[n // 2])  # el mismo cobro, dos veces de verdad
    saldo = 5830.45
    trs = [(["", "SALDO ANTERIOR", "", "", m(saldo)], True)]
    for f in filas:
        saldo = round(saldo + f["amount"], 2)
        c, a = (m(-f["amount"]), "") if f["amount"] < 0 else ("", m(f["amount"]))
        trs.append(([fecha(f["date"]), f["desc"], c, a, m(saldo)], False))
    trs += [(["", "TOTAL CARGOS Y ABONOS", m(-sum(f["amount"] for f in filas if f["amount"] < 0)),
              m(sum(f["amount"] for f in filas if f["amount"] > 0)), ""], True),
            (["", "SALDO AL 30/11/2026", "", "", m(saldo)], True)]
    return dict(filas=filas, trs=trs, cols=["Fecha", "Descripción", "Cargos S/", "Abonos S/", "Saldo S/"],
                izq=["ESTADO DE CUENTA - AHORROS SOLES", "Titular: NORA EJEMPLO FICTICIA", "Cuenta: 000-0000000-0-00"],
                der=["Periodo: 01/11/2026 al 30/11/2026", "Moneda: SOLES (S/)"], pie="")


def tarjeta(n, semilla):
    rnd = random.Random(semilla)
    filas = []
    for i, d in enumerate(dias(rnd, n, "2026-10-11", "2026-11-10")):
        t = rnd.random()
        ccy = "PEN"
        if i == n // 4:
            desc, v = "PAGO RECIBIDO GRACIAS", 1850.00
        elif t < 0.76:
            desc, v = rnd.choice(COMERCIOS), -round(rnd.uniform(6, 320), 2)
        elif t < 0.88:
            desc, v, ccy = rnd.choice(EN_DOLARES), -round(rnd.uniform(3, 140), 2), "USD"
        elif t < 0.95:
            desc, v = f"{rnd.choice(COMERCIOS)} CUOTA 0{rnd.randint(1, 5)}/06", -round(rnd.uniform(30, 180), 2)
        else:
            desc, v = f"DEVOLUCION {rnd.choice(COMERCIOS)}", round(rnd.uniform(15, 120), 2)
        filas.append({"date": d, "desc": desc, "amount": v, "currency": ccy})
    corte = int(n * 0.65)  # titular y adicional, cada una por fecha y con su subtotal
    filas[corte // 2 + 3] = dict(filas[corte // 2 + 2])
    grupos = [filas[:corte], sorted(filas[corte:], key=lambda f: f["date"])]
    previo = {"PEN": 2140.30, "USD": 38.90}
    tot = dict(previo)
    trs = [(["", "SALDO ANTERIOR", m(previo["PEN"]), m(previo["USD"])], True)]
    for nombre, grupo in zip(["TARJETA TITULAR **** 0001", "TARJETA ADICIONAL **** 0002"], grupos):
        trs.append((["", nombre, "", ""], True))
        sub = {"PEN": 0.0, "USD": 0.0}
        for f in grupo:
            sub[f["currency"]] -= f["amount"]
            celdas = [m(-f["amount"]), ""] if f["currency"] == "PEN" else ["", m(-f["amount"])]
            trs.append(([fecha(f["date"]), f["desc"], *celdas], False))
        trs.append((["", "SUBTOTAL " + nombre, m(sub["PEN"]), m(sub["USD"])], True))
        for k in tot:
            tot[k] += sub[k]
    trs += [(["", "DEUDA TOTAL", m(tot["PEN"]), m(tot["USD"])], True),
            (["", "PAGO MINIMO DEL MES", m(tot["PEN"] * 0.05), m(tot["USD"] * 0.05)], True)]
    return dict(filas=filas, trs=trs, cols=["Fecha", "Descripción", "Importe S/", "Importe US$"],
                izq=["ESTADO DE CUENTA - TARJETA DE CREDITO", "Titular: NORA EJEMPLO FICTICIA", "Tarjeta: **** **** **** 0001"],
                der=["Periodo: 11/10/2026 al 10/11/2026", "Vencimiento: 05/12/2026"],
                pie="Los consumos van en positivo; los pagos y devoluciones, con signo negativo.")


def html(p):
    n = len(p["trs"])
    alto = 700 / (n + 1)  # la tabla siempre llena la hoja: más filas, letra más chica
    letra = min(8.5, alto * 0.76)
    al = ["left", "left"] + ["right"] * (len(p["cols"]) - 2)
    fila = lambda cs, tag, st: "<tr>" + "".join(f"<{tag} style='text-align:{a};{st}'>{c}</{tag}>" for c, a in zip(cs, al)) + "</tr>"
    cuerpo = "".join(fila(cs, "td", "font-weight:700;background:#eef2f6" if fuerte else "") for cs, fuerte in p["trs"])
    div = lambda ls: "".join(f"<div>{l}</div>" for l in ls)
    return f"""<!doctype html><meta charset=utf-8><style>
@page{{size:595pt 842pt;margin:0}}*{{box-sizing:border-box;margin:0;padding:0}}
body{{font-family:Helvetica,Arial,sans-serif;color:#1a1a1a;padding:26pt 32pt;width:595pt;font-size:8pt}}
.c{{display:flex;justify-content:space-between;border-bottom:1.5pt solid #1f3a5f;padding-bottom:5pt;margin-bottom:5pt}}
table{{width:100%;border-collapse:collapse;font-size:{letra:.2f}pt;line-height:1}}
td,th{{height:{alto:.2f}pt;padding:0 3pt;white-space:nowrap;border-bottom:.3pt solid #dfe3e8}}</style>
<div class=c><div><b style="font-size:12pt;color:#1f3a5f">BANCO DE PRUEBA INVENTADO</b>{div(p['izq'])}</div>
<div style="text-align:right">{div(p['der'])}<div>Página 1 de 1</div></div></div>
<table>{fila(p['cols'], 'th', '')}{cuerpo}</table><div style="font-size:6.5pt;margin-top:4pt">{p['pie']} Documento ficticio.</div>"""


def navegador():
    c = ["/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"] + sorted(glob.glob(os.path.expanduser(
        "~/Library/Caches/ms-playwright/chromium_headless_shell-*/*/*headless*shell*")), reverse=True)
    return next(p for p in c if os.path.isfile(p) and os.access(p, os.X_OK))


SWIFT = """
import AppKit
import PDFKit
enum App {
%s
}
func reducir(_ cg: CGImage, _ w: Int, _ h: Int) -> CGImage {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.interpolationQuality = .high
    c.setFillColor(.white); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
    c.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    return c.makeImage()!
}
for base in CommandLine.arguments.dropFirst() {
    let doc = PDFDocument(url: URL(fileURLWithPath: base + ".pdf"))!
    precondition(doc.pageCount == 1, "\\(base): \\(doc.pageCount) páginas")
    let page = doc.page(at: 0)!
    let text = App.columnText(of: page)!
    precondition(App.isUsableStatementText(text), "la app la mandaría como imagen")
    try! text.write(toFile: base + ".txt", atomically: true, encoding: .utf8)
    let box = page.bounds(for: .mediaBox).size
    let grande = page.thumbnail(of: CGSize(width: (box.width * 2).rounded(.down), height: (box.height * 2).rounded(.down)), for: .mediaBox)
    let cg = grande.cgImage(forProposedRect: nil, context: nil, hints: nil)!
    let a = reducir(cg, Int(box.width * 2), Int(box.height * 2))
    let k = 1536.0 / Double(max(a.width, a.height))
    let b = reducir(a, Int((Double(a.width) * k).rounded()), Int((Double(a.height) * k).rounded()))
    let rep = NSBitmapImageRep(cgImage: b)
    try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.8])!.write(to: URL(fileURLWithPath: base + ".jpg"))
}
"""


def codigo_de_la_app():
    """`columnText`, `isUsableStatementText` y sus patrones, tal como están en la app."""
    src = open(SWIFT_APP, encoding="utf-8").read()
    a, b = src.find("static func columnText("), src.find("// MARK: - La moneda de un mismo documento")
    if a < 0:
        raise SystemExit(f"{SWIFT_APP} no tiene `columnText`: hace falta la lectura por texto de YAL-707.")
    return src[a:b]


def main():
    os.makedirs(OUT, exist_ok=True)
    paginas = {"cuenta-64": cuenta(64, 6401), "cuenta-88": cuenta(88, 8802),
               "tarjeta-66": tarjeta(66, 6603), "tarjeta-90": tarjeta(90, 9004)}
    with tempfile.TemporaryDirectory() as tmp:
        for pid, p in paginas.items():
            h = os.path.join(tmp, f"{pid}.html")
            open(h, "w", encoding="utf-8").write(html(p))
            subprocess.run([navegador(), "--headless", "--disable-gpu", "--no-pdf-header-footer",
                            f"--print-to-pdf={OUT}/{pid}.pdf", f"file://{h}"], check=True, capture_output=True)
        sw = os.path.join(tmp, "main.swift")
        open(sw, "w", encoding="utf-8").write(SWIFT % codigo_de_la_app())
        subprocess.run(["swiftc", "-O", "-enable-bare-slash-regex", "-o", f"{tmp}/pintar", sw], check=True)
        subprocess.run([f"{tmp}/pintar", *[f"{OUT}/{pid}" for pid in paginas]], check=True)
    casos = []
    for pid, p in paginas.items():
        texto = open(f"{OUT}/{pid}.txt", encoding="utf-8").read()
        lineas = [re.sub(r"\s+", " ", l).strip() for l in texto.split("\n")]
        for f in p["filas"]:
            quiere = f"{fecha(f['date'])} {f['desc']} {m(abs(f['amount']) if pid.startswith('cuenta') else -f['amount'])}"
            assert any(l.startswith(quiere) for l in lineas), f"{pid}: el texto no trae «{quiere}»"
        casos.append({"id": pid, "kind": pid.split("-")[0], "today": TODAY, "currencyContext": {"main": "PEN", "accounts": []},
                      "rows": len(p["filas"]),
                      # Lo impreso que NO es un movimiento: si sale uno de estos importes, es un saldo o un total colado.
                      "notMovements": [c for cs, fuerte in p["trs"] if fuerte for c in cs[2:] if c],
                      "transactions": [{"amount": f["amount"], "date": f["date"], "currency": f["currency"], "merchant": f["desc"]} for f in p["filas"]]})
    with open(f"{OUT}/casos.json", "w", encoding="utf-8") as f:
        json.dump({"source": "sintéticas (fixtures/make_dense_statements.py)", "cases": casos}, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print(", ".join(f"{c['id']}={c['rows']}" for c in casos))


if __name__ == "__main__":
    main()
