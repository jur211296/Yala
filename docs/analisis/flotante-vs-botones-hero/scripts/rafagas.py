"""Ráfagas del hilo principal que contienen un patrón: inicio (hora de Lima), duración y ms ocupados.
Uso: rafagas.py <traza.trace> <patrón> [hueco_s=0.3]"""
import datetime, os, re, subprocess, sys, tempfile
AQUI = os.path.dirname(os.path.abspath(__file__))
trace, pat = sys.argv[1], sys.argv[2]; HUECO = float(sys.argv[3]) if len(sys.argv) > 3 else 0.3
toc = subprocess.run(['xcrun', 'xctrace', 'export', '--input', trace, '--toc'], capture_output=True, text=True).stdout
t0 = datetime.datetime.fromisoformat(re.search(r'<start-date>([^<]+)</start-date>', toc).group(1))
path = os.path.join(tempfile.mkdtemp(), 'tp.xml')
with open(path, 'w') as f:
    subprocess.run(['xcrun', 'xctrace', 'export', '--input', trace, '--xpath',
                    '/trace-toc/run[1]/data/table[@schema="time-profile"]'], stdout=f, stderr=subprocess.DEVNULL)
exec(open(os.path.join(AQUI, 'perfil_lector.py')).read())
ts = sorted(t for t, m, st in samples if m and any(pat in n for n, _ in st))
raf = []
for t in ts:
    if raf and t - raf[-1][1] <= HUECO: raf[-1][1] = t; raf[-1][2] += 1
    else: raf.append([t, t, 1])
lima = datetime.timezone(datetime.timedelta(hours=-5))
for a, b, n in raf:
    if n >= 20:
        print((t0 + datetime.timedelta(seconds=a)).astimezone(lima).strftime('%H:%M:%S'), f"dura {b - a:5.2f} s  ocupado {n} ms")
