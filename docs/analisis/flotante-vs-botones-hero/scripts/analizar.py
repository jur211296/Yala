"""Por ventana de escenario: hilo principal ocupado, tirones (Hitches) y pasadas fuera de pantalla, más quién ocupa el
hilo. Uso: analizar.py <traza.trace> <escenarios.csv> <salida.json>
Mismo método que docs/qa/rendimiento-iphone14-2026-11-26 (pasadas.py y por_pantalla.py), cortado por las ventanas
inicio..fin de escenarios.sh."""
import bisect, collections, csv, datetime, json, os, re, statistics, subprocess, sys, tempfile
AQUI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, AQUI)
import xtparse
trace, evp, salida = sys.argv[1:4]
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
renders = sorted((int(r['start'][0]) / 1e9, int(r['offscreen-passes'][0]))
                 for r in xtparse.filas(tabla('hitches-renders')) if r.get('offscreen-passes') and r['offscreen-passes'][0])
hit = []
for r in xtparse.filas(tabla('hitches')):
    p = (r.get('process') or (0, ''))[1] or ''
    if 'Yala' in p:
        d = (r.get('narrative-description') or ('', ''))[0] or ''
        hit.append((int(r['start'][0]) / 1e9, int(r['duration'][0]) / 1e6, d))
termico = [(int(r['start'][0]) / 1e9, (r.get('thermal-state') or ('', ''))[1] or (r.get('thermal-state') or ('',))[0])
           for r in xtparse.filas(tabla('device-thermal-state-intervals')) if r.get('start')]
path = tabla('time-profile')
exec(open(os.path.join(AQUI, 'perfil_lector.py')).read())
main = sorted((s[0], s[2]) for s in samples if s[1]); mt = [m[0] for m in main]
APP = ('Yala', 'Yala.debug.dylib')
def quien(st):
    # 1) el marco de Yala más cercano a la hoja que no sea `main`
    for name, b in st:
        if b in APP and not name.startswith('main'): return re.sub(r'\(.*', '', name)[:90]
    # 2) si solo queda `main`, el trabajo es del sistema: lo clasifica el primer marco reconocible desde la hoja
    nombres = ' | '.join(n for n, _ in st)
    for clave, cat in (('Glass', 'sistema: cristal'), ('CA::Transaction::commit', 'sistema: commit de Core Animation'),
                       ('CA::Layer::layout', 'sistema: layout de capas'), ('layoutSubviews', 'sistema: layout UIKit'),
                       ('ViewGraph', 'SwiftUI: actualizar el grafo'), ('AG::', 'SwiftUI: actualizar el grafo'),
                       ('UIScrollView', 'sistema: scroll'), ('_UIUpdateSequence', 'sistema: ciclo de pantalla'),
                       ('mach_msg', 'esperando (mach_msg)')):
        if clave in nombres: return cat
    return (st[0][1] or '?') + ': ' + re.sub(r'\(.*', '', st[0][0])[:60] if st else '?'
ev = list(csv.DictReader(open(evp)))
T = lambda e: int(e['epoch_ms']) / 1000 - t0
filas = []
for i, e in enumerate(ev):
    if e['evento'] != 'inicio': continue
    f = next(x for x in ev[i + 1:] if x['evento'] == 'fin' and x['pantalla'] == e['pantalla'])
    a, b = T(e), T(f) + COLA   # la inercia del último flick sigue tras soltar
    lo, hi = bisect.bisect_left(mt, a), bisect.bisect_left(mt, b)
    ps = sorted(p for t, p in renders if a <= t < b)
    hs = [(d, desc) for t, d, desc in hit if a <= t < b]
    top = collections.Counter(quien(st) for _, st in main[lo:hi]).most_common(6)
    # Lo que cuesta el propio flotante o la fila de botones bajo el hero: muestras con su código en la pila.
    BOT = ('FABStackView', 'QuickActionsRow', 'StatsQuickActionsSlot', 'TopPrimaryAction', 'GroupQuickActionsRow')
    botones = sum(1 for _, st in main[lo:hi] if any(k in n for n, _ in st for k in BOT))
    reveal = sum(1 for _, st in main[lo:hi] if any(('onScrollGeometryChange' in n or 'onScrollVisibilityChange' in n
                                                     or 'RevealModifier' in n) for n, _ in st))
    # El body del dueño del estado del flotante: lo que se re-evalúa cuando el flotante entra o sale (y por otras causas).
    DUENOS = ('PanelView.body', 'DetailContainerView.body', 'RecordsStandaloneView.body')
    cuerpo = sum(1 for _, st in main[lo:hi] if any(k in n for n, _ in st for k in DUENOS))
    th = [s for t, s in termico if t <= b]
    filas.append(dict(escenario=e['escenario'], pantalla=e['pantalla'], hora=e['hora_lima'], dur_s=round(b - a, 2),
                      hilo_ms=hi - lo, hilo_pct=round((hi - lo) / ((b - a) * 10), 1), fotogramas=len(ps),
                      pasadas_mediana=statistics.median(ps) if ps else None, pasadas_max=max(ps) if ps else None,
                      botones_ms=botones, cuerpo_dueno_ms=cuerpo, scroll_aviso_ms=reveal, tirones=len(hs), tirones_ms=round(sum(d for d, _ in hs)), peor_ms=round(max([d for d, _ in hs] or [0])),
                      tirones_app=sum(1 for d, x in hs if 'pdate' in x or 'App' in x), termico=th[-1] if th else None,
                      top=top))
json.dump(filas, open(salida, 'w'), ensure_ascii=False, indent=1)
for r in filas:
    print(f"{r['escenario']} {r['pantalla']:<20} {r['dur_s']:5.1f}s hilo {r['hilo_pct']:5.1f}% tir {r['tirones']:2d} "
          f"({r['tirones_ms']:5d} ms, peor {r['peor_ms']:4d}) botones {r['botones_ms']:3d} aviso {r['scroll_aviso_ms']:3d} body {r['cuerpo_dueno_ms']:3d} pasadas {r['pasadas_mediana']} térm {r['termico']}")
