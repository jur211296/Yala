#!/usr/bin/env python3
"""
Validador del índice de cobertura — SSOT de QA de Yala.

Desde el 2026-12-04 el índice vive en `qa/coverage/<area>.json` (uno por área) más `qa/coverage/_meta.json`;
lo carga `qa/cobertura.py`, que le suma los fragmentos de cada área (`qa/coverage/<area>/<escenario>.json`) y cae a `qa/coverage-index.json` si el árbol aún tiene el formato viejo.

Se usa en: git pre-push hook, CI (qa.yml) y /qa-sync.

Reglas DURAS (exit 1 — bloquean):
  - El formato viejo no vuelve: con `qa/coverage/` presente, un `qa/coverage-index.json` es un error (un PR
    viejo que lo resucitó; sus cambios irían a ninguna parte porque el cargador lee la carpeta).
  - JSON valido y estructura por area (area, codeGlobs, scenarioIDs, classification, coverage, lastVerified).
  - cada fragmento: JSON valido, de un area que existe y con sus campos minimos (scenarioIDs, coverage).
  - FRENO: un PR no cambia la cobertura de un area que ya existe; agrega un fragmento (`cobertura.freno`).
  - classification en {deterministic, agentic, manual}.
  - sin areas duplicadas.
  - RATCHET ANTI-DRIFT: el backlog de areas 'deterministic' SIN cobertura XCUITest
    no puede CRECER respecto a _meta.backlogBaseline. Anadir un area determinista
    sin test (o borrar un test existente) hace crecer el backlog -> FAIL.
    -> Escribe el XCUITest, o baja conscientemente backlogBaseline.

Reglas BLANDAS (warn — no bloquean):
  - area sin scenarioIDs / sin lastVerified. Fragmento sin lastVerified o con coverage vacio.
  - codeGlobs que no matchean ningun archivo (posible refactor que dejo el index stale).
  - backlog bajo el baseline -> recordatorio de actualizar backlogBaseline (ratchet up).
"""
import os
import sys
import glob

QA_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(QA_DIR)
sys.path.insert(0, QA_DIR)
import cobertura  # noqa: E402

VALID_CLASS = {"deterministic", "agentic", "manual"}

errors = []
warnings = []

try:
    data = cobertura.cargar(ROOT)
except FileNotFoundError as e:
    print(f"FAIL  {e}")
    sys.exit(1)
except ValueError as e:
    print(f"FAIL  {e}")
    sys.exit(1)

if os.path.isfile(os.path.join(ROOT, cobertura.META)) and os.path.isfile(os.path.join(ROOT, cobertura.VIEJO)):
    errors.append(
        f"{cobertura.VIEJO} volvió junto a {cobertura.CARPETA}/: el índice ya es un archivo por área. "
        f"Pasa sus cambios a {cobertura.CARPETA}/<area>.json y borra el archivo único."
    )

meta = data.get("_meta", {})
areas = data.get("areas", [])

seen = set()
for a in areas:
    name = a.get("area")
    if not name:
        errors.append("area sin nombre")
        continue
    if name in seen:
        errors.append(f"area duplicada: {name}")
    seen.add(name)

    cls = a.get("classification")
    if cls not in VALID_CLASS:
        errors.append(f"{name}: classification invalida '{cls}'")
    if not a.get("codeGlobs"):
        errors.append(f"{name}: codeGlobs vacio")
    if "coverage" not in a:
        errors.append(f"{name}: falta campo coverage")
    if not a.get("scenarioIDs"):
        warnings.append(f"{name}: sin scenarioIDs")
    if not a.get("lastVerified"):
        warnings.append(f"{name}: sin lastVerified")

    for g in a.get("codeGlobs", []):
        if not glob.glob(os.path.join(ROOT, g), recursive=True):
            warnings.append(f"{name}: glob sin match (index stale?) '{g}'")

# --- FRAGMENTOS Y FRENO ---
lector = cobertura.Disco(ROOT)
por_area, _ = cobertura.leer_fragmentos(lector, seen)  # sus errores ya los lanzó `cargar`
for frags in por_area.values():
    for rel, f in frags:
        vacios = [k for k in ("coverage", "lastVerified") if not f.get(k)]
        if vacios:
            warnings.append(f"{rel}: sin {' ni '.join(vacios)}")
frenos, avisos = cobertura.freno(ROOT)
errors += frenos
warnings += avisos

# --- RATCHET ---
backlog = [
    a["area"] for a in areas
    if a.get("classification") == "deterministic"
    and not str(a.get("coverage", "")).startswith("xcuitest:")
]
baseline = meta.get("backlogBaseline")

det_total = sum(1 for a in areas if a.get("classification") == "deterministic")
det_covered = det_total - len(backlog)
print(f"Areas: {len(areas)}  |  deterministic: {det_total}  cubiertas(XCUITest): {det_covered}  backlog: {len(backlog)}")
print(f"Fragmentos: {sum(map(len, por_area.values()))} en {len(por_area)} area(s)  |  freno: {len(frenos)} error(es), {len(avisos)} aviso(s)")

if baseline is None:
    warnings.append("_meta.backlogBaseline ausente — no se puede aplicar el ratchet anti-drift")
elif len(backlog) > baseline:
    errors.append(
        f"RATCHET: el backlog determinista crecio {baseline} -> {len(backlog)}. "
        f"Anadiste un area 'deterministic' sin XCUITest o borraste un test. "
        f"Escribe el test o baja conscientemente _meta.backlogBaseline. "
        f"Backlog actual: {sorted(backlog)}"
    )
elif len(backlog) < baseline:
    warnings.append(
        f"RATCHET ↑: backlog bajo {baseline} -> {len(backlog)}. "
        f"Actualiza _meta.backlogBaseline a {len(backlog)} para fijar el avance."
    )

for w in warnings:
    print(f"  WARN  {w}")
for e in errors:
    print(f"  FAIL  {e}")

print("RESULT:", "FAIL" if errors else "OK")
sys.exit(1 if errors else 0)
