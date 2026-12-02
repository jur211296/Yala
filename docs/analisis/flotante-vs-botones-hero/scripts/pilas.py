"""Cadenas de llamadas de Yala que llevan a un patrón, dentro de las ventanas de un escenario y pantalla.
Uso: pilas.py <traza.trace> <escenarios.csv> <escenario> <pantalla> <patrón> [n]"""
import collections, csv, datetime, os, re, subprocess, sys, tempfile
AQUI = os.path.dirname(os.path.abspath(__file__))
trace, evp, esc, pan, pat = sys.argv[1:6]; N = int(sys.argv[6]) if len(sys.argv) > 6 else 8
toc = subprocess.run(['xcrun', 'xctrace', 'export', '--input', trace, '--toc'], capture_output=True, text=True).stdout
t0 = datetime.datetime.fromisoformat(re.search(r'<start-date>([^<]+)</start-date>', toc).group(1)).timestamp()
path = os.path.join(tempfile.mkdtemp(), 'tp.xml')
with open(path, 'w') as f:
    subprocess.run(['xcrun', 'xctrace', 'export', '--input', trace, '--xpath',
                    '/trace-toc/run[1]/data/table[@schema="time-profile"]'], stdout=f, stderr=subprocess.DEVNULL)
exec(open(os.path.join(AQUI, 'perfil_lector.py')).read())
ev = list(csv.DictReader(open(evp))); T = lambda e: int(e['epoch_ms']) / 1000 - t0
ventanas = []
for i, e in enumerate(ev):
    if e['evento'] == 'inicio' and e['escenario'] == esc and e['pantalla'] == pan:
        f = next(x for x in ev[i + 1:] if x['evento'] == 'fin' and x['pantalla'] == pan)
        ventanas.append((T(e), T(f) + 0.5))
c = collections.Counter()
for t, m, st in samples:
    if m and any(a <= t < b for a, b in ventanas) and any(pat in n for n, _ in st):
        app = [re.sub(r'\(.*', '', n)[:70] for n, b in st if b in ('Yala', 'Yala.debug.dylib')]
        c[' ← '.join(app[:7])] += 1
for k, n in c.most_common(N): print(n, k)
