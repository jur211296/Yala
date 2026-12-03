# Medición del modo observar de la cuarentena (2026-12-01). Uso, desde una carpeta de trabajo:
#   gh run list --workflow qa.yml --created '>=2026-11-17' -L 1000 --json databaseId,event,headBranch,status,conclusion,createdAt,displayTitle,headSha > runs.json
#   gh pr list --state all --base 2.3 --search 'created:>=2026-11-17' -L 500 --json number,headRefName,state,createdAt,mergedAt,title,body,labels > prs.json
#   python3 recoger.py .   (jobs y anotaciones de cada corrida; ~10 min)
#   python3 analizar.py    (cifras de PR, push y minutos)
# Para la promoción del 8-dic (2026-12-03): los PR ya no van a 2.3 sino a 2.3.1 y 2.4, así que sin `--base`
# y desde el día en que la lista con las tres familias entró en 2.3.1 (el merge del PR del lote L06):
#   gh run list --workflow qa.yml --created '>=<día del merge>' -L 1000 --json databaseId,event,headBranch,status,conclusion,createdAt,displayTitle,headSha > runs.json
#   gh pr list --state all --search 'created:>=<día del merge>' -L 500 --json number,headRefName,baseRefName,state,createdAt,mergedAt,title,body,labels > prs.json
# El criterio de Jürgen (opción A del 1-dic): ningún PR cayó por un rescate fuera de la lista esa semana.
import json,glob,collections,re,statistics
prs=json.load(open('prs.json')); rama2pr={p['headRefName']:p for p in prs}
runs=[json.load(open(f)) for f in glob.glob('run-*.json')]
def unit_corrio(r): return any((j['name'].startswith('Unit tests') or j['name']=='tests') and j['conclusion'] not in ('skipped',None) and 'xcode-27' in (j['labels'] or []) for j in r['jobs'])
def fuera(r): return [re.match(r'(\S+)',a['message']).group(1) for j in r['jobs'] for a in (j.get('annotations') or []) if (a.get('title') or '').startswith('Rescate fuera')]
porpr=collections.defaultdict(list)
for r in runs:
    if r['run']['event']!='pull_request': continue
    p=rama2pr.get(r['run']['headBranch'])
    if not p: continue
    porpr[p['number']].append(r)
conunit=[n for n,l in porpr.items() if any(unit_corrio(r) for r in l)]
print('PR de la ventana:',len(prs),'con corrida PR:',len(porpr),'con unit corrido:',len(conunit))
alguna=[n for n in conunit if any(fuera(r) for r in porpr[n])]
ultima=[]
for n in conunit:
    l=sorted([r for r in porpr[n] if unit_corrio(r) and r['run']['conclusion'] in ('success','failure')],key=lambda r:r['run']['createdAt'])
    if l and fuera(l[-1]): ultima.append(n)
print('PR con algún rescate fuera:',len(alguna),'%.1f%%'%(100*len(alguna)/len(conunit)),'de todos',('%.1f%%'%(100*len(alguna)/len(prs))))
print('PR cuya última corrida tuvo rescate fuera:',len(ultima),sorted(ultima),'%.1f%%'%(100*len(ultima)/len(conunit)))
# merged?
st=collections.Counter(rama2pr_n['state'] for rama2pr_n in prs if rama2pr_n['number'] in alguna); print(st)
# push to 2.3
p23=[r for r in runs if r['run']['event']=='push' and r['run']['headBranch'] in ('2.3','2.3.1','2.4') and unit_corrio(r)]
f23=[r for r in p23 if fuera(r)]
print('push a 2.3, 2.3.1 o 2.4 con unit:',len(p23),'con rescate fuera:',len(f23))
# timing
import datetime as dt
def t(s): return dt.datetime.fromisoformat(s.replace('Z','+00:00'))
mins=collections.defaultdict(float); porrun={}
for r in runs:
    m=0
    for j in r['jobs']:
        if 'xcode-27' in (j['labels'] or []) and j['started_at'] and j['completed_at'] and j['conclusion'] not in ('skipped',None):
            d=(t(j['completed_at'])-t(j['started_at'])).total_seconds()/60
            if d>0: m+=d
    porrun[r['run']['databaseId']]=m
prm={}
for n,l in porpr.items(): prm[n]=sum(porrun[r['run']['databaseId']] for r in l)
vals=[v for v in prm.values()]
print('min macOS por PR (todas sus corridas PR): mediana %.1f media %.1f total %.0f'%(statistics.median(vals),statistics.mean(vals),sum(vals)))
v2=[v for n,v in prm.items() if n in conunit]; print('solo PR con unit: n=%d mediana %.1f p90 %.1f'%(len(v2),statistics.median(v2),sorted(v2)[int(.9*len(v2))]))
# por corrida PR con unit
rv=[porrun[r['run']['databaseId']] for l in porpr.values() for r in l if unit_corrio(r) and r['run']['conclusion']=='success']
print('por corrida PR verde con unit: mediana %.1f'%statistics.median(rv), len(rv))
dia=collections.defaultdict(float); diaall=collections.defaultdict(float)
for r in runs:
    d=r['run']['createdAt'][:10]; diaall[d]+=porrun[r['run']['databaseId']]
    if r['run']['event']=='pull_request': dia[d]+=porrun[r['run']['databaseId']]
for d in sorted(diaall): print(d,'PR %.0f'%dia[d],'todo %.0f'%diaall[d])
json.dump({'conunit':conunit,'alguna':alguna,'ultima':ultima,'prm':prm,'dia':dia,'diaall':diaall},open('agg.json','w'))
# Rescates fuera de lista por prueba y por familia, con fechas y PR.
por=collections.defaultdict(list)
for r in runs:
    for j in r['jobs']:
        for a in (j.get('annotations') or []):
            if (a.get('title') or '').startswith('Rescate fuera'):
                p=a['message'].split()[0]; pr=rama2pr.get(r['run']['headBranch']) if r['run']['event']=='pull_request' else None
                por[p].append((r['run']['createdAt'][:10],r['run']['event'],pr and pr['number']))
print('rescates fuera:',sum(map(len,por.values())))
for p,l in sorted(por.items(),key=lambda x:-len(x[1])): print(len(l),p,sorted({x[0] for x in l}),sorted({x[2] for x in l if x[2]}))
print(collections.Counter(p.split('/')[1] for p,l in por.items() for _ in l))
