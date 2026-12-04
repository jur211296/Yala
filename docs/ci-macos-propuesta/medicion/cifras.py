import json,collections,statistics
from datetime import datetime,timedelta,timezone
P=lambda s: datetime.fromisoformat(s.replace('Z','+00:00')) if s else None
L=timedelta(hours=-5)
def pct(a,p):
    a=sorted(a); k=(len(a)-1)*p; f=int(k); c=min(f+1,len(a)-1); return round(a[f]+(a[c]-a[f])*(k-f),1)
runs=json.load(open('runs.json'))
T0=datetime(2026,11,24,5,tzinfo=timezone.utc); T1=datetime(2026,12,1,5,tzinfo=timezone.utc)  # 7 días Lima 00:00
seen={}
for r in runs:
  for j in r['_jobs']:
    if 'xcode-27' in (j['labels'] or []) and j['started_at'] and j['completed_at'] and j['runner_name'] and P(j['completed_at'])>P(j['started_at'])+timedelta(seconds=20):
      seen[(j['runner_name'],j['started_at'])]=dict(s=P(j['started_at']),e=P(j['completed_at']),c=P(j['created_at']),name=j['name'],ev=r['event'],run=r['id'])
ran=[x for x in seen.values() if x['s']<T1 and x['e']>T0]
out={}
ev=sorted([(x['s'],1) for x in ran]+[(x['e'],-1) for x in ran]); cur=mx=0
for t,d in ev: cur+=d; mx=max(mx,cur)
out['max_concurrentes']=mx
mins=collections.Counter(); 
for x in ran: mins[x['ev']]+=(min(x['e'],T1)-max(x['s'],T0)).total_seconds()/60
out['min_macos_semana']={k:round(v) for k,v in mins.items()}; out['min_macos_dia']=round(sum(mins.values())/7)
# ocupación por minuto
occ=collections.Counter(); occ_day=collections.Counter(); hourly=collections.defaultdict(list)
t=T0
while t<T1:
  n=sum(1 for x in ran if x['s']<=t<x['e'])
  occ[n]+=1; lh=(t+L).hour
  hourly[lh].append(n)
  if 7<=lh<21: occ_day[n]+=1
  t+=timedelta(minutes=2)
tt=sum(occ_day.values())
out['jornada_pct_por_ocupados']={k:round(100*v/tt,1) for k,v in sorted(occ_day.items())}
out['promedio_por_hora_lima']={h:round(sum(v)/len(v),2) for h,v in sorted(hourly.items())}
# cola por tipo y evento
def kind(n):
  if n.startswith('Unit tests (build'): return 'build'
  if n.startswith('Unit tests (tanda'): return 'unit'
  if n.startswith('UI tests (build'): return 'ui-build'
  return 'ui'
q={}
for evn in ('pull_request','push','workflow_dispatch'):
  for k in ('build','unit','ui-build','ui'):
    js=[x for x in ran if x['ev']==evn and kind(x['name'])==k]
    if js:
      qq=[(x['s']-x['c']).total_seconds()/60 for x in js]; dd=[(x['e']-x['s']).total_seconds()/60 for x in js]
      q[f'{evn}/{k}']=dict(n=len(js),cola_p50=pct(qq,.5),cola_p90=pct(qq,.9),cola_max=round(max(qq),1),dur_p50=pct(dd,.5),dur_p90=pct(dd,.9))
out['por_job']=q
# PR: tiempo hasta el veredicto `tests`
pr=[];prdocs=[]
for r in runs:
  if r['event']!='pull_request' or r['conclusion'] in (None,'cancelled'): continue
  if not (T0<=P(r['created_at'])<T1): continue
  tj=[j for j in r['_jobs'] if j['name']=='tests' and j['completed_at']]
  bj=[j for j in r['_jobs'] if j['name']=='Unit tests (build)']
  if not tj: continue
  dur=(P(tj[-1]['completed_at'])-P(r['created_at'])).total_seconds()/60
  compiled=any(j['conclusion'] not in ('skipped',None) for j in bj)
  (pr if compiled else prdocs).append(dur)
out['pr_compila']=dict(n=len(pr),p50=pct(pr,.5),p90=pct(pr,.9),max=round(max(pr),1))
out['pr_docs']=dict(n=len(prdocs),p50=pct(prdocs,.5),p90=pct(prdocs,.9))
# PR jornada vs noche
def bucket(r): return 7<= (P(r['created_at'])+L).hour <21
# push runs
pushes=[r for r in runs if r['event']=='push' and T0<=P(r['created_at'])<T1]
out['push_runs']=len(pushes); out['push_compila']=sum(1 for r in pushes if any(j['name']=='Unit tests (build)' and j['conclusion'] not in('skipped',None) for j in r['_jobs']))
prs=[r for r in runs if r['event']=='pull_request' and T0<=P(r['created_at'])<T1]
out['pr_runs']=len(prs); out['pr_cancelados']=sum(1 for r in prs if r['conclusion']=='cancelled')
# nocturna: hora fin Lima
noct=[]
for r in runs:
  if r['event']=='workflow_dispatch':
    js=[j for j in r['_jobs'] if j['completed_at'] and 'xcode-27' in (j['labels'] or [])]
    if js: noct.append(((P(r['created_at'])+L).strftime('%d-%m %H:%M'),(max(P(j['completed_at']) for j in js)+L).strftime('%d-%m %H:%M')))
out['nocturnas']=noct
# build: duración en PR con y sin caché? paso "Restaurar caché"
json.dump(out,open('cifras.json','w'),indent=1,default=str); print(json.dumps(out,indent=1,default=str))
