"""Cada tirón de unas ventanas: su descripción (Hitches) y qué hacía el hilo principal en ese momento.
Sirve para ver si los tirones de más de A caen cuando el flotante entra o sale.
Uso: tirones.py <traza.trace> <escenarios.csv> <salida.json> <escenario:pantalla> [...]"""
import bisect, collections, csv, datetime, json, os, re, subprocess, sys, tempfile
AQUI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, AQUI)
import xtparse
trace, evp, salida = sys.argv[1:4]; quiero = set(sys.argv[4:])
COLA = 0.5
toc = subprocess.run(['xcrun', 'xctrace', 'export', '--input', trace, '--toc'], capture_output=True, text=True).stdout
t0 = datetime.datetime.fromisoformat(re.search(r'<start-date>([^<]+)</start-date>', toc).group(1)).timestamp()
tmp = tempfile.mkdtemp()
def tabla(schema):
    out = os.path.join(tmp, schema + '.xml')
    with open(out, 'w') as f:
        subprocess.run(['xcrun', 'xctrace', 'export', '--input', trace, '--xpath',
                        f'/trace-toc/run[1]/data/table[@schema="{schema}"]'], stdout=f, stderr=subprocess.DEVNULL)
    return out
hit = []
for r in xtparse.filas(tabla('hitches')):
    p = (r.get('process') or (0, ''))[1] or ''
    if 'Yala' in p:
        d = (r.get('narrative-description') or ('', ''))[0] or ''
        hit.append((int(r['start'][0]) / 1e9, int(r['duration'][0]) / 1e6, d))
path = tabla('time-profile')
exec(open(os.path.join(AQUI, 'perfil_lector.py')).read())
main = sorted((s[0], s[2]) for s in samples if s[1]); mt = [m[0] for m in main]
CLAVES = {'flotante': ('FABStackView',), 'cristal': ('Glass',), 'fila': ('QuickActionsRow', 'StatsQuickActionsSlot'),
          'aviso_scroll': ('onScrollGeometryChange', 'onScrollVisibilityChange', 'RevealModifier'),
          'body_dueno': ('PanelView.body', 'DetailContainerView.body', 'RecordsStandaloneView.body',
                         'BudgetsListView.body'),
          'transicion': ('Transition', 'Animation'), 'commit': ('CA::Transaction::commit',)}
ev = list(csv.DictReader(open(evp)))
T = lambda e: int(e['epoch_ms']) / 1000 - t0
out = []
for i, e in enumerate(ev):
    if e['evento'] != 'inicio' or f"{e['escenario']}:{e['pantalla']}" not in quiero: continue
    f = next(x for x in ev[i + 1:] if x['evento'] == 'fin' and x['pantalla'] == e['pantalla'])
    a, b = T(e), T(f) + COLA
    for t, d, desc in hit:
        if not a <= t < b: continue
        lo, hi = bisect.bisect_left(mt, t - 0.034), bisect.bisect_left(mt, t + d / 1000)
        st = main[lo:hi]
        marcas = {k: sum(1 for _, s in st if any(c in n for n, _ in s for c in v)) for k, v in CLAVES.items()}
        out.append(dict(ventana=f"{e['escenario']}:{e['pantalla']}", t=round(t - a, 3), ms=round(d), desc=desc,
                        hilo_ms=hi - lo, **marcas))
json.dump(out, open(salida, 'w'), ensure_ascii=False, indent=1)
c = collections.Counter((o['ventana'], o['desc']) for o in out)
for k, v in sorted(c.items()): print(v, k)
for k in CLAVES:
    print(k, sum(1 for o in out if o[k]), 'de', len(out))
