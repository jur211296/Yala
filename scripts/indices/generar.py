#!/usr/bin/env python3
"""Los índices generados de Yala, en un solo punto: tickets, cobertura de QA y memoria.

Desde el 2026-12-04 ningún PR edita un índice compartido: se generan desde sus fuentes.

    índice        fuente                                   archivo                          en git
    tickets       tickets/<estado>/<id>.md                 docs/TICKETS-INDEX.md            ignorado
    cobertura     qa/coverage/<area>.json + _meta.json     (ninguno: se carga en memoria)   —
    memoria       .claude/agent-memory/frank/*.md          MEMORY.md + indice_*.md          commiteado

Lo llama `~/.claude/scripts/indices_al_dia.py` (al abrir sesión, en `/gate`, tras pull/merge/checkout/rebase y
por el temporizador de launchd), y también se usa a mano:

    python3 scripts/indices/generar.py escribir [--solo-ignorados]   # regenera lo que cambió
    python3 scripts/indices/generar.py verificar [--arbol]           # 1 + «ÍNDICES VIEJOS: …» si algo no cuadra
    python3 scripts/indices/generar.py huella [--ref R] [--json]     # lo que SALE de las fuentes (del disco o de R)
    python3 scripts/indices/generar.py huella-disco [--json]         # lo que HAY escrito (lo que lee una sesión)

`--solo-ignorados` es el modo del temporizador y de los hooks de git: solo escribe archivos ignorados y
generados (hoy, `docs/TICKETS-INDEX.md`). El índice de memoria está commiteado y solo lo reescribe `/gate`
o quien llame a `escribir` sin esa opción, porque además pasa a las notas las líneas puestas a mano.

Banco: bash scripts/indices/indices_test.sh
"""
import argparse
import importlib.util
import json
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ_SCRIPT = os.path.dirname(os.path.dirname(AQUI))


def _modulo(nombre, ruta):
    spec = importlib.util.spec_from_file_location(nombre, ruta)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


TICKETS = _modulo("indice_tickets", os.path.join(RAIZ_SCRIPT, "scripts", "indice_tickets.py"))
MEMORIA = _modulo("indice_memoria", os.path.join(RAIZ_SCRIPT, "scripts", "indice_memoria.py"))
COBERTURA = _modulo("cobertura", os.path.join(RAIZ_SCRIPT, "qa", "cobertura.py"))
AGENTE = "frank"


def carpeta_memoria(repo):
    return os.path.join(repo, ".claude", "agent-memory", AGENTE)


REL_MEM = f".claude/agent-memory/{AGENTE}"


def _lector_memoria(repo, arbol):
    """La memoria del árbol de trabajo (`arbol`) o la de HEAD.

    Sin `arbol` se mira HEAD a propósito: el índice de memoria está commiteado, y en el árbol principal las
    sesiones dejan notas sin commitear (y líneas a mano) que `memoria_al_pr.py` lleva luego a su PR. Eso es
    trabajo en curso, no un índice viejo. `/gate` sí mira el árbol (`--arbol`), antes de commitear.
    """
    return MEMORIA.Disco(carpeta_memoria(repo)) if arbol else MEMORIA.DeRef(repo, "HEAD", REL_MEM)


def huellas_generadas(repo, ref=None, arbol=False):
    """{índice: huella} de lo que sale de las fuentes: del commit `ref`, o del árbol de trabajo."""
    if ref:
        filas = TICKETS.de_ref(repo, ref)
        lector_cob = COBERTURA.DeRef(ref, repo)
        lector_mem = MEMORIA.DeRef(repo, ref, REL_MEM)
    else:
        filas = TICKETS.de_disco(repo)
        lector_cob = COBERTURA.Disco(repo)
        lector_mem = _lector_memoria(repo, arbol)
    return {
        "tickets": TICKETS.huella(TICKETS.generar(filas)),
        "cobertura": _huella_cobertura(lector_cob),
        "memoria": MEMORIA.huella(MEMORIA.generar(lector_mem)) if lector_mem.nombres() else "sin-memoria",
    }


def _huella_cobertura(lector):
    try:
        return COBERTURA.huella(COBERTURA.cargar(lector=lector))
    except FileNotFoundError:
        return "sin-indice"
    except ValueError as e:
        return f"ilegible ({e})"


def huellas_en_disco(repo, arbol=False):
    """{índice: huella} de lo que hay escrito ahora, que es lo que lee una sesión."""
    ruta = os.path.join(repo, TICKETS.SALIDA)
    if os.path.isfile(ruta):
        with open(ruta, encoding="utf-8") as fh:
            tickets = TICKETS.huella(fh.read())
    else:
        tickets = "falta"
    lector_mem = _lector_memoria(repo, arbol)
    return {
        "tickets": tickets,
        "cobertura": _huella_cobertura(COBERTURA.Disco(repo)),  # no hay archivo: se carga de las fuentes
        "memoria": MEMORIA.huella_en_disco(lector_mem) if lector_mem.nombres() else "sin-memoria",
    }


def viejos(repo, arbol=False):
    """[(índice, motivo)] de lo escrito que no es lo que sale de las fuentes."""
    gen, disco = huellas_generadas(repo, arbol=arbol), huellas_en_disco(repo, arbol=arbol)
    res = []
    for k in ("tickets", "memoria"):
        if gen[k] != disco[k]:
            res.append((k, "falta" if disco[k] == "falta" else f"escrito {disco[k]} ≠ fuentes {gen[k]}"))
    if gen["cobertura"].startswith("ilegible"):
        res.append(("cobertura", gen["cobertura"]))
    return res


def escribir(repo, solo_ignorados):
    cambios = []
    antes = huellas_en_disco(repo, arbol=True)
    TICKETS.main(["--repo", repo, "--apply"])
    if not solo_ignorados and os.path.isdir(carpeta_memoria(repo)):
        MEMORIA.main(["--repo", repo, "--agente", AGENTE, "--apply"])
    despues = huellas_en_disco(repo, arbol=True)
    for k in ("tickets", "memoria"):
        if antes[k] != despues[k]:
            cambios.append(k)
    return cambios


def main(argv=None):
    ap = argparse.ArgumentParser(description="Índices generados de Yala.")
    ap.add_argument("modo", choices=["escribir", "verificar", "huella", "huella-disco"])
    ap.add_argument("--repo", default=RAIZ_SCRIPT)
    ap.add_argument("--ref")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--solo-ignorados", action="store_true")
    ap.add_argument("--arbol", action="store_true", help="memoria del árbol de trabajo, no de HEAD (lo usa /gate)")
    a = ap.parse_args(argv)
    repo = os.path.abspath(a.repo)

    if a.modo == "escribir":
        cambios = escribir(repo, a.solo_ignorados)
        if a.json:
            print(json.dumps({"regenerados": cambios}))
        return 0
    if a.modo == "verificar":
        malos = viejos(repo, a.arbol)
        if a.json:
            print(json.dumps({"viejos": [{"indice": k, "motivo": m} for k, m in malos]}, ensure_ascii=False))
        elif malos:
            print("ÍNDICES VIEJOS: " + "; ".join(f"{k} ({m})" for k, m in malos))
        return 1 if malos else 0
    h = huellas_generadas(repo, a.ref, a.arbol) if a.modo == "huella" else huellas_en_disco(repo, a.arbol)
    if a.json:
        print(json.dumps(h, ensure_ascii=False, sort_keys=True))
    else:
        for k in sorted(h):
            print(f"{k} {h[k]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
