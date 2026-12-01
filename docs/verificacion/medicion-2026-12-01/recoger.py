import json,subprocess,sys,os
from concurrent.futures import ThreadPoolExecutor
S=sys.argv[1]; runs=json.load(open(S+'/runs.json'))
def api(p):
    out=subprocess.run(['gh','api','--paginate',p],capture_output=True,text=True)
    if out.returncode: return None
    # paginate concatenates JSON docs
    txt=out.stdout; dec=json.JSONDecoder(); i=0; docs=[]
    while i<len(txt):
        while i<len(txt) and txt[i].isspace(): i+=1
        if i>=len(txt): break
        d,i=dec.raw_decode(txt,i); docs.append(d)
    return docs
def una(r):
    rid=r['databaseId']; f=f'{S}/run-{rid}.json'
    if os.path.exists(f): return
    docs=api(f'repos/jur211296/Yala/actions/runs/{rid}/jobs?per_page=100&filter=latest')
    if docs is None: print('fallo',rid); return
    jobs=[j for d in docs for j in d['jobs']]
    res=[]
    for j in jobs:
        e={k:j.get(k) for k in ('name','conclusion','started_at','completed_at','labels','runner_name')}
        if j['conclusion'] not in ('skipped',None) and 'xcode-27' in (j.get('labels') or []):
            a=api(f"repos/jur211296/Yala/check-runs/{j['id']}/annotations?per_page=100")
            e['annotations']=[x for d in (a or []) for x in d]
        res.append(e)
    json.dump({'run':r,'jobs':res},open(f,'w'))
with ThreadPoolExecutor(8) as ex: list(ex.map(una,runs))
print('ok')
