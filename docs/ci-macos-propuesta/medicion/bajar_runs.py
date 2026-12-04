import json, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
def api(path):
    out = subprocess.run(["gh","api",path],capture_output=True,text=True)
    if out.returncode: print(out.stderr[:200], file=sys.stderr); return None
    return json.loads(out.stdout)
runs=[]
for page in range(1,9):
    d=api(f"repos/jur211296/Yala/actions/workflows/qa.yml/runs?per_page=100&page={page}&created=>=2026-11-24")
    if not d or not d['workflow_runs']: break
    runs+=d['workflow_runs']
print(len(runs), file=sys.stderr)
def jobs(r):
    d=api(f"repos/jur211296/Yala/actions/runs/{r['id']}/jobs?per_page=100&filter=all")
    return d['jobs'] if d else []
with ThreadPoolExecutor(8) as ex:
    js=list(ex.map(jobs,runs))
keep=('id','name','status','conclusion','created_at','started_at','completed_at','labels','runner_name','run_attempt','steps')
for r,j in zip(runs,js):
    r['_jobs']=[{k:x.get(k) for k in keep} for x in j]
json.dump([{k:r.get(k) for k in ('id','event','status','conclusion','created_at','updated_at','head_branch','head_sha','run_attempt','_jobs','pull_requests')} for r in runs],open('runs.json','w'))
