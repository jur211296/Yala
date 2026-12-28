// Estadísticas (Resumen, Tendencias, Distribución) y Reportes (Comparativa, Flujo de caja). Siguen las vistas de la app 2.4:
// InsightsTabView, TrendsTabView, CategoriesTabView con su Sankey, FinancialReportView y CashFlowTableView.
const SG = Object.keys(ANT).filter((c) => c !== "Ingresos");
const MESN = ["jul", "ago", "set", "oct", "nov", "dic"];
const actSub = (s) => Math.abs(suma(TX.filter((t) => t.sub === s), (t) => t.imp));
const actCat = (c) => Math.abs(suma(TX.filter((t) => t.cat === c), (t) => t.imp));
const antCat = (c, i) => suma(Object.values(ANT[c]), (x) => x[i]);
const totAnt = (i) => suma(SG, (c) => antCat(c, i));
const pct = (a, b) => (b ? Math.round(((a - b) / b) * 100) : null);
const lapso = () => (S.contra === "mes" ? "noviembre" : "diciembre de 2025");
const ci = () => (S.contra === "mes" ? 0 : 1);
/** El cambio de una fila. Un gasto que sube va en ámbar y uno que baja en turquesa; siempre con su flecha y su signo. */
const cambio = (a, b, ing) => {
  const p = pct(a, b), d = a - b;
  if (!b && !a) return `<span class="cam">sin cambio</span>`;
  if (!b) return `<span class="cam">nuevo</span>`;
  if (!p) return `<span class="cam">igual</span>`;
  return `<span class="cam ${d > 0 === !!ing ? "bien" : "ojo"}">${ico(d > 0 ? "sube" : "baja")}${Math.abs(p)} %</span>`;
};
/** Seis meses en barras chicas, con el actual en índigo. */
const seis = (h) => { const m = Math.max(...h, 1); return `<span class="seis" aria-hidden="true">${h.map((v, i) => `<i class="${i === h.length - 1 ? "a" : ""}" style="height:${v ? Math.max(8, (v / m) * 100) : 3}%"></i>`).join("")}</span>`; };
const chips = (ops, val, a, t) => `<div class="chips" role="group" aria-label="${t}">${ops.map(([k, n]) => `<button type="button" aria-pressed="${k === val}" data-a="${a}:${k}">${n}</button>`).join("")}</div>`;
const contra = () => chips([["mes", "Con noviembre"], ["anio", "Con diciembre de 2025"]], S.contra, "contra", "Comparar");

// ───── Reportes › Comparativa
const arbol = () => {
  const i = ci(), h = (c) => [...HIST[c], actCat(c)];
  const ing = { id: "in", n: "Ingresos", ing: 1, a: totI(), b: antCat("Ingresos", i), h: h("Ingresos"), hijos: Object.keys(ANT.Ingresos).map((s) => ({ id: "s" + s, n: s, ing: 1, a: actSub(s), b: ANT.Ingresos[s][i], q: s, ic: s === "Bonos" ? "regalo" : "sueldo", c: "#22C55E" })) };
  const g = { id: "ga", n: "Gastos", a: totG(), b: totAnt(i), h: MESES.map((m) => m[2]).concat(totG()) };
  if (S.nivel === "cat") g.hijos = SG.map((c) => ({ id: "c" + c, n: c, a: actCat(c), b: antCat(c, i), h: h(c), ic: CAT[c][0], c: CAT[c][1], q: c, hijos: [...new Set([...Object.keys(ANT[c]), ...TX.filter((t) => t.cat === c).map((t) => t.sub)])].map((s) => ({ id: "s" + s, n: s, a: actSub(s), b: (ANT[c][s] || [0, 0])[i], q: s, ic: ICO_SUB[s] || CAT[c][0], c: CAT[c][1] })) }));
  if (S.nivel === "nec") g.hijos = Object.keys(NEC).map((k) => ({ id: "n" + k, n: k, a: -suma(gastos().filter((t) => t.nec === k), (t) => t.imp), b: NEC[k][1 + i], nec: k })).map((x) => ({ ...x, h: [...NEC[x.nec][0], x.a] }));
  if (S.nivel === "cta") g.hijos = CUENTAS.filter((c) => CTAH[c.id]).map((c) => ({ id: "t" + c.id, n: c.n, a: -suma(gastos().filter((t) => t.cta === c.id), (t) => t.imp), b: CTAH[c.id][1 + i], ic: c.ico, c: c.c, cta: c.id })).map((x) => ({ ...x, h: [...CTAH[x.cta][0], x.a] }));
  const ord = (l) => l?.sort((x, y) => y.a - x.a || y.b - x.b).forEach((x) => ord(x.hijos));
  ord(ing.hijos); ord(g.hijos);
  return [ing, g];
};
const filaC = (x, niv) => {
  const ab = S.abre[x.id], h = x.hijos?.length, d = x.a - x.b, acc = h ? `abre:${x.id}` : x.cta ? `cta:${x.cta}` : x.q ? `veren:${x.q}` : "";
  const nom = `${h ? `<span class="fl ${ab ? "ab" : ""}">${ico("der")}</span>` : `<span class="fl"></span>`}${x.nec ? `<span class="pn n-${x.nec[0]}"></span>` : x.ic ? disco(x.ic, x.c, "peq") : ""}<span>${esc(x.n)}</span>`;
  return `<tr class="nv${niv}"><th scope="row">${acc ? `<button type="button" data-a="${acc}" ${h ? `aria-expanded="${!!ab}"` : `title="Ver en Registros"`}>${nom}</button>` : `<span class="fijo">${nom}</span>`}</th><td class="c-s">${x.h ? seis(x.h) : ""}</td><td>${M(x.a)}</td><td class="c-a">${M(x.b)}</td><td class="c-d">${Math.abs(d) < 0.5 ? `<span class="m">${S.montos ? "0" : "••••"}</span>` : M(d, { mas: 1 })}</td><td class="c-p">${cambio(x.a, x.b, x.ing)}</td></tr>${h && ab ? x.hijos.map((y) => filaC(y, niv + 1)).join("") : ""}`;
};
const kpi = (t, v, a, b, ing, h, fmt) => `<div class="t kpi"><span class="rot">${t}</span><div>${v}${h ? seis(h) : ""}</div><p>${cambio(a, b, ing)} <span>antes ${fmt ? fmt(b) : Mt(b)}</span></p></div>`;
const mueve = () => {
  const l = SG.map((c) => [c, actCat(c) - antCat(c, ci())]).filter((x) => Math.abs(x[1]) >= 1).sort((a, b) => b[1] - a[1]), m = Math.max(...l.map((x) => Math.abs(x[1])));
  return `<div class="mueve">${l.map(([c, d]) => `<button type="button" data-a="veren:${c}">${disco(CAT[c][0], CAT[c][1], "peq")}<span>${c}</span><span class="dv"><i class="${d > 0 ? "sube" : "baja"}" style="width:${(Math.abs(d) / m) * 50}%"></i></span>${M(d, { mas: 1 })}</button>`).join("")}</div><p class="ley"><span class="l-b">Gastaste menos</span><span class="l-s2">Gastaste más</span></p>`;
};
const frase = () => {
  const d = totG() - totAnt(ci()), l = SG.map((c) => [c, actCat(c) - antCat(c, ci())]).sort((a, b) => b[1] - a[1]), s = l[0], b = l[l.length - 1];
  return `<b>Gastaste ${Mt(d)} ${d > 0 ? "más" : "menos"} que en ${lapso()}.</b> ${s[1] > 1 ? `Lo que más subió fue ${s[0]}, con ${Mt(s[1])}.` : ""} ${b[1] < -1 ? `Lo que más bajó fue ${b[0]}, con ${Mt(b[1])}.` : ""}`;
};
const comparativa = () => {
  const i = ci(), g = totG(), n = totI(), gb = totAnt(i), nb = antCat("Ingresos", i), ah = Math.round(((n - g) / n) * 100), ahb = Math.round(((nb - gb) / nb) * 100), T = arbol();
  return `<div class="frase"><h2>Del 1 al 28 de diciembre, comparado con ${S.contra === "mes" ? "el 1 al 28 de noviembre" : "los mismos días de 2025"}</h2>${contra()}</div>
<div class="kpis">${kpi("Ingresos", M(n, { k: "medio" }), n, nb, 1, T[0].h)}${kpi("Gastos", M(g, { k: "medio" }), g, gb, 0, T[1].h)}${kpi("Te quedó", M(n - g, { k: "medio" }), n - g, nb - gb, 1, MESES.map((m) => m[1] - m[2]).concat(n - g))}<div class="t kpi"><span class="rot">Guardaste de lo que entró</span><div><span class="m medio">${ah} %</span></div><p>${ah === ahb ? `<span class="cam">igual</span>` : `<span class="cam ${ah > ahb ? "bien" : "ojo"}">${ico(ah > ahb ? "sube" : "baja")}${Math.abs(ah - ahb)} puntos</span>`} <span>antes ${ahb} %</span></p></div></div>
<div class="par con med">${tarj("Qué movió tu gasto", "", mueve())}<div class="col">${dice("reposo", frase(), `<button type="button" class="ir" data-a="ir:ia">Pregúntale a Yala IA${ico("der")}</button>`)}${tarj("Lo que más cambió", "", `<div class="lista">${Object.entries(ANT).filter(([c]) => c !== "Ingresos").flatMap(([, s]) => Object.keys(s)).map((s) => { const c = SG.find((x) => ANT[x][s]); return [s, actSub(s) - ANT[c][s][i], c]; }).sort((a, b) => Math.abs(b[1]) - Math.abs(a[1])).slice(0, 3).map(([s, d, c]) => `<button type="button" class="fila" data-a="veren:${s}">${disco(ICO_SUB[s] || CAT[c][0], CAT[c][1])}<span class="f-n"><b>${s}</b><small>${Mt(ANT[c][s][i])} → ${Mt(actSub(s))}</small></span>${M(d, { mas: 1 })}</button>`).join("")}</div>`)}</div></div>
<section class="t tab"><header><h2>El detalle</h2>${chips([["cat", "Categoría"], ["nec", "Necesidad"], ["cta", "Cuenta"]], S.nivel, "nivel", "Desglosar por")}${S.nivel === "cat" ? `<button type="button" class="ir" data-a="abretodo">${S.abre.cHogar && S.abre.cAlimentación && S.abre.cTransporte ? "Plegar todo" : "Abrir todo"}</button>` : ""}</header><div class="desl"><table class="comp"><thead><tr><th scope="col">Nombre</th><th scope="col" class="c-s">6 meses</th><th scope="col">Diciembre</th><th scope="col" class="c-a">${S.contra === "mes" ? "Noviembre" : "Dic 2025"}</th><th scope="col" class="c-d">Diferencia</th><th scope="col" class="c-p">Cambio</th></tr></thead><tbody>${T.map((x) => filaC(x, 0)).join("")}</tbody><tfoot><tr><th scope="row"><span class="fijo"><span class="fl"></span>Te quedó</span></th><td class="c-s"></td><td>${M(n - g)}</td><td class="c-a">${M(nb - gb)}</td><td class="c-d">${M(n - g - nb + gb, { mas: 1 })}</td><td class="c-p">${cambio(n - g, nb - gb, 1)}</td></tr></tfoot></table></div></section>`;
};

// ───── Reportes › Flujo de caja: lo real hasta hoy y lo estimado con el plan
const FM = [["oct", "Octubre", 10], ["nov", "Noviembre", 11], ["dic", "Diciembre", 12], ["ene", "Enero", 1], ["feb", "Febrero", 2], ["mar", "Marzo", 3], ["abr", "Abril", 4], ["may", "Mayo", 5]];
const flujo = () => {
  const falta = PAGOS.filter((p) => p.m === 12 && !S.visto["pg" + p.d]), fc = { Spotify: "Suscripciones", Gimnasio: "Salud" };
  let ini = saldo() - totI() + totG() - (5200 - 3560) - (5200 - 3260);
  return FM.map(([k, n, m], i) => {
    const r = { k, n, m, i, ini, tipo: i < 2 ? "real" : i === 2 ? "hoy" : "est", ent: 0, fent: 0, sal: 0, fsal: 0, cat: {} };
    SG.forEach((c) => {
      const plan = PLAN_MES[m]?.[c] ?? PLAN[c];
      if (i < 2) r.cat[c] = { real: HIST[c][3 + i], falta: 0, plan: null };
      else if (i === 2) r.cat[c] = { real: actCat(c), falta: suma(falta.filter((p) => fc[p.n] === c), (p) => p.imp), plan };
      else r.cat[c] = { real: 0, falta: plan, plan };
    });
    if (i < 3) r.ent = i === 2 ? totI() : 5200; else r.fent = 5200;
    r.sal = suma(SG, (c) => r.cat[c].real); r.fsal = suma(SG, (c) => r.cat[c].falta);
    r.disp = r.ent + r.fent - r.sal - r.fsal; r.fin = ini + r.disp; ini = r.fin;
    return r;
  });
};
const cascada = (f) => {
  const p = [["Empezaste con", 0, f.ini, "base"], ["Entró", f.ini, f.ent, "ent"], ["Falta entrar", f.ini + f.ent, f.fent, "ent est"], ["Salió", f.ini + f.ent + f.fent - f.sal, f.sal, "sal"], ["Falta salir", f.ini + f.ent + f.fent - f.sal - f.fsal, f.fsal, "sal est"], [f.tipo === "real" ? "Terminaste con" : "Terminas con", 0, f.fin, "base fin"]].filter((x) => x[2] > 0.5);
  const max = Math.max(...p.map((x) => x[1] + x[2]));
  return `<div class="casc">${p.map(([t, a, v, k]) => `<div class="${k}"><span>${t}${k.includes("est") ? `<small>estimado</small>` : ""}</span><span class="pista"><i style="left:${(a / max) * 100}%;width:${Math.max(0.6, (v / max) * 100)}%"></i></span>${M(k.startsWith("sal") ? -v : v, { mas: k.startsWith("ent") })}</div>`).join("")}</div>`;
};
const realPlan = (f) => {
  const l = SG.map((c) => [c, f.cat[c]]).map(([c, x]) => [c, x, x.real + x.falta]).filter((x) => x[2] > 0 || x[1].plan).sort((a, b) => b[2] - a[2]), m = Math.max(...l.map(([, x, t]) => Math.max(t, x.plan || 0)));
  return `<div class="rp">${l.map(([c, x, t]) => { const dif = x.plan === null ? 0 : t - x.plan, txt = f.tipo === "real" ? "" : f.tipo === "est" ? "Estimado" : dif > 0.5 ? `Te pasaste por ${Mt(dif, 2)}` : x.falta ? `Faltan ${Mt(x.falta, 2)}` : dif > -0.5 ? "Justo lo planeado" : `Te quedan ${Mt(dif, 2)}`; return `<div>${disco(CAT[c][0], CAT[c][1], "peq")}<span class="f-n"><b>${c}</b></span><small class="${dif > 0.5 && f.tipo === "hoy" ? "paso" : ""}">${txt}</small>${M(f.tipo === "hoy" ? x.real : t)}<span class="rb"><i class="r" style="width:${(x.real / m) * 100}%"></i>${x.falta ? `<i class="f" style="width:${(x.falta / m) * 100}%"></i>` : ""}${x.plan && f.tipo === "hoy" ? `<b style="left:${(x.plan / m) * 100}%"></b>` : ""}</span></div>`; }).join("")}</div>${f.tipo === "hoy" ? `<p class="ley"><span class="l-s">Real</span><span class="l-f">Falta salir</span><span class="l-r">Lo que planeaste</span></p>` : ""}`;
};
const flujoCaja = () => {
  const F = flujo(), f = F.find((x) => x.k === S.mesf), hoyF = F[2], ult = F[F.length - 1], min = F.slice(2).reduce((a, x) => (x.disp < a.disp ? x : a)), planD = suma(SG, (c) => hoyF.cat[c].plan), cel = (v, r, k = "") => `<td class="${r.tipo} ${r.k === S.mesf ? "sel" : ""} ${k}">${S.montos ? (Math.abs(v) < 0.5 ? "0" : (v < 0 ? "−" : "") + nf(v, 0)) : "••••"}</td>`;
  const fil = (t, fn, k = "", ic = "") => `<tr class="${k}"><th scope="row">${ic}${t}</th>${F.map((r) => cel(fn(r), r, fn(r) < -0.5 ? "neg" : "")).join("")}</tr>`;
  return `<div class="frase"><div><span class="rot">En mayo tendrías</span>${M(ult.fin, { k: "hero" }).replace('class="m', 'class="m aprox')}<p class="sub2">Con tu plan y lo que ya registraste. Hoy tienes ${Mt(saldo(), 2)}.</p></div>${btn("Ajustar mi plan", "aviso:Se abre tu plan de flujo de caja, igual que en el iPhone.", "", "filtros")}</div>
<section class="t fl"><header><h2>Tu saldo al cierre de cada mes</h2><p class="ley"><span class="l-li">Real</span><span class="l-le">Estimado</span></p></header><div class="desl"><div class="ancho"><div class="g" data-g="saldos" style="height:190px" role="img" aria-label="Saldo al cierre de cada mes, de octubre a mayo"></div><div class="caps">${F.map((r) => `<button type="button" data-a="mesf:${r.k}" aria-pressed="${r.k === S.mesf}"><span>${r.k}${r.m < 6 ? " 27" : " 26"}</span><b>${S.montos ? (r.disp < 0 ? "−" : "+") + nf(r.disp, 0) : "••••"}</b></button>`).join("")}</div></div></div></section>
<div class="dos ig"><section class="t"><header><h2>${f.n}</h2>${f.tipo === "hoy" ? `<span class="pil">Este mes</span>` : f.tipo === "est" ? `<span class="pil e">Estimado</span>` : ""}</header>${cascada(f)}${f.tipo === "hoy" ? `<p class="pie">Llevas el ${Math.round((hoyF.sal / planD) * 100)} % de lo que planeaste gastar.</p>` : NOTA_MES[f.m] ? `<p class="pie">${NOTA_MES[f.m]}</p>` : ""}</section>${tarj(f.tipo === "real" ? "En qué salió" : f.tipo === "est" ? "Lo que saldría" : "Real y estimado", "", realPlan(f))}</div>
${dice("reposo", `<b>Todos los meses te queda algo.</b> El más ajustado es ${min.n.toLowerCase()}, con ${Mt(min.disp)}.${min.m === 2 ? " Ese mes pagas el seguro del auto." : ""}`)}
<section class="t tab"><header><h2>Mes a mes</h2><small class="apu">En soles. Toca un mes para abrirlo arriba.</small></header><div class="desl"><table class="mam"><thead><tr><th scope="col">Línea</th>${F.map((r) => `<th scope="col" class="${r.tipo} ${r.k === S.mesf ? "sel" : ""}"><button type="button" data-a="mesf:${r.k}">${r.k}${r.tipo === "est" ? "<small>est.</small>" : r.tipo === "hoy" ? "<small>hoy</small>" : ""}</button></th>`).join("")}</tr></thead><tbody>${fil("Ingresos", (r) => r.ent + r.fent, "gru")}${fil("Gastos", (r) => r.sal + r.fsal, "gru")}${SG.map((c) => fil(c, (r) => r.cat[c].real + r.cat[c].falta, "", disco(CAT[c][0], CAT[c][1], "peq"))).join("")}${fil("Disponible", (r) => r.disp, "gru")}${fil("Acumulado", (r) => r.fin, "gru fin")}</tbody></table></div></section>`;
};
const reportes = () => {
  if (S.estado === "nueva") return `${cab("Reportes")}<div class="t alto">${vacio("ayuda", "Tu primer reporte sale con tu primer mes", "Registra lo de este mes y aquí lo comparas con el siguiente.", btn("Registrar un gasto", "hoja", "fuerte"))}</div>`;
  return `${cab("Reportes", btn("Exportar", "aviso:Se descarga el archivo de este reporte, igual que hoy.", "", "descargar"))}${seg([["comparativa", "Comparativa", "tabla"], ["flujo", "Flujo de caja", "cambio"]], S.rep, "rep")}${S.rep === "comparativa" ? comparativa() : flujoCaja()}`;
};

// ───── Estadísticas
const franjaSalud = () => `<section class="t salud"><header><h2>Tu salud financiera</h2></header><div class="sal">${anillo(86)}<p><b>Vas bien.</b> Lo que más la baja: Presupuestos.</p></div><div class="partes">${[["Presupuestos", 71], ["Ritmo", 92], ["Compromisos", 100], ["Lo que te queda", 81]].map(([t, v]) => `<div><span>${t}</span><b>${v}</b><span class="barra ${v < 75 ? "cerca" : ""}"><span style="width:${v}%"></span></span></div>`).join("")}</div></section>`;
const hormigas = () => {
  const l = Object.entries(gastos().filter((t) => t.imp >= -25).reduce((a, t) => { (a[t.sub] ||= []).push(-t.imp); return a; }, {})).filter((x) => x[1].length > 1).sort((a, b) => suma(b[1]) - suma(a[1])), tt = suma(l, (x) => suma(x[1])), nn = suma(l, (x) => x[1].length);
  return tarj("Gastos hormiga", ir("Ver compras", "veren:" + (l[0]?.[0] || "Café")), `<div class="cifra">${M(tt, { k: "grande" })}<p>en ${nn} compras pequeñas</p></div><div class="lista horm">${l.map(([s, v]) => { const t = TX.find((x) => x.sub === s); return `<div class="lin">${disco(icoT(t), colT(t), "peq")}<span class="f-n"><b>${s}</b></span><small>${v.length} veces</small>${M(suma(v))}</div>`; }).join("")}</div><p class="apu">Compras de hasta S/ 25 que repites en el mes.</p>`);
};
const decidir = () => {
  const p = PRES.map((x) => [x, estadoP(x)]).filter((x) => x[1].e !== "bien").sort((a, b) => b[1].r - a[1].r)[0], sm = PAGOS.filter((x) => x.m === 12 && !S.visto["pg" + x.d]);
  return `<section class="deci"><h2>Para decidir hoy</h2><div class="dos">${p ? dice(p[1].e === "paso" ? "presupuestoPasado" : "ayuda", `<b>${p[0].n} ${p[1].e === "paso" ? `pasó por ${Mt(p[1].u - p[0].tope, 2)}` : `va al ${Math.round(p[1].r * 100)} %`}.</b> Quedan 3 días de diciembre.`, `<button type="button" class="ir" data-a="pres:${p[0].id}">Ver presupuesto${ico("der")}</button>`) : ""}${sm.length ? dice("reposo", `<b>${sm.length === 1 ? "Vence 1 pago" : `Vencen ${sm.length} pagos`} antes de fin de mes.</b> Suman ${Mt(suma(sm, (x) => x.imp), 2)}.`, `<button type="button" class="ir" data-a="plan:pagos">Ver pagos${ico("der")}</button>`) : ""}</div></section>`;
};
const resumen = () => {
  const g = totG(), may = gastos().reduce((a, t) => (t.imp < a.imp ? t : a)), pc = porCat();
  return `<div class="kpis">${[["Te queda", M(totI() - g, { k: "medio" }), "de lo que entró este mes"], ["Promedio diario", M(g / HOY, { k: "medio" }), "en 28 días"], ["Mayor gasto", M(-may.imp, { k: "medio" }), esc(may.n)], ["Suscripciones", M(68.8, { k: "medio" }), "Netflix y Spotify, al mes"]].map(([t, v, p]) => `<div class="t kpi"><span class="rot">${t}</span><div>${v}</div><p><span>${p}</span></p></div>`).join("")}</div>${decidir()}<div class="par con med"><div class="col">${tarj("Dónde gastaste más", `<small class="apu">Frente a noviembre, al día 28</small>`, `<div class="lista cats">${pc.slice(0, 8).map(([c, v]) => `<button type="button" class="cat" data-a="veren:${c}">${disco(CAT[c][0], CAT[c][1])}<span>${c}</span>${cambio(v, antCat(c, 0))}${M(v)}${barra(v / pc[0][1], "", CAT[c][1])}</button>`).join("")}</div>`)}</div><div class="col">${franjaSalud()}${hormigas()}</div></div>`;
};
const calor = () => {
  const v = Array.from({ length: 31 }, (_, i) => -suma(gastos().filter((t) => t.dia === i + 1), (t) => t.imp)), n = (x) => (!x ? 0 : x < 30 ? 1 : x < 100 ? 2 : x < 250 ? 3 : 4);
  return `<div class="calor">${["L", "M", "M", "J", "V", "S", "D"].map((d) => `<span class="cd">${d}</span>`).join("")}<span></span>${v.map((x, i) => `<button type="button" class="k${n(x)} ${i + 1 === HOY ? "hoy" : ""}" ${i >= HOY ? "disabled" : ""} ${x ? `data-a="diaver:${i + 1}"` : "tabindex=-1"} title="${i + 1} de diciembre: ${x ? Mt(x, 2) : "sin gastos"}"><b>${i + 1}</b>${x ? `<small>${S.montos ? nf(x, 0) : "••"}</small>` : ""}</button>`).join("")}</div><p class="apu escala">Menos <i class="k1"></i><i class="k2"></i><i class="k3"></i><i class="k4"></i> más</p>`;
};
const tendencias = () => {
  const g = totG(), mt = { saldo: ["Tu saldo", M(saldo(), { k: "grande" }), "Empezaste diciembre con " + Mt(saldo() - totI() + g, 2)], salidas: ["Lo que salió", M(g, { k: "grande" }), compara()], entradas: ["Lo que entró", M(totI(), { k: "grande" }), "El sueldo el 1 y la gratificación el 15"] }[S.met];
  return `<section class="t"><header><h2>${mt[0]}</h2>${chips([["saldo", "Saldo"], ["entradas", "Entradas"], ["salidas", "Salidas"]], S.met, "met", "Qué ver")}</header><div class="cifra">${mt[1]}<p>${mt[2]}</p></div><div class="g" data-g="linea" data-m="${S.met}" style="height:260px" role="img" aria-label="${mt[0]} por día, comparado con noviembre"></div></section>
<div class="dos ig">${tarj("Entradas y salidas", "", `${ley()}<div class="g" data-g="meses" style="height:282px" role="img" aria-label="Entradas y salidas de julio a diciembre"></div>`)}${tarj("Día a día", "", calor())}</div>
<div class="dos ig">${tarj("Gasto por día de la semana", "", `<p class="apu">Promedio de diciembre, sin contar el alquiler</p><div class="g" data-g="semana" style="height:210px" role="img" aria-label="Gasto promedio por día de la semana"></div>`)}${tarj("Necesidades por mes", "", `<div class="g" data-g="necmes" style="height:210px" role="img" aria-label="Gasto por necesidad de julio a diciembre"></div><p class="necl">${["Esencial", "Prioritaria", "Opcional"].map((x) => nec(x)).join("")}</p>`)}</div>`;
};
const ETQ = { Casa: ["Alquiler", "Luz del Sur", "Movistar"], Navidad: ["Regalos de Navidad", "Plaza Vea"], Trabajo: ["Uber"] };
const etiquetas = () => tarj("Por etiqueta", "", `<div class="lista">${Object.entries(ETQ).map(([e, l]) => [e, TX.filter((t) => l.includes(t.n) && (e !== "Navidad" || t.dia === 24))]).sort((a, b) => suma(a[1], (t) => t.imp) - suma(b[1], (t) => t.imp)).map(([e, l]) => `<div class="lin"><span>${e}<small>${l.length} registros</small></span>${M(-suma(l, (t) => t.imp))}</div>`).join("")}</div>`);
const GRUPOSD = {
  cat: () => porCat().map(([c, v]) => [c, v, CAT[c][0], CAT[c][1], "veren:" + c]),
  sub: () => Object.entries(gastos().reduce((a, t) => ((a[t.sub] = (a[t.sub] || 0) - t.imp), a), {})).map(([s, v]) => { const t = TX.find((x) => x.sub === s); return [s, v, icoT(t), colT(t), "veren:" + s]; }),
  com: () => Object.entries(gastos().reduce((a, t) => ((a[t.n] = (a[t.n] || 0) - t.imp), a), {})).map(([s, v]) => { const t = TX.find((x) => x.n === s); return [s, v, icoT(t), colT(t), "veren:" + s]; }),
  cta: () => Object.entries(gastos().reduce((a, t) => ((a[t.cta] = (a[t.cta] || 0) - t.imp), a), {})).map(([k, v]) => [cta(k).n, v, cta(k).ico, cta(k).c, "cta:" + k]),
};
const distribucion = () => {
  const l = GRUPOSD[S.gru]().sort((a, b) => b[1] - a[1]), g = totG(), ver = l.slice(0, 9), ot = suma(l.slice(9), (x) => x[1]);
  return `${tarj("A dónde va tu dinero", "", `<div class="g sank" data-g="sankey" role="img" aria-label="Lo que entró en diciembre y a qué categorías se fue"></div>`)}<div class="par con med"><section class="t"><header><h2>En qué gastaste</h2>${chips([["cat", "Categoría"], ["sub", "Subcategoría"], ["com", "Comercio"], ["cta", "Cuenta"]], S.gru, "gru", "Agrupar por")}</header><div class="lista cats">${ver.map(([n, v, i, c, a]) => `<button type="button" class="cat" data-a="${esc(a)}">${disco(i, c)}<span>${esc(n)}</span><small class="del">${(v / g) * 100 < 1 ? "<1" : Math.round((v / g) * 100)} %</small>${M(v)}${barra(v / l[0][1], "", c)}</button>`).join("")}</div>${ot ? `<p class="apu otros">Y ${l.length - 9} más, por ${Mt(ot, 2)}.</p>` : ""}</section><div class="col">${tarj("Por necesidad", "", apil())}${etiquetas()}${dice("reposo", `<b>El alquiler es el ${Math.round((1500 / g) * 100)} % de tu gasto.</b> Sin contarlo, casi la mitad se va en supermercado.`)}</div></div>`;
};
const estadisticas = () => {
  if (S.estado === "nueva") return `${cab("Estadísticas")}<div class="t alto">${vacio("ayuda", "Todavía no hay nada que medir", "Aquí verás cómo va tu saldo cuando registres tu primer gasto.", btn("Registrar un gasto", "hoja", "fuerte"))}</div>`;
  return `${cab("Estadísticas", mes())}${seg([["resumen", "Resumen", "barras"], ["tendencias", "Tendencias", "linea"], ["distribucion", "Distribución", "torta"]], S.est, "est")}${{ resumen, tendencias, distribucion }[S.est]()}`;
};

// ───── Gráficas propias de estas vistas
const barraV = (x, y0, w, a, c, r = 4) => { r = Math.min(r, a, w / 2); return `<path class="${c}" d="M${x} ${y0}V${y0 - a + r}Q${x} ${y0 - a} ${x + r} ${y0 - a}H${x + w - r}Q${x + w} ${y0 - a} ${x + w} ${y0 - a + r}V${y0}Z"/>`; };
const GRAF = {
  necmes(w, h, n) {
    const ks = Object.keys(NEC), hoy = Object.fromEntries(necs()), ds = MESN.map((m, i) => [m, ...ks.map((k) => (i < 5 ? NEC[k][0][i] : hoy[k]))]), max = Math.max(...ds.map((d) => suma(d.slice(1)))), an = (w - 8) / 6, bw = Math.min(24, an * 0.5), y0 = h - 24, e = (h - 44) / max;
    return { s: `<path class="rej" d="M0 ${y0}H${w}"/>` + ds.map((d, i) => { const x = 4 + an * (i + 0.5) - bw / 2; let y = y0; return ks.map((k, j) => { const a = Math.max(2, d[j + 1] * e - 2), r = `<rect x="${x}" y="${y - a}" width="${bw}" height="${a}" rx="${j === 2 ? 4 : 1}" class="nn n-${k[0]}"/>`; y -= a + 2; return r; }).join("") + `<text class="eje ${i === 5 ? "f" : ""}" x="${x + bw / 2}" y="${h - 6}" text-anchor="middle">${d[0]}</text>`; }).join(""), pts: ds.map((d, i) => ({ x: 4 + an * (i + 0.5), t: `<b>${d[0]}</b>${ks.map((k, j) => `${k} ${Mt(d[j + 1])}`).join("<br>")}` })) };
  },
  saldos(w, h, n) {
    const F = flujo(), an = w / F.length, max = Math.max(...F.map((r) => r.fin)) * 1.12, x = (i) => an * (i + 0.5), y = (v) => h - 8 - ((h - 40) * v) / max, L = (a) => a.map((r, j) => `${j ? "L" : "M"}${x(r.i)} ${y(r.fin)}`).join("");
    const re = F.slice(0, 3), es = F.slice(2), si = F.findIndex((r) => r.k === S.mesf);
    return { s: `<rect class="col-s" x="${an * si + 3}" y="0" width="${an - 6}" height="${h}" rx="12"/><path class="rej" d="M0 ${y(0)}H${w}"/><path class="area" d="${L(F)}L${x(7)} ${y(0)}L${x(0)} ${y(0)}Z"/><path class="act est" d="${L(es)}"/><path class="act" d="${L(re)}"/>${F.map((r) => `<circle class="${r.tipo === "est" ? "pe" : "pto"}" cx="${x(r.i)}" cy="${y(r.fin)}" r="${r.i === si ? 6 : 4.5}"/><text class="rotu ${r.i === si ? "f" : ""}" x="${x(r.i)}" y="${y(r.fin) - 13}" text-anchor="middle">${n(r.fin)}</text>`).join("")}`, pts: F.map((r) => ({ x: x(r.i), t: `<b>${r.n}</b>Entra ${Mt(r.ent + r.fent)}<br>Sale ${Mt(r.sal + r.fsal)}<br>Cierra en ${Mt(r.fin)}` })), clic: (px) => { S.mesf = F[Math.max(0, Math.min(7, Math.floor(px / an)))].k; pinta(); } };
  },
  sankey(w, _, n, el) {
    const ang = w < 620, ing = Object.entries(TX.filter((t) => t.imp > 0).reduce((a, t) => ((a[t.sub] = (a[t.sub] || 0) + t.imp), a), {})).sort((a, b) => b[1] - a[1]), I = totI(), q = Math.max(0, I - totG()), T = Math.max(I, totG());
    const der = [...porCat().map(([c, v]) => [c, v, CAT[c][1], "veren:" + c]), ...(q ? [["Te queda", q, "#0F9BA3", ""]] : [])];
    const k = 330 / T, paso = 24, alt = der.map((d) => Math.max(2, d[1] * k)); let y = 8; const ys = alt.map((a) => { const s = Math.max(a, paso); const r = y + (s - a) / 2; y += s + 6; return r; }), H = y + 4;
    el.style.height = H + "px";
    const rot = ang ? 132 : 200, xi = ang ? 0 : 92, xm = ang ? 0 : Math.round(w * 0.34), xd = w - rot, my = (H - T * k) / 2;
    const cinta = (x1, y1, x2, y2, a, c, a1) => `<path class="cinta" style="fill:${c}" d="M${x1} ${y1}C${(x1 + x2) / 2} ${y1} ${(x1 + x2) / 2} ${y2} ${x2} ${y2}V${y2 + a}C${(x1 + x2) / 2} ${y2 + a} ${(x1 + x2) / 2} ${y1 + a} ${x1} ${y1 + a}Z"${a1}/>`;
    let s = "", yy = my, o = my;
    if (!ang) { const sp = 28, tot = T * k + sp * (ing.length - 1); let yi = (H - tot) / 2; ing.forEach(([nm, v]) => { const a = v * k; s += cinta(xi + 8, yi, xm, yy, a, "#22C55E", ` data-t="${esc(nm)}: ${Mt(v)}"`) + `<rect x="${xi}" y="${yi}" width="8" height="${a}" rx="3" fill="#22C55E"/><text class="rotu f" x="${xi - 12}" y="${yi + a / 2 - 2}" text-anchor="end">${esc(nm)}</text><text class="rotu" x="${xi - 12}" y="${yi + a / 2 + 15}" text-anchor="end">${Mt(v)}</text>`; yi += a + sp; yy += a; }); }
    der.forEach(([nm, v, c], i) => { const a = v * k; s += cinta(xm + 10, o, xd, ys[i], Math.max(a, 1.5), c, ` data-t="${nm}: ${Mt(v)}, ${Math.round((v / I) * 100)} % de lo que entró"`) + `<rect x="${xd}" y="${ys[i]}" width="8" height="${alt[i]}" rx="${Math.min(3, alt[i] / 2)}" fill="${c}"/><text class="rotu f" x="${xd + 18}" y="${ys[i] + alt[i] / 2 + 4.5}">${ang && nm.length > 15 ? nm.slice(0, 13) + "…" : nm}</text>${ang ? "" : `<text class="rotu" x="${w}" y="${ys[i] + alt[i] / 2 + 4.5}" text-anchor="end">${Mt(v)}</text>`}`; o += a; });
    s += `<rect class="nodo" x="${xm}" y="${my}" width="10" height="${T * k}" rx="3"/>`;
    if (!ang) s += `<text class="rotu f" x="${xm + 5}" y="${my - 26}" text-anchor="middle">Entró</text><text class="rotu" x="${xm + 5}" y="${my - 9}" text-anchor="middle">${Mt(I)}</text>`;
    return { s, H, pts: [], cintas: true };
  },
};
