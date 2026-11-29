import sys, re
from collections import Counter
sys.path.insert(0, sys.argv[1])
import trazas
xml = sys.argv[2]; clave = sys.argv[3]
ms = [(t,p) for t,main,p in trazas.muestras(xml) if main]
c = Counter(); n=0
for t,p in ms:
    texto=" | ".join(p)
    if clave not in texto: continue
    n+=1
    vistos=set()
    for f in p:
        f2=re.sub(r"\(.*","",f)[:110]
        if f2 in vistos: continue
        vistos.add(f2); c[f2]+=1
print("muestras con", clave, n)
for f,k in c.most_common(int(sys.argv[4]) if len(sys.argv)>4 else 45): print(f"{k:5} {f}")
