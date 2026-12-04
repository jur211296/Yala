#!/usr/bin/env python3
"""Compara el Worker que corre en Cloudflare con lo que saldría de una rama o un commit.

Solo lee: baja el script vivo (o una versión anterior) por la API de Cloudflare, arma el
bundle de cada ref con `wrangler deploy --dry-run` (no sube nada) y los compara módulo a
módulo tras quitar el ruido de rutas de node_modules. Procedimiento y lectura del
resultado: gateway/RUNBOOK.md, «Comparar lo desplegado con una rama».

Uso (desde gateway/, con node_modules instalado y `wrangler` iniciado en la máquina):

    python3 verificacion-produccion/comparar.py --env production --env staging \
        --ref origin/2.3.1 --ref <commit del mensaje del despliegue>
    python3 verificacion-produccion/comparar.py --version <uuid anterior> --version <uuid siguiente>

Salida: veredicto por pareja en pantalla; bundles y diffs en --salida. Sale con 0 si todo
coincide y con 1 si algo difiere. El token de Cloudflare se lee de
~/.wrangler/config/default.toml y nunca se imprime ni se guarda.
"""
import argparse
import base64
import difflib
import email.parser
import json
import re
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from pathlib import Path

GATEWAY = Path(__file__).resolve().parent.parent
REPO = GATEWAY.parent
API = "https://api.cloudflare.com/client/v4"
# Lo que el bundle del gateway lee fuera de gateway/ (imports relativos y `sync:manifest`).
RUTAS_DEL_BUNDLE = ["gateway", "mcp", "shared-core", "capability_manifest.json", "group_capability_manifest.json"]
MANIFIESTOS = ["capability_manifest.json", "group_capability_manifest.json"]
# esbuild nombra los módulos de node_modules con la ruta relativa al árbol que los armó: es lo único
# que cambia entre un bundle armado en un worktree, en una carpeta temporal o en el checkout principal.
RUIDO_NODE_MODULES = re.compile(r'(?:\.\./)+[^\s"]*?/gateway/node_modules/')
CABECERA_DE_MODULO = re.compile(r"^// ((?:src|node_modules|\.\./)\S*)$")


def token() -> str:
    # `whoami` refresca el oauth_token de ~/.wrangler; el de ~/Library/Preferences/.wrangler caduca y da 401.
    subprocess.run(["npx", "wrangler", "whoami"], cwd=GATEWAY, capture_output=True, check=False)
    texto = (Path.home() / ".wrangler/config/default.toml").read_text()
    m = re.search(r'^oauth_token\s*=\s*"([^"]+)"', texto, re.M)
    if not m:
        sys.exit("No hay oauth_token en ~/.wrangler/config/default.toml: inicia sesión con `npx wrangler login`.")
    return m.group(1)


def cuenta() -> str:
    m = re.search(r'^account_id\s*=\s*"([^"]+)"', (GATEWAY / "wrangler.toml").read_text(), re.M)
    if not m:
        sys.exit("wrangler.toml no declara account_id")
    return m.group(1)


def pedir(url: str, tok: str) -> tuple[str, bytes]:
    req = urllib.request.Request(url, headers={"Authorization": f"Bearer {tok}"})
    with urllib.request.urlopen(req) as r:
        return r.headers.get("content-type", ""), r.read()


def script_de(env: str) -> str:
    return f"yala-gateway-{env}"


def despliegue_vigente(env: str, tok: str, acc: str) -> dict:
    _, cuerpo = pedir(f"{API}/accounts/{acc}/workers/scripts/{script_de(env)}/deployments", tok)
    ultimo = max(json.loads(cuerpo)["result"]["deployments"], key=lambda d: d["created_on"])
    return {
        "creado": ultimo["created_on"],
        "versiones": [(v["version_id"], v["percentage"]) for v in ultimo["versions"]],
        "mensaje": (ultimo.get("annotations") or {}).get("workers/message", ""),
    }


def worker_vivo(env: str, tok: str, acc: str) -> bytes:
    ct, cuerpo = pedir(f"{API}/accounts/{acc}/workers/scripts/{script_de(env)}/content/v2", tok)
    msg = email.parser.BytesParser().parsebytes(b"Content-Type: " + ct.encode() + b"\r\n\r\n" + cuerpo)
    for parte in msg.get_payload():
        if (parte.get_filename() or parte.get_param("name", header="content-disposition")) == "worker.js":
            return parte.get_payload(decode=True)
    sys.exit(f"{env}: el contenido no trae worker.js")


def worker_de_version(version: str, tok: str, acc: str) -> tuple[str, bytes]:
    # content/v2 solo da la versión vigente; una anterior sale de la API nueva de Workers con ?include=modules.
    for env in ("production", "staging"):
        try:
            _, cuerpo = pedir(f"{API}/accounts/{acc}/workers/workers/{script_de(env)}/versions/{version}?include=modules", tok)
        except urllib.error.HTTPError:
            continue
        r = json.loads(cuerpo)["result"]
        modulo = next(m for m in r["modules"] if m["name"] == (r.get("main_module") or "worker.js"))
        mensaje = (r.get("annotations") or {}).get("workers/message", "")
        return f"{env} {version[:8]} ({r['created_on'][:19]}) {mensaje[:120]}", base64.b64decode(modulo["content_base64"])
    sys.exit(f"La versión {version} no está en producción ni en staging (hace falta el uuid entero)")


def bundle_de(ref: str, trabajo: Path) -> bytes:
    arbol = trabajo / f"arbol-{re.sub(r'[^A-Za-z0-9._-]', '_', ref)}"
    arbol.mkdir(parents=True, exist_ok=False)
    archivo = subprocess.run(["git", "-C", str(REPO), "archive", ref, *RUTAS_DEL_BUNDLE], capture_output=True, check=True).stdout
    subprocess.run(["tar", "-x", "-C", str(arbol)], input=archivo, check=True)
    for m in MANIFIESTOS:  # lo que hace `npm run sync:manifest`: gateway/ los importa y git los ignora
        (arbol / "gateway" / m).write_bytes((arbol / m).read_bytes())
    for paquete in ("gateway", "mcp"):
        nm = REPO / paquete / "node_modules"
        if nm.is_dir():
            (arbol / paquete / "node_modules").symlink_to(nm)
    salida = arbol / "dist"
    r = subprocess.run(
        ["npx", "wrangler", "deploy", "--dry-run", "--env", "production", "--outdir", str(salida)],
        cwd=arbol / "gateway", capture_output=True, text=True,
    )
    if r.returncode != 0:
        sys.exit(f"{ref}: el bundle en seco falló:\n{r.stdout[-2000:]}\n{r.stderr[-2000:]}")
    return (salida / "worker.js").read_bytes()


def normalizar(js: bytes) -> list[str]:
    return RUIDO_NODE_MODULES.sub("node_modules/", js.decode("utf-8")).splitlines(keepends=True)


def por_modulo(lineas: list[str]) -> dict[str, list[str]]:
    modulos, actual = {}, "(cabecera)"
    for linea in lineas:
        m = CABECERA_DE_MODULO.match(linea.rstrip("\n"))
        if m:
            actual = m.group(1)
            modulos.setdefault(actual, [])
            continue
        modulos.setdefault(actual, []).append(linea)
    return modulos


def comparar(nombre_a: str, a: list[str], nombre_b: str, b: list[str], destino: Path) -> bool:
    if a == b:
        print(f"  IGUAL  {nombre_a}  ==  {nombre_b}  (salvo rutas de node_modules)")
        return True
    print(f"  DISTINTO  {nombre_a}  vs  {nombre_b}:")
    ma, mb = por_modulo(a), por_modulo(b)
    for k in sorted(set(ma) | set(mb)):
        if ma.get(k) == mb.get(k):
            continue
        d = [x for x in difflib.unified_diff(ma.get(k, []), mb.get(k, []), n=0) if x[:1] in "+-" and x[:3] not in ("+++", "---")]
        marca = " (solo en el segundo)" if k not in ma else " (solo en el primero)" if k not in mb else ""
        print(f"      {k}: -{sum(x[0] == '-' for x in d)} +{sum(x[0] == '+' for x in d)}{marca}")
    destino.write_text("".join(difflib.unified_diff(a, b, nombre_a, nombre_b, n=3)))
    print(f"      diff completo: {destino}")
    return False


def nombre_de_fichero(texto: str) -> str:
    return re.sub(r"[^A-Za-z0-9._-]", "_", texto)


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--env", action="append", choices=["production", "staging"], default=[], help="entorno vivo a comparar")
    p.add_argument("--ref", action="append", default=[], help="rama o commit con el que comparar (git archive)")
    p.add_argument("--version", action="append", default=[], help="versión anterior de Cloudflare (uuid entero)")
    p.add_argument("--salida", type=Path, default=None, help="carpeta para bundles y diffs (por defecto, una temporal)")
    a = p.parse_args()
    if not (a.env or a.version) or len(a.env) + len(a.version) + len(a.ref) < 2:
        p.error("hacen falta al menos dos cosas que comparar, y al menos un --env o un --version")

    trabajo = a.salida or Path(tempfile.mkdtemp(prefix="gateway-comparar-"))
    trabajo.mkdir(parents=True, exist_ok=True)
    tok, acc = token(), cuenta()

    piezas: list[tuple[str, list[str]]] = []
    for env in a.env:
        vig = despliegue_vigente(env, tok, acc)
        print(f"{env}: desplegado {vig['creado'][:19]} · versiones {vig['versiones']}")
        print(f"  mensaje: {vig['mensaje']}")
        js = worker_vivo(env, tok, acc)
        (trabajo / f"vivo-{env}.js").write_bytes(js)
        piezas.append((f"vivo:{env}", normalizar(js)))
    for v in a.version:
        etiqueta, js = worker_de_version(v, tok, acc)
        print(f"versión {etiqueta}")
        (trabajo / f"version-{v[:8]}.js").write_bytes(js)
        piezas.append((f"version:{v[:8]}", normalizar(js)))
    for ref in a.ref:
        sha = subprocess.run(["git", "-C", str(REPO), "rev-parse", "--short=10", ref], capture_output=True, text=True, check=True).stdout.strip()
        print(f"armando {ref} ({sha}) en seco…")
        piezas.append((f"ref:{ref}@{sha}", normalizar(bundle_de(ref, trabajo))))

    print("\nComparación, por parejas (módulo: -líneas del primero +líneas del segundo):")
    todo_igual = True
    for i, (na, la) in enumerate(piezas):
        for nb, lb in piezas[i + 1:]:
            destino = trabajo / f"diff-{nombre_de_fichero(na)}--{nombre_de_fichero(nb)}.diff"
            todo_igual &= comparar(na, la, nb, lb, destino)
    print(f"\nBundles y diffs en {trabajo}")
    sys.exit(0 if todo_igual else 1)


if __name__ == "__main__":
    main()
