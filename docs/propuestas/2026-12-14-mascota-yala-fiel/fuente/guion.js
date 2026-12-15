{
const $=s=>document.querySelector(s);
const DEC=[...document.querySelectorAll(".pick")].map(p=>({id:p.dataset.dec,rec:p.dataset.rec,t:p.dataset.t}));
const elec={};
const st=t=>{$("#st").textContent=t;};
function cuenta(){const n=DEC.filter(d=>elec[d.id]).length;$("#cuenta").textContent=`${n} de ${DEC.length} respondidas`;}
function marca(id,k){const r=[...document.querySelectorAll(`input[name="r-${id}"]`)].find(x=>x.value===k);if(r){r.checked=true;elec[id]=k;}}
document.querySelectorAll(".pick input[type=radio]").forEach(r=>r.addEventListener("change",()=>{elec[r.name.slice(2)]=r.value;cuenta();st("Falta guardar.");}));
document.querySelectorAll(".pick textarea").forEach(t=>t.addEventListener("input",()=>st("Falta guardar.")));
$("#chk-rm").addEventListener("change",e=>document.body.classList.toggle("rm",e.target.checked));
cuenta();
let db=null;
$("#allrec").addEventListener("click",()=>{DEC.forEach(d=>marca(d.id,d.rec));cuenta();st("Marcado «Se ve bien» y las recomendadas. Falta guardar.");});
$("#save").addEventListener("click",async()=>{
 if(!db){st("Para guardar, ábrelo en claude.ai con tu cuenta.");return;}
 const ids=DEC.filter(d=>elec[d.id]||($("#n-"+d.id).value||"").trim());
 if(!ids.length){st("Responde al menos un punto.");return;}
 st("Guardando…");let ok=0;
 for(const d of ids){try{await db.doc("decisiones/"+d.id).set({opcion:elec[d.id]||"",nota:($("#n-"+d.id).value||"").slice(0,600),cuando:new Date().toISOString()});ok++;}catch(e){}}
 st(ok===ids.length?`Guardado: ${ok} de ${DEC.length}. Frank lo lee desde aquí.`:ok?`Se guardaron ${ok} de ${ids.length}. Vuelve a intentar.`:"No se pudo guardar. Solo el dueño puede guardar.");
});
if(!(window.claude&&window.claude.use)){st("Para guardar, ábrelo en claude.ai con tu cuenta.");}
else{
 const tm=setTimeout(()=>st("No se pudo leer lo guardado; puedes guardar igual."),10000);
 window.claude.use("db").then(d=>{db=d;
  if(!db){clearTimeout(tm);st("Para guardar, ábrelo en claude.ai con tu cuenta.");return;}
  db.collection("decisiones").get().then(q=>{clearTimeout(tm);let n=0;
   q.docs.forEach(s=>{const v=s.data();if(!DEC.some(x=>x.id===s.id))return;if(v.opcion){marca(s.id,String(v.opcion));n++;}
    const ta=$("#n-"+s.id);if(ta)ta.value=String(v.nota||"");});
   cuenta();st(n?`Ya hay ${n} respuestas guardadas. Puedes cambiarlas.`:"Aún no hay nada guardado.");
  }).catch(()=>{clearTimeout(tm);st("No se pudo leer lo guardado; puedes guardar igual.");});
 }).catch(()=>{clearTimeout(tm);st("Para guardar, ábrelo en claude.ai con tu cuenta.");});
}
}
