"""A contra B por escenario. Uso: comparar.py <dir con A1.json, B1.json...> <salida.json>
Agrupa las ventanas de cada pasada por (escenario, pantalla); cada métrica sale con media y desviación por variante.
«Ruido» = la diferencia de medias es menor que la mayor de las dos desviaciones (variación entre repeticiones).
E4 Panel de las pasadas 1 se descarta: su arrastre empezaba sobre la gráfica de saldo, que se queda el gesto."""
import glob, json, os, statistics, sys
d, salida = sys.argv[1], sys.argv[2]
INVALIDAS = {('A1', 'E4', 'Panel'), ('B1', 'E4', 'Panel')}
grupos = {}
for f in sorted(glob.glob(os.path.join(d, '[AB][0-9].json'))):
    p = os.path.basename(f)[:-5]; v = p[0]
    for r in json.load(open(f)):
        pan = r['pantalla'].replace('Chip-', 'Chip ')
        if (p, r['escenario'], r['pantalla']) in INVALIDAS: continue
        k = (r['escenario'], 'Chips' if pan.startswith('Chip') else pan)
        dur = r['dur_s']
        grupos.setdefault(k, {}).setdefault(v, []).append(dict(
            pasada=p, hilo=r['hilo_pct'], tir_s=r['tirones'] / dur, tir_ms_s=r['tirones_ms'] / dur,
            peor=r['peor_ms'], pasadas=r['pasadas_mediana'] or 0, botones=r['botones_ms'], body=r['cuerpo_dueno_ms']))
def ms(xs):
    return (statistics.mean(xs), statistics.stdev(xs) if len(xs) > 1 else 0.0)
out = []
ORDEN = ['E1', 'E2', 'E3', 'E4']
for k in sorted(grupos, key=lambda k: (ORDEN.index(k[0]), k[1])):
    g = grupos[k]
    if 'A' not in g or 'B' not in g: continue
    fila = dict(escenario=k[0], pantalla=k[1], n_A=len(g['A']), n_B=len(g['B']))
    for m in ('hilo', 'tir_s', 'tir_ms_s', 'peor', 'pasadas', 'botones', 'body'):
        a, sa = ms([x[m] for x in g['A']]); b, sb = ms([x[m] for x in g['B']])
        fila[m] = dict(A=round(a, 2), sdA=round(sa, 2), B=round(b, 2), sdB=round(sb, 2),
                       ruido=abs(a - b) < max(sa, sb) if max(sa, sb) > 0 else abs(a - b) == 0)
    out.append(fila)
json.dump(out, open(salida, 'w'), ensure_ascii=False, indent=1)
print(f"{'esc':3} {'pantalla':18} {'n':>5} | {'hilo % A':>9} {'B':>9} | {'tirones/s A':>11} {'B':>9} | {'peor ms A':>9} {'B':>7} | {'pasadas A':>9} {'B':>5}")
for f in out:
    h, t, p, q = f['hilo'], f['tir_s'], f['peor'], f['pasadas']
    r = lambda m: '~' if m['ruido'] else '*'
    print(f"{f['escenario']:3} {f['pantalla']:18} {f['n_A']:>2}/{f['n_B']:<2} | {h['A']:5.1f}±{h['sdA']:<4.1f}{h['B']:5.1f}±{h['sdB']:<4.1f}{r(h)}| "
          f"{t['A']:5.2f}±{t['sdA']:<4.2f} {t['B']:5.2f}±{t['sdB']:<4.2f}{r(t)}| {p['A']:5.0f}±{p['sdA']:<3.0f} {p['B']:4.0f}±{p['sdB']:<3.0f}{r(p)}| "
          f"{q['A']:4.0f}±{q['sdA']:<3.0f} {q['B']:4.0f}{r(q)}")
