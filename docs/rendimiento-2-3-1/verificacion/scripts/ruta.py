#!/usr/bin/env python3
"""Ruta fija por la app en el iPhone 14 (390x844 pt), por coordenadas y con marca de hora.

Uso: ruta.py <tramo> <fichero-de-marcas> · ruta.py --lista · ruta.py --limite <tramo>
  Los tramos se corren en el orden de --lista: cada uno parte de donde dejó el anterior. Cada tramo dura menos de 30 s
  porque Instruments en «todos los procesos» pierde datos en trazas largas (medido: una de 70 s guardó 28 s y una de
  120 s se colgó al guardar).

Solo mira: toques en pestañas, chips y botones de cerrar, y desplazamientos verticales. Nada que cree, edite o
borre datos. Toques por coordenadas y no por texto: buscar por texto pide el árbol de accesibilidad y mete trabajo en
el hilo principal de la app, que ensucia la medida. Las coordenadas salen del mapa de la build 2.3.1 (1), con la app
recién abierta en el Panel y la barra de siempre (Panel · Compartido · Registros · Más · Buscar). Si la build nueva
mueve algo, compruébalo con `device-mcp-cli elements` antes de medir y ajusta aquí.
"""
import json
import os
import subprocess
import sys
import time

CLI = "/Applications/Device MCP.app/Contents/MacOS/device-mcp-cli"
UDID = "00008110-001A35A6267A401E"
# La app que se mide: TestFlight por defecto; `YALA_BUNDLE=com.jurgenschmidt.yala.dev` para Yala Dev (tirones 2.3.1 · 8).
BUNDLE = os.environ.get("YALA_BUNDLE", "com.jurgenschmidt.yala")
MARCAS = []


def cli(*args):
    subprocess.run([CLI, *args, "--device", UDID, "--no-launch"], check=False,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def marca(etiqueta):
    MARCAS.append({"t": time.time(), "evento": etiqueta})
    print(f"{time.strftime('%H:%M:%S')} {etiqueta}", flush=True)


def tap(x, y, etiqueta=None, espera=0.0):
    if etiqueta:
        marca(etiqueta)
    cli("tap", "-x", str(x), "-y", str(y))
    time.sleep(espera)


def desplazar(n_bajar, n_subir, etiqueta, y_alto=300, y_bajo=650, pausa=1.2):
    """Desplazamientos largos con impulso: n hacia abajo (el contenido sube) y n de vuelta."""
    marca(etiqueta)
    for _ in range(n_bajar):
        cli("swipe", "--from", f"195,{y_bajo}", "--to", f"195,{y_alto}", "--duration-ms", "220")
        time.sleep(pausa)
    for _ in range(n_subir):
        cli("swipe", "--from", f"195,{y_alto}", "--to", f"195,{y_bajo}", "--duration-ms", "220")
        time.sleep(pausa)
    marca(etiqueta + ":fin")
    # Un toque mientras la lista aún se desliza solo la frena: esperar a que pare antes del siguiente toque. Va después
    # de la marca para que la ventana del desplazamiento sea la misma que en el «antes» del 5-dic.
    time.sleep(1.5)


TRAMOS = {}


def tramo(nombre, limite_s):
    def deco(f):
        TRAMOS[nombre] = (f, limite_s)
        return f
    return deco


@tramo("panel", 20)
def _panel():
    desplazar(4, 4, "panel-desplazar", y_alto=250, y_bajo=680)


@tramo("registros", 24)
def _registros():
    tap(204, 790, "registros-entrar", 4)
    tap(290, 189, "registros-abrir-periodo", 1.2)
    tap(213, 499, "registros-todo-el-tiempo", 4)
    tap(290, 189, "registros-abrir-periodo", 1.2)
    tap(249, 330, "registros-este-mes", 4)


@tramo("registros-desplazar", 20)
def _registros_desplazar():
    desplazar(4, 4, "registros-desplazar", y_alto=300, y_bajo=680)
    tap(64, 790, "fin-en-panel", 1)


@tramo("pestanas", 26)
def _pestanas():
    for i in range(3):
        tap(204, 790, f"pestanas-registros-{i + 1}", 2)
        tap(64, 790, f"pestanas-panel-{i + 1}", 2)


@tramo("estadisticas", 24)
def _estadisticas():
    tap(265, 790, "mas-entrar", 2)
    cli("swipe", "--from", "195,250", "--to", "195,750", "--duration-ms", "220")
    time.sleep(1.5)
    tap(102, 396, "estadisticas-resumen", 4)
    desplazar(2, 2, "estadisticas-resumen-desplazar")


@tramo("estadisticas-2", 28)
def _estadisticas_2():
    tap(168, 179, "estadisticas-tendencias", 4)
    desplazar(2, 2, "estadisticas-tendencias-desplazar")
    tap(220, 179, "estadisticas-distribucion", 4)
    desplazar(2, 2, "estadisticas-distribucion-desplazar")


@tramo("flujo-de-caja", 24)
def _flujo():
    tap(327, 790, "mas-volver-1", 2)
    cli("swipe", "--from", "195,600", "--to", "195,200", "--no-momentum")
    time.sleep(1.5)
    tap(287, 503, "flujo-de-caja-entrar", 5)
    desplazar(2, 2, "flujo-de-caja-desplazar")


@tramo("comparativa", 18)
def _comparativa():
    tap(91, 179, "comparativa-entrar", 4)
    desplazar(2, 2, "comparativa-desplazar")


@tramo("planificacion", 28)
def _planificacion():
    tap(325, 790, "mas-volver-2", 2)
    tap(102, 324, "presupuestos-entrar", 4)
    desplazar(1, 1, "presupuestos-desplazar")
    tap(273, 178, "pagos-planificados-entrar", 4)
    desplazar(2, 2, "pagos-planificados-desplazar")
    tap(62, 790, "fin-en-panel", 1)


@tramo("compartido", 20)
def _compartido():
    tap(132, 790, "compartido-entrar", 4)
    desplazar(2, 2, "compartido-desplazar")
    tap(64, 790, "fin-en-panel", 1)


@tramo("bandeja", 20)
def _bandeja():
    tap(41, 69, "bandeja-abrir", 4)
    # En una hoja, desplazar hacia arriba al llegar al tope la arrastra y la cierra (medido en el vídeo del 5-dic): solo
    # hacia abajo, y se cierra con su botón.
    desplazar(3, 0, "bandeja-desplazar", y_alto=420, y_bajo=700)
    tap(38, 85, "bandeja-cerrar", 1.5)


@tramo("ajustes", 20)
def _ajustes():
    tap(354, 69, "ajustes-abrir", 4)
    desplazar(3, 0, "ajustes-desplazar")
    tap(352, 85, "ajustes-cerrar", 1.5)


@tramo("segundo-plano", 24)
def _segundo_plano():
    marca("segundo-plano")
    cli("gesture", "go_home")
    time.sleep(10)
    marca("volver")
    cli("apps", "launch", BUNDLE)
    time.sleep(6)
    marca("fin")


def main():
    if sys.argv[1] == "--limite":
        print(TRAMOS[sys.argv[2]][1])
        return
    if sys.argv[1] == "--lista":
        print(" ".join(TRAMOS))
        return
    nombre, salida = sys.argv[1], sys.argv[2]
    marca(f"bloque-{nombre}")
    TRAMOS[nombre][0]()
    with open(salida, "w") as f:
        json.dump(MARCAS, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
