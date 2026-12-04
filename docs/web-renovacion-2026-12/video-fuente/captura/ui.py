#!/usr/bin/env python3
# Lista compacta del árbol de accesibilidad: rol|label|id|valor @x,y  (filtro opcional por texto)
import json, os, subprocess, sys
U = os.environ.get("YALA_SIM_UDID") or subprocess.run("xcrun simctl list devices booted | grep -oE '[0-9A-F-]{36}' | head -1", shell=True, capture_output=True, text=True).stdout.strip()
flt = [a.lower() for a in sys.argv[1:]]
out = subprocess.run(["axe", "describe-ui", "--udid", U], capture_output=True, text=True).stdout
try:
    data = json.loads(out)
except Exception as e:
    print("ERR", out[:300]); sys.exit(1)
rows = []
def walk(n):
    if isinstance(n, list):
        for x in n: walk(x)
        return
    if not isinstance(n, dict): return
    f = n.get("frame") or {}
    lab = n.get("AXLabel") or ""; idn = n.get("AXUniqueId") or n.get("AXIdentifier") or ""; val = n.get("AXValue") or ""
    role = (n.get("type") or n.get("role") or "")
    if lab or idn or val:
        x = f.get("x", 0) + f.get("width", 0) / 2; y = f.get("y", 0) + f.get("height", 0) / 2
        line = f"{role}|{lab}|{idn}|{val} @{x:.0f},{y:.0f}"
        if not flt or any(k in line.lower() for k in flt): rows.append(line)
    for c in n.get("children") or []: walk(c)
walk(data)
seen = set()
for r in rows:
    if r in seen: continue
    seen.add(r); print(r[:200])
