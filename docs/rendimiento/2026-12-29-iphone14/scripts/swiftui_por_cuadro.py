import sys, json, subprocess, collections
import xml.etree.ElementTree as ET
from datetime import datetime
tr,marcas,xml,desde,hasta=sys.argv[1:6]
toc=ET.fromstring(subprocess.run(["xcrun","xctrace","export","--input",tr,"--toc"],capture_output=True,text=True).stdout)
t0=datetime.fromisoformat(toc.find(".//start-date").text).timestamp()
m={x['evento']:x['t']-t0 for x in json.load(open(marcas))}
a,b=m[desde]*1e9,m[hasta]*1e9
ids={}; n=collections.Counter(); d=collections.Counter(); tot=0; mods=collections.Counter()
def v(e): return ids.get(e.get('ref'),e) if e.get('ref') else e
for ev,e in ET.iterparse(xml):
    if e.get('id'): ids[e.get('id')]=(e.get('fmt'),e.text)
    if e.tag=='row':
        c=list(e); g=lambda x: ids[x.get('ref')] if x.get('ref') else (x.get('fmt'),x.text)
        t=float(g(c[0])[1])
        if a<=t<=b:
            du=float(g(c[1])[1])/1e6; k=(g(c[5])[0] or '')[:150]; w=(g(c[9])[0] or '')[:60]
            n[(k,w)]+=1; d[(k,w)]+=du; tot+=1
        e.clear()
print('ventana s',round((b-a)/1e9,1),'actualizaciones',tot,'ms',round(sum(d.values())))
for k,x in n.most_common(32): print('%6d %7.1f ms  %s · %s'%(x,d[k],*k))
print('--- por tiempo')
for k,x in d.most_common(22): print('%7.1f ms %6d  %s · %s'%(x,n[k],*k))

g=sum(x for (k,w),x in n.items() if 'Glass' in k or 'Glass' in w); gd=sum(x for (k,w),x in d.items() if 'Glass' in k or 'Glass' in w)
print('vidrio:',g,'de',tot,'actualizaciones,',round(gd),'ms de',round(sum(d.values())))
