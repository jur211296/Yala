#!/usr/bin/env python3
"""Ruta por la app en el iPhone 14 (390x844 pt), por coordenadas y con marca de hora.

Uso: ruta.py <tramo> <marcas.json> · ruta.py --lista · ruta.py --limite <tramo>

Sale de la ruta del 5-dic-2026 (docs/rendimiento-2-3-1/verificacion/scripts/ruta.py): mismos gestos y esperas en los
tramos que ya existían, con las coordenadas de la build 2.4. Barra de fábrica (Panel · Compartido · Registros · Más ·
Buscar), app recién lanzada con lanzar.sh y los tramos en el orden de --lista: «registros» deja puesto «Este mes», que
es el período con el que se miden las demás. Cada tramo empieza y termina en el Panel.
Toques por coordenadas: por texto se pide el árbol de accesibilidad y eso ocupa el hilo principal.
«guardar» crea un gasto de prueba en el almacén de pruebas; lo demás solo mira.
"""
import json, subprocess, sys, time

CLI = "/Applications/Device MCP.app/Contents/MacOS/device-mcp-cli"
UDID = "00008110-001A35A6267A401E"
BUNDLE = "com.jurgenschmidt.yala.dev"
MARCAS = []


def cli(*a):
    subprocess.run([CLI, *a, "--device", UDID, "--no-launch"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def marca(e):
    MARCAS.append({"t": time.time(), "evento": e}); print(time.strftime("%H:%M:%S"), e, flush=True)


def tap(x, y, etiqueta=None, espera=0.0):
    if etiqueta: marca(etiqueta)
    cli("tap", "-x", str(x), "-y", str(y)); time.sleep(espera)


def swipe(y1, y2, ms=220, espera=1.5, x=195):
    cli("swipe", "--from", f"{x},{y1}", "--to", f"{x},{y2}", "--duration-ms", str(ms)); time.sleep(espera)


def desplazar(bajar, subir, etiqueta, alto=300, bajo=650, pausa=1.2):
    marca(etiqueta)
    for _ in range(bajar): swipe(bajo, alto, espera=pausa)
    for _ in range(subir): swipe(alto, bajo, espera=pausa)
    marca(etiqueta + ":fin"); time.sleep(1.5)


PANEL = (57, 790); MAS = (265, 790); MAS5 = (325, 790)   # MAS5: Más cuando la barra lleva una pestaña temporal
def panel(): tap(*PANEL, "fin-en-panel", 1)
def mas(etiqueta="mas-entrar", donde=MAS):
    tap(*donde, etiqueta, 2)
    marca("mas-arriba"); swipe(250, 700)                  # Más recuerda su scroll
def mas_abajo(): marca("mas-abajo"); swipe(600, 200, 400); swipe(600, 200, 400)


T = {}
def tramo(n, lim):
    def d(f): T[n] = (f, lim); return f
    return d


@tramo("panel", 20)
def _(): desplazar(4, 4, "panel-desplazar", 250, 680)

@tramo("registros", 30)
def _():
    tap(204, 790, "registros-entrar", 4)
    tap(290, 188, "registros-abrir-periodo", 1.2); tap(249, 330, "registros-este-mes", 3.5)
    tap(290, 188, "registros-abrir-periodo", 1.2); tap(249, 558, "registros-todo-el-tiempo", 3.5)
    tap(290, 188, "registros-abrir-periodo", 1.2); tap(249, 330, "registros-este-mes-2", 3); panel()

@tramo("registros-desplazar", 24)
def _(): tap(204, 790, "registros-otra-vez", 2.5); desplazar(4, 4, "registros-desplazar", 300, 680); panel()

@tramo("pestanas", 26)
def _():
    for i in range(3):
        tap(204, 790, f"pestanas-registros-{i+1}", 2); tap(*PANEL, f"pestanas-panel-{i+1}", 2)

@tramo("resumen", 26)
def _():
    mas(); tap(102, 326, "resumen-entrar", 4); desplazar(2, 2, "resumen-desplazar"); panel()

@tramo("tendencias", 28)
def _():
    mas(); tap(102, 326, "resumen-segunda", 3); tap(168, 179, "tendencias-entrar", 4)
    desplazar(2, 2, "tendencias-desplazar"); panel()

@tramo("distribucion", 30)
def _():
    mas(); tap(102, 326, "resumen-segunda", 3); tap(220, 179, "distribucion-entrar", 4)
    desplazar(2, 2, "distribucion-desplazar"); panel()

@tramo("distribucion-periodo", 30)
def _():
    mas(); tap(102, 430, "distribucion-segunda", 3)
    tap(290, 236, "distribucion-abrir-periodo", 1.2); tap(249, 421, "distribucion-mes-pasado", 4)
    tap(290, 236, "distribucion-abrir-periodo", 1.2); tap(249, 379, "distribucion-este-mes", 4); panel()

@tramo("flujo-de-caja", 30)
def _():
    mas(); mas_abajo(); tap(195, 555, "flujo-de-caja-entrar", 5); desplazar(2, 2, "flujo-de-caja-desplazar"); panel()

@tramo("comparativa", 30)
def _():
    mas(); mas_abajo(); tap(195, 503, "comparativa-entrar", 4); desplazar(2, 2, "comparativa-desplazar"); panel()

@tramo("presupuestos", 26)
def _():
    mas(); tap(195, 531, "presupuestos-entrar", 4); desplazar(1, 1, "presupuestos-desplazar")
    tap(195, 690, "presupuesto-abrir", 2.5); tap(38, 69, "presupuesto-volver", 2); panel()

@tramo("pagos", 26)
def _():
    mas(); tap(195, 583, "pagos-entrar", 4); desplazar(2, 2, "pagos-desplazar"); panel()

@tramo("compartido", 26)
def _():
    tap(132, 790, "compartido-entrar", 3); desplazar(1, 1, "compartido-desplazar")
    tap(195, 620, "grupo-abrir", 2.5); desplazar(1, 1, "grupo-desplazar"); tap(38, 69, "grupo-volver", 2); panel()

@tramo("bandeja", 22)
def _():
    tap(41, 69, "bandeja-abrir", 3); tap(227, 281, "bandeja-avisos", 2); tap(93, 281, "bandeja-pendientes", 2)
    tap(38, 85, "bandeja-cerrar", 2.5)

@tramo("cuentas", 22)
def _():
    tap(356, 69, "ajustes-abrir", 3); tap(150, 514, "cuentas-entrar", 3); tap(38, 85, "cuentas-volver", 2)
    tap(352, 85, "ajustes-cerrar", 2.5)

@tramo("calendario", 26)
def _():
    tap(200, 790, "registros-segunda", 2.5); tap(195, 487, "registro-detalle-abrir", 2.5); tap(45, 430, "registro-detalle-cerrar", 2)
    tap(358, 327, "calendario-entrar", 3); desplazar(1, 1, "calendario-desplazar"); tap(318, 327, "calendario-lista", 2); panel()

@tramo("panel-periodo", 26)
def _():
    tap(290, 132, "panel-abrir-periodo", 1.2); tap(249, 316, "panel-mes-pasado", 4)
    tap(290, 132, "panel-abrir-periodo", 1.2); tap(249, 274, "panel-este-mes", 4)

@tramo("segundo-plano", 22)
def _():
    for i in range(2):
        marca(f"irse-{i+1}"); cli("press", "home"); time.sleep(4)
        marca(f"volver-{i+1}")
        subprocess.run(["xcrun", "devicectl", "device", "process", "launch", "--device", UDID, BUNDLE], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(4)

@tramo("mas-boton", 20)
def _():
    for i in range(3):
        tap(339, 723, f"mas-hoja-abrir-{i+1}", 2); marca(f"mas-hoja-cerrar-{i+1}"); cli("tap", "-x", "195", "-y", "300"); time.sleep(1.5)

def abrir_formulario():
    swipe(680, 250); swipe(680, 250); swipe(680, 250)      # «Últimos registros» a la vista
    tap(339, 723, "guardar-hoja", 1.6); tap(66, 664, "guardar-formulario", 2.2)
    tap(230, 436, "guardar-monto", 0.8); cli("type", "12"); time.sleep(0.6)
    tap(195, 374, "guardar-categoria", 2); tap(239, 685, "guardar-elegir", 1.8)

@tramo("formulario", 26)
def _(): abrir_formulario(); tap(38, 85, "formulario-cerrar", 2)

@tramo("guardar", 16)                                       # el formulario se rellena antes de grabar: ver PREVIA
def _(): tap(278, 509, "guardar-guardar", 3); tap(284, 753, "guardar-vuelo", 4)

PREVIA = {"guardar": abrir_formulario}

@tramo("reposo-corto", 14)
def _(): marca("reposo-panel"); time.sleep(10); marca("reposo-panel:fin")


if __name__ == "__main__":
    if sys.argv[1] == "--lista": print("\n".join(T)); sys.exit()
    if sys.argv[1] == "--limite": print(T[sys.argv[2]][1]); sys.exit()
    if sys.argv[1] == "--previa":
        if sys.argv[2] in PREVIA: tap(*PANEL, None, 1.5); PREVIA[sys.argv[2]]()
        sys.exit()
    if sys.argv[1] not in PREVIA: tap(*PANEL, None, 1.5)
    marca("bloque-" + sys.argv[1]); T[sys.argv[1]][0](); marca("bloque-fin")
    json.dump(MARCAS, open(sys.argv[2], "w"))
