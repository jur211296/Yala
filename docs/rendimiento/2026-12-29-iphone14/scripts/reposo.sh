#!/usr/bin/env bash
# CPU, memoria y estado térmico de Yala Dev con una pantalla quieta (Activity Monitor).
# Uso: reposo.sh <salida.trace> [segundos]    (la pantalla ya está puesta)
# Imprime una línea JSON: % de un núcleo, MiB, despertares/s, térmico, hora, conexión y batería.
set -uo pipefail
UDID=00008110-001A35A6267A401E; CLI="/Applications/Device MCP.app/Contents/MacOS/device-mcp-cli"
red=wifi; ioreg -p IOUSB -w0 | grep -q iPhone && red=cable
bat=$("$CLI" battery --device "$UDID" --no-launch 2>/dev/null | grep -oE '[0-9]+%' | head -1); h=$(date +%H:%M:%S)
ruta=$(xcrun devicectl device info apps --device "$UDID" --bundle-id com.jurgenschmidt.yala.dev --json-output /dev/stdout --quiet 2>/dev/null | grep -oE 'Application/[0-9A-F-]{36}' | head -1)
P=$(xcrun devicectl device info processes --device "$UDID" 2>/dev/null | grep "$ruta/Yala.app/Yala " | awk '{print $1}' | head -1)
for _ in 1 2 3; do   # por Wi-Fi, Instruments pierde el teléfono de vez en cuando
  xcrun xctrace record --template "Activity Monitor" --device "$UDID" --all-processes --time-limit "${2:-30}s" --output "$1" >/dev/null 2>&1 && [[ -e $1 ]] && break; sleep 5
done
python3 - "$1" "$red" "$bat" "$h" "$P" <<'PY'
import json, re, subprocess, sys, xml.etree.ElementTree as ET
tr, red, bat, h, pid = sys.argv[1:]
def tabla(s):
    r = ET.fromstring(subprocess.run(["xcrun", "xctrace", "export", "--input", tr, "--xpath", f'/trace-toc/run[@number="1"]/data/table[@schema="{s}"]'], capture_output=True).stdout)
    ids = {e.attrib["id"]: e for e in r.iter() if "id" in e.attrib}; cols = [c.findtext("mnemonic") for c in r.iter("col")]
    for row in r.iter("row"): yield dict(zip(cols, [ids.get(x.attrib.get("ref"), x) for x in row]))
n = lambda e: int(e.text) if e is not None and e.text and e.text.isdigit() else None
m = {}
for d in tabla("sysmon-process"):
    p = d["process"].attrib.get("fmt", "")
    if f"({pid})" in p or p.startswith("backboardd ("):       # la Yala de TestFlight puede estar abierta detrás: no cuenta
        m.setdefault("yala" if f"({pid})" in p else "backboardd", []).append([n(d.get(k)) for k in ("time", "cpu-total-user", "cpu-total-system", "memory-physical-footprint", "interrupt-wakeups")])
out = {"hora": h, "conexion": red, "bateria": bat, "termico": sorted({d["thermal-state"].text for d in tabla("device-thermal-state-intervals")})}
for p, v in m.items():
    v = sorted(x for x in v if None not in x[:3])
    v = [x for x in v if x[0] >= v[0][0] + 3e9]                 # los 3 primeros segundos son del arranque de Instruments
    if len(v) < 3: continue
    dt = v[-1][0] - v[0][0]; cpu = 100 * (v[-1][1] + v[-1][2] - v[0][1] - v[0][2]) / dt
    out[p] = {"cpu_pct": round(cpu, 1), "mib": round((v[-1][3] or 0) / 2**20), "despertares_s": round((v[-1][4] - v[0][4]) / dt * 1e9, 1) if v[0][4] is not None else None, "s": round(dt / 1e9, 1)}
print(json.dumps(out, ensure_ascii=False))
PY
