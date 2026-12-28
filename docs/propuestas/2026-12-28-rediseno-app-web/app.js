// El prototipo. Todo sale de datos.js: apruebas un borrador o agregas un registro y cambian los totales de todas las pantallas.
const S = {
  p: "panel", tema: matchMedia("(prefers-color-scheme: dark)").matches ? "oscuro" : "claro", ancho: "escritorio", estado: "datos", montos: true,
  v: { panel: "A", mascota: "A", oscuro: "A", cuentas: "A" },
  plan: "presupuestos", est: "resumen", reg: null, q: "", tipo: "todos", cta: null, pres: "super", grupo: "cusco", gtab: "saldos", band: null,
  borr: BORR(), saldados: {}, chat: [], piensa: false, hoja: null, flota: false, visto: {},
};
if (document.documentElement.dataset.theme) S.tema = document.documentElement.dataset.theme === "dark" ? "oscuro" : "claro";
const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
const nf = (n, d = 2) => Math.abs(n).toLocaleString("en-US", { minimumFractionDigits: d, maximumFractionDigits: d });
/** El monto como en la app: moneda y decimales chicos, la cifra manda. */
const M = (n, o = {}) => {
  const d = o.d || "S/";
  if (!S.montos) return `<span class="m ${o.k || ""}"><i>${d}</i>••••</span>`;
  const [e, c] = nf(n).split(".");
  const sg = n < 0 ? "−" : o.mas && n > 0 ? "+" : "";
  return `<span class="m ${o.k || ""}">${sg}<i>${d}</i>${e}<i>.${c}</i></span>`;
};
const Mt = (n, d = 0) => (S.montos ? `S/\u00a0${nf(n, d)}` : "S/\u00a0••••");
const suma = (a, f = (x) => x) => a.reduce((s, x) => s + f(x), 0);
const gastos = () => TX.filter((t) => t.imp < 0);
const totG = () => -suma(gastos(), (t) => t.imp);
const totI = () => suma(TX.filter((t) => t.imp > 0), (t) => t.imp);
const saldo = () => suma(CUENTAS, (c) => (c.d === "$" ? c.s * TC : c.s));
const cta = (id) => CUENTAS.find((c) => c.id === id);
const DIAS = ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"];
const dsem = (d) => new Date(2026, 11, d).getDay();
const diaT = (d) => (d === HOY ? "Hoy" : d === HOY - 1 ? "Ayer" : `${DIAS[dsem(d)][0].toUpperCase()}${DIAS[dsem(d)].slice(1)} ${d} de diciembre`);
const icoT = (t) => (t.cat ? ICO_SUB[t.sub] || CAT[t.cat][0] : "recibo");
const colT = (t) => (t.cat ? CAT[t.cat][1] : "#8E8E9A");
const disco = (i, c, k = "") => `<span class="disco ${k}" style="--c:${c}">${ico(i)}</span>`;
const usado = (p) => -suma(gastos().filter(p.f), (t) => t.imp);
const estadoP = (p) => { const u = usado(p), r = u / p.tope; return { u, r, e: r > 1 ? "paso" : r >= 0.8 ? "cerca" : "bien" }; };

// ───── Piezas
const btn = (txt, a, k = "", i = "") => `<button type="button" class="b ${k}" data-a="${a}">${i ? ico(i) : ""}<span>${txt}</span></button>`;
const bi = (i, a, t, k = "") => `<button type="button" class="bi ${k}" data-a="${a}" aria-label="${t}" title="${t}">${ico(i)}</button>`;
const tarj = (t, der, cuerpo, k = "") => `<section class="t ${k}">${t ? `<header><h2>${t}</h2>${der || ""}</header>` : ""}${cuerpo}</section>`;
const ir = (txt, a) => `<button type="button" class="ir" data-a="${a}">${txt}${ico("der")}</button>`;
const seg = (ops, val, a) => `<div class="seg" role="tablist">${ops.map(([k, t, i]) => `<button type="button" role="tab" aria-selected="${k === val}" data-a="${a}:${k}">${i ? ico(i) : ""}<span>${t}</span></button>`).join("")}</div>`;
/** «La Gota te dice»: la Gota a la izquierda y su globo con cola. */
const dice = (est, txt, acc = "", lat = "", mov = "saluda") => `<div class="dice">${Gota(est, 56, mov)}<div class="globo"><div class="g-t">${txt}${acc ? `<div class="g-a">${acc}</div>` : ""}</div>${lat}</div></div>`;
const vacio = (est, t, p, acc = "") => `<div class="vacio">${Gota(est, 112, "gesto")}<h2>${t}</h2><p>${p}</p>${acc}</div>`;
const anillo = (n) => `<svg class="anillo" viewBox="0 0 64 64" role="img" aria-label="${n} de 100"><circle cx="32" cy="32" r="27"/><circle class="v" cx="32" cy="32" r="27" pathLength="100" stroke-dasharray="${n} 100"/><text x="32" y="39" text-anchor="middle">${n}</text></svg>`;
const barra = (r, e = "", c = "") => `<span class="barra ${e}"${c ? ` style="--c:${c}"` : ""}><span style="width:${Math.min(100, r > 1 ? 100 / r : r * 100)}%"></span>${r > 1 ? `<span class="extra" style="width:${100 - 100 / r}%"></span>` : ""}</span>`;
const nec = (n) => (n ? `<span class="nec n-${n[0]}">${n}</span>` : "");
const fila = (t, o = {}) => `<button type="button" class="fila ${o.ancha ? "ancha" : ""}" ${o.sel ? 'aria-current="true"' : ""} data-a="${o.a || "reg:" + t.id}">${disco(icoT(t), colT(t))}<span class="f-n"><b>${esc(t.n)}${t.ia ? chispaIA(12) : ""}</b><small>${t.sub || "Sin categoría"} · ${cta(t.cta).n}</small></span>${o.ancha ? `<span class="f-c">${t.sub || "Sin categoría"}</span><span class="f-c">${cta(t.cta).n}</span><span class="f-x">${nec(t.nec)}</span>` : ""}${M(t.imp, { mas: 1, k: t.imp > 0 ? "entra" : "" })}</button>`;
const cab = (t, der = "") => `<div class="cab"><h1>${t}</h1><div class="cab-d">${der}</div></div>`;
const mes = () => `<div class="mes">${bi("izq", "aviso:Aquí se abre noviembre. En esta maqueta solo hay datos de diciembre.", "Mes anterior")}<span>Diciembre</span><button type="button" class="bi" disabled aria-label="Mes siguiente">${ico("der")}</button></div>`;

// ───── Marco: barra lateral, barra de arriba y barra del celular
const NAV = [["panel", "Panel", "panel"], ["bandeja", "Bandeja", "bandeja"], ["registros", "Registros", "lista"], ["planificacion", "Planificación", "plan"], ["grupos", "Grupos", "grupos"], ["estadisticas", "Estadísticas", "barras"], ["reportes", "Reportes", "tabla"]];
const nPend = () => (S.estado === "nueva" ? 0 : S.borr.length);
const lateral = () => `<aside class="lat"><div class="logo" role="img" aria-label="Yala"></div>
<button type="button" class="b fuerte reg" data-a="hoja" title="Registrar">${ico("mas")}<span>Registrar</span></button>
<button type="button" class="buscar" data-a="buscar">${ico("buscar")}<span>Buscar</span><kbd>⌘K</kbd></button>
<nav>${NAV.map(([k, t, i]) => `<button type="button" class="nv" data-a="ir:${k}" title="${t}" ${S.p === k ? 'aria-current="page"' : ""}>${ico(i)}<span>${t}</span>${k === "bandeja" && nPend() && S.estado !== "cargando" ? `<em>${nPend()}</em>` : ""}</button>`).join("")}</nav>
${S.v.cuentas === "A" && S.estado === "datos" ? `<div class="lctas"><h2>Tus cuentas</h2>${CUENTAS.map((c) => `<button type="button" data-a="cta:${c.id}"><span class="pt" style="--c:${c.c}"></span><span>${c.n}</span>${M(c.s, { d: c.d })}</button>`).join("")}</div>` : ""}
<div class="lpie">${S.v.mascota === "A" ? `<button type="button" class="lia" data-a="ir:ia" title="Yala IA" ${S.p === "ia" ? 'aria-current="page"' : ""}>${Gota("reposo", 44, "viva")}<span><b>Yala IA</b><small>¿Qué quieres saber?</small></span></button>` : ""}
<button type="button" class="yo" data-a="aviso:Ajustes sigue este mismo estilo. Está en la pieza 11 del plan."><span class="av">A</span><span>Ana</span>${ico("ajustes")}</button></div></aside>`;
const arriba = () => `<div class="arr"><span class="logo chico" role="img" aria-label="Yala"></span><div class="arr-d">${S.p === "ia" ? "" : `<button type="button" class="garr solo-cel" data-a="ir:ia" aria-label="Yala IA">${Gota("reposo", 48, "viva")}</button>`}${bi(S.montos ? "ojo" : "ojono", "ojo", S.montos ? "Ocultar montos" : "Mostrar montos")}<button type="button" class="bi solo-cel" data-a="ir:bandeja" aria-label="Bandeja">${ico("bandeja")}${nPend() && S.estado !== "cargando" ? `<em>${nPend()}</em>` : ""}</button></div></div>`;
const abajo = () => `<div class="flotc"><button type="button" class="gflot" data-a="ir:ia" aria-label="Yala IA">${Gota("reposo", 60, "viva")}</button><button type="button" class="fab" data-a="hoja" aria-label="Registrar">${ico("mas")}</button></div><nav class="abj">${[["panel", "Panel", "panel"], ["registros", "Registros", "lista"], ["planificacion", "Planes", "plan"], ["grupos", "Grupos", "grupos"], ["mas", "Más", "puntos"]].map(([k, t, i]) => `<button type="button" data-a="ir:${k}" ${S.p === k || (k === "mas" && ["estadisticas", "reportes", "ia", "bandeja"].includes(S.p)) ? 'aria-current="page"' : ""}>${ico(i)}<span>${t}</span></button>`).join("")}</nav>`;

// ───── Panel
const bloqueSaldo = () => `<div class="saldo"><span class="rot">Tu saldo hoy</span>${M(saldo(), { k: "hero" })}<p class="es"><span>${ico("sube", "entra")}Entró ${M(totI())}</span><span>${ico("baja", "sale")}Salió ${M(-totG()).replace("−", "")}</span></p></div>`;
const tira = () => `<div class="tira ${S.v.cuentas === "A" ? "solo-angosto" : ""}">${CUENTAS.map((c) => `<button type="button" data-a="cta:${c.id}">${disco(c.ico, c.c, "cuad")}<span>${c.n}</span>${M(c.s, { d: c.d })}</button>`).join("")}</div>`;
const compara = () => { const d = NOV[HOY - 1] - totG(); return Math.abs(d) < 1 ? "Igual que en noviembre a esta altura" : `<b>${Mt(d)} ${d > 0 ? "menos" : "más"}</b> que en noviembre a esta altura`; };
const pGasto = (k = "") => tarj("Gasto de diciembre", ir("Estadísticas", "ir:estadisticas"), `<div class="cifra">${M(totG(), { k: "grande" })}<p>${compara()}</p></div><div class="g" data-g="linea" style="height:200px" role="img" aria-label="Gasto acumulado por día en diciembre, comparado con noviembre"></div>`, k);
const pSalud = () => dice("reposo", "<b>Tu salud financiera está en 86.</b> Para subirla, intenta guardar algo de lo que entra.", "", anillo(86));
const pRevisar = () => tarj("Por revisar", S.borr.length ? ir("Bandeja", "ir:bandeja") : "", S.borr.length ? `<div class="lista">${S.borr.slice(0, 3).map((b) => `<div class="rev">${disco(b.cat ? icoT(b) : b.ico, colT(b))}<span class="f-n"><b>${b.n}</b><small>${b.cat ? b.de : "Falta la categoría"}</small></span>${M(b.imp)}${b.cat ? bi("ok", "aprobar:" + b.id, "Guardar " + b.n, "si") : bi("der", "irb:" + b.id, "Completar " + b.n)}</div>`).join("")}</div>` : `<p class="nada">Todo revisado. Lo nuevo llega aquí.</p>`);
const pPagos = () => tarj("Lo que viene", ir("Pagos", "plan:pagos"), `<div class="lista">${PAGOS.slice(0, 4).map((p) => `<div class="prox"><span class="fec"><b>${p.d}</b>${p.m === 12 ? "dic" : "ene"}</span><span class="f-n"><b>${p.n}</b><small>${p.r}</small></span>${M(p.imp)}</div>`).join("")}</div>`);
const pPres = () => tarj("Presupuestos", ir("Ver todos", "plan:presupuestos"), `<div class="lista">${PRES.map((p) => [p, estadoP(p)]).sort((a, b) => b[1].r - a[1].r).slice(0, 3).map(([p, e]) => `<button type="button" class="mini" data-a="pres:${p.id}"><span>${p.n}</span><small class="${e.e}">${e.e === "paso" ? `Te pasaste por ${Mt(e.u - p.tope, 2)}` : `Te quedan ${Mt(p.tope - e.u, 2)}`}</small>${barra(e.r, e.e)}</button>`).join("")}</div>`);
const pUlt = (n, ancha) => tarj("Últimos registros", ir("Ver todos", "ir:registros"), `<div class="lista">${TX.slice(0, n).map((t) => fila(t, { ancha })).join("")}</div>`);
const porCat = () => Object.entries(gastos().reduce((a, t) => ((a[t.cat] = (a[t.cat] || 0) - t.imp), a), {})).sort((a, b) => b[1] - a[1]);
const pCat = (n = 5) => tarj("Dónde se fue", ir("Distribución", "est:distribucion"), `<div class="lista cats">${porCat().slice(0, n).map(([c, v], _, a) => `<div class="cat">${disco(CAT[c][0], CAT[c][1], "peq")}<span>${c}</span>${M(v)}${barra(v / a[0][1], "", CAT[c][1])}</div>`).join("")}</div>`);
const pMeses = () => tarj("Entradas y salidas", ir("Tendencias", "est:tendencias"), `${ley()}<div class="g" data-g="meses" style="height:216px" role="img" aria-label="Entradas y salidas de julio a diciembre"></div>`);
const ley = () => `<p class="ley"><span class="l-e">Entradas</span><span class="l-s">Salidas</span></p>`;
const panel = () => {
  if (S.v.panel === "B") return `<div class="portada">${bloqueSaldo()}${pSalud()}</div>${tira()}<div class="col">${pGasto("ancha-g")}<div class="tres">${pRevisar()}${pPagos()}${pPres()}</div>${pUlt(6, true)}<div class="dos">${pCat()}${pMeses()}</div></div>`;
  return `${bloqueSaldo()}${tira()}<div class="pa"><div class="col">${pGasto()}${pUlt(6)}</div><div class="col">${pSalud()}${pRevisar()}${pPagos()}</div></div><div class="tres">${pCat(4)}${pMeses()}${pPres()}</div>`;
};
const panelNuevo = () => `<div class="bienv">${Gota("bienvenida", 112, "gesto")}<div><h1>¡Hola, Ana! Soy Yala IA.</h1><p>Con tu primer registro te empiezo a mostrar en qué se va tu dinero.</p></div></div><div class="pasos">${[["billete", "Crea una cuenta", "Con tus cuentas sé de dónde sale cada gasto.", "Crear cuenta", "aviso:Se abre el formulario de cuenta nueva."], ["mas", "Registra un gasto", "Con cada registro te muestro en qué se va tu dinero.", "Registrar", "hoja"], ["descargar", "Trae lo que ya tienes", "Sube un Excel o el estado de cuenta de tu banco.", "Importar", "aviso:Se abre Importar, igual que hoy."]].map(([i, t, d, b, a], n) => `<section class="t">${ico(i)}<h2>${t}</h2><p>${d}</p>${btn(b, a, n === 1 ? "fuerte" : "")}</section>`).join("")}</div>`;

// ───── Registros
const filtrados = () => TX.filter((t) => (!S.cta || t.cta === S.cta) && (S.tipo === "todos" || (S.tipo === "gastos" ? t.imp < 0 : t.imp > 0)) && (!S.q || `${t.n} ${t.cat} ${t.sub} ${cta(t.cta).n}`.toLowerCase().includes(S.q.toLowerCase())));
const listaReg = () => {
  const f = filtrados();
  if (!f.length) return `<div class="t">${vacio("ayuda", "No encontré registros", S.q ? `Nada coincide con «${esc(S.q)}» en diciembre.` : "No hay registros con estos filtros en diciembre.", btn("Quitar filtros", "limpiar"))}</div>`;
  const ds = [...new Set(f.map((t) => t.dia))].sort((a, b) => b - a);
  return ds.map((d) => { const g = f.filter((t) => t.dia === d); return `<section class="dia"><header><h2>${diaT(d)}</h2>${M(suma(g, (t) => t.imp), { mas: 1 })}</header><div class="t lista">${g.map((t) => fila(t, { ancha: 1, sel: S.reg === t.id })).join("")}</div></section>`; }).join("");
};
const detReg = () => { const t = TX.find((x) => x.id === S.reg); if (!t) return ""; return `<aside class="t det"><header><h2>Detalle</h2>${bi("x", "reg:0", "Cerrar")}</header><div class="d-c">${disco(icoT(t), colT(t), "gran")}<b>${esc(t.n)}</b>${M(t.imp, { k: "grande", mas: 1 })}${t.ia ? `<span class="porIA">${chispaIA(13)} Lo preparó Yala IA</span>` : ""}</div><dl>${[["Fecha", diaT(t.dia)], ["Cuenta", cta(t.cta).n], ["Categoría", `${t.cat}, ${t.sub}`], ["Necesidad", t.nec || "No aplica"]].map(([a, b]) => `<div><dt>${a}</dt><dd>${b}</dd></div>`).join("")}</dl><div class="d-b">${btn("Editar", "aviso:Se abre el formulario de siempre, con este registro.", "", "editar")}${btn("Eliminar", "elim:" + t.id, "mal", "borrar")}</div></aside>`; };
const registros = () => `${cab("Registros", mes())}<div class="res"><div><span>Entró</span>${M(totI(), { k: "medio" })}</div><div><span>Salió</span>${M(totG(), { k: "medio" })}</div><div><span>Te queda</span>${M(totI() - totG(), { k: "medio" })}</div></div>
<div class="herr"><label class="campo">${ico("buscar")}<input id="y-q" type="search" placeholder="Buscar por nombre, categoría o cuenta" value="${esc(S.q)}" aria-label="Buscar registros"></label>${seg([["todos", "Todos"], ["gastos", "Gastos"], ["ingresos", "Ingresos"]], S.tipo, "tipo")}${S.cta ? `<button type="button" class="chip" data-a="cta:">${cta(S.cta).n}${ico("x")}</button>` : ""}</div>
<div class="par ${TX.some((t) => t.id === S.reg) ? "con" : ""}"><div id="y-lista">${listaReg()}</div>${detReg()}</div>`;

// ───── Bandeja
const bandeja = () => {
  if (!S.borr.length || S.estado === "nueva") return `${cab("Bandeja")}<div class="t alto"><div class="orbita">${[["voz", "#6063F1"], ["camara", "#0E7490"], ["correo", "#C2410C"], ["tarjeta", "#3F3F46"], ["onda", "#6D28D9"], ["reloj", "#BE185D"]].map(([i, c], n) => `<span style="--n:${n}">${disco(i, c, "cuad")}</span>`).join("")}${Gota(S.visto.band ? "loHizo" : "reposo", 112, "gesto")}</div><div class="vacio"><h2>${S.visto.band ? "Todo revisado" : "Sin borradores pendientes"}</h2><p>Aquí llega lo que apunto por ti: voz, fotos, correo, Apple Pay, Siri y pagos planificados.</p>${S.estado === "nueva" ? "" : btn("Volver a llenar la muestra", "rellenar")}</div></div>`;
  const b = S.borr.find((x) => x.id === S.band) || S.borr[0];
  return `${cab("Bandeja", S.borr.some((x) => x.cat) ? btn(`Guardar los completos`, "todos", "", "ok") : "")}<p class="sub">${S.borr.length === 1 ? "Queda 1 por revisar." : `Quedan ${S.borr.length} por revisar.`} Nada se guarda sin tu visto bueno.</p>
<div class="par con band"><div class="t lista">${S.borr.map((x) => `<button type="button" class="fila" data-a="band:${x.id}" ${x === b ? 'aria-current="true"' : ""}>${disco(x.cat ? icoT(x) : "recibo", colT(x))}<span class="f-n"><b>${x.n}</b><small>${x.de} · ${diaT(x.dia).toLowerCase()}</small></span>${x.cat ? "" : `<span class="falta">Falta la categoría</span>`}${M(x.imp)}</button>`).join("")}</div>
<aside class="t det"><header><h2>${b.de}</h2>${ico(b.ico)}</header><div class="d-c">${disco(b.cat ? icoT(b) : "recibo", colT(b), "gran")}<b>${b.n}</b>${M(b.imp, { k: "grande" })}</div>${b.cat ? "" : `<div class="sug">${dice("propone", "<b>¿Dónde va este gasto?</b> Por el nombre, te propongo:", b.sug.map((s, i) => `<button type="button" class="b" data-a="sug:${b.id}/${i}">${s[1]}</button>`).join(""))}</div>`}<dl>${[["Fecha", diaT(b.dia)], ["Cuenta", cta(b.cta).n], ["Categoría", b.cat ? `${b.cat}, ${b.sub}` : "Sin elegir"]].map(([a, c]) => `<div><dt>${a}</dt><dd>${c}</dd></div>`).join("")}</dl><div class="d-b">${btn("Descartar", "descartar:" + b.id)}${`<button type="button" class="b fuerte" data-a="aprobar:${b.id}" ${b.cat ? "" : "disabled"}>${ico("ok")}<span>Guardar</span></button>`}</div></aside></div>`;
};

// ───── Planificación
const PL = [["presupuestos", "Presupuestos", "torta"], ["pagos", "Pagos", "reloj"], ["cuotas", "Cuotas", "tarjeta"], ["metas", "Metas", "meta"]];
const NUEVO = { presupuestos: "Nuevo presupuesto", pagos: "Nuevo pago", cuotas: "Nueva compra", metas: "Nueva meta" };
const presup = () => {
  const p = PRES.find((x) => x.id === S.pres) || PRES[0], e = estadoP(p), tope = suma(PRES, (x) => x.tope), us = suma(PRES, usado);
  const txs = TX.filter((t) => t.imp < 0 && p.f(t));
  return `<div class="par con"><div class="col"><section class="t"><div class="cifra"><span class="rot">Te queda para gastar</span>${M(tope - us, { k: "grande" })}<p>${Mt(us, 2)} usados de ${Mt(tope)} · quedan 3 días</p></div>${barra(us / tope)}</section>
<div class="t lista">${PRES.map((x) => { const y = estadoP(x); return `<button type="button" class="pre" data-a="pres:${x.id}" ${x === p ? 'aria-current="true"' : ""}>${disco(x.ico, x.c)}<span class="f-n"><b>${x.n}</b><small>${Mt(y.u, 2)} de ${Mt(x.tope)}</small></span><span class="q ${y.e}"><small>${y.e === "paso" ? "Te pasaste por" : "Te quedan"}</small>${M(Math.abs(x.tope - y.u))}</span>${barra(y.r, y.e)}</button>`; }).join("")}</div></div>
<aside class="t det"><header><h2>${p.n}</h2>${bi("editar", "aviso:Se abre el formulario del presupuesto.", "Editar")}</header>${e.e === "bien" ? "" : dice(e.e === "paso" ? "presupuestoPasado" : "ayuda", e.e === "paso" ? `<b>${p.n} pasó por ${Mt(e.u - p.tope, 2)}.</b> ¿Lo ajustamos o lo dejas así este mes?` : `<b>${p.n} va por el ${Math.round(e.r * 100)} %</b> de lo planeado.`, e.e === "paso" ? btn("Ajustar", `ajustar:${p.id}`, "fuerte") + btn("Dejar así", "aviso:Listo. No te lo vuelvo a preguntar este mes.") : "")}<h3>Lo que suma aquí</h3><div class="lista">${txs.map((t) => `<div class="lin"><span>${esc(t.n)}<small>${diaT(t.dia).toLowerCase()}</small></span>${M(-t.imp)}</div>`).join("")}</div></aside></div>`;
};
const pagos = () => {
  const cel = [...Array(1).fill(0), ...Array.from({ length: 31 }, (_, i) => i + 1)];
  const pagado = PAGADOS.map((p) => p[0]), pend = PAGOS.filter((p) => p.m === 12).map((p) => p.d);
  return `<div class="par con"><div class="col"><section class="t"><div class="cifra"><span class="rot">Por pagar hasta el 5 de enero</span>${M(suma(PAGOS, (p) => p.imp), { k: "grande" })}<p>Ya pagaste ${Mt(suma(PAGADOS, (p) => p[2]), 2)} en diciembre</p></div></section><div class="t lista">${PAGOS.map((p) => `<div class="prox gr"><span class="fec"><b>${p.d}</b>${p.m === 12 ? "dic" : "ene"}</span>${disco(p.ico, p.c)}<span class="f-n"><b>${p.n}</b><small>${p.r}</small></span>${M(p.imp)}${S.visto["pg" + p.d] ? `<span class="hecho">${ico("ok")}Pagado</span>` : btn("Pagar", `pagar:${p.d}`)}</div>`).join("")}</div></div>
<aside class="t det"><header><h2>Diciembre</h2></header><div class="cal">${["L", "M", "M", "J", "V", "S", "D"].map((d) => `<span class="cd">${d}</span>`).join("")}${cel.map((d) => (d ? `<span class="${d === HOY ? "hoy" : ""} ${pagado.includes(d) ? "pag" : ""} ${pend.includes(d) ? "pen" : ""}">${d}</span>` : "<span></span>")).join("")}</div><p class="ley"><span class="l-p">Pagado</span><span class="l-n">Por pagar</span></p><h3>Pagados</h3><div class="lista">${PAGADOS.map((p) => `<div class="lin"><span>${p[1]}<small>${p[0]} de diciembre</small></span>${M(p[2])}</div>`).join("")}</div></aside></div>`;
};
const cuo = (c) => `<div class="cuo">${disco(c.ico, c.c)}<span class="f-n"><b>${c.n}</b><small>${c.nota}</small></span><span class="q"><small>al mes</small>${M(c.mes)}</span><span class="tramos">${Array.from({ length: c.de }, (_, i) => `<i class="${i < c.van ? "si" : ""}"></i>`).join("")}</span><p><b>Cuota ${c.van} de ${c.de}</b><span>${Mt(c.total)} en total</span></p></div>`;
const cuotas = () => `<div class="par con"><div class="col"><section class="t"><div class="cifra"><span class="rot">Este mes suman a tu tarjeta</span>${M(suma(CUOTAS, (c) => c.mes), { k: "grande" })}<p>2 compras en cuotas con Visa BBVA</p></div></section>${tarj("Lo que pagas", "", CUOTAS.map(cuo).join(""))}</div><div class="col">${tarj("Lo que te pagan", "", VENTAS.map(cuo).join(""))}${dice("reposo", "<b>El sillón termina en abril.</b> Desde mayo tendrás S/ 200 más al mes.", "", "", "")}</div></div>`;
const metas = () => `<div class="dos">${METAS.map((m) => `<section class="t met"><header>${disco(m.ico, m.c)}<h2>${m.n}</h2></header>${M(m.va, { k: "grande" })}<p class="g2">de ${Mt(m.de)}</p>${barra(m.va / m.de, "", m.c)}<p>${m.pie}</p><div class="d-b">${btn("Agregar", "aviso:Se abre «Agregar a la meta», igual que hoy.", "", "mas")}</div></section>`).join("")}</div>${dice("hito", "<b>Tu fondo de emergencia va por el 90 %.</b> Lo dejaste casi listo en ocho meses.")}`;
const VACIO_PL = { presupuestos: ["ayuda", "Ponle un tope a lo que quieras cuidar", "Con un presupuesto te aviso antes de que te pases."], pagos: ["ayuda", "Anota una vez lo que pagas cada mes", "Con tus pagos fijos te recuerdo antes de cada vencimiento."], cuotas: ["ayuda", "Sin compras en cuotas", "Cuando compres algo en cuotas, aquí verás cuánto suma cada mes."], metas: ["bienvenida", "¿Para qué quieres ahorrar?", "Crea una meta y te digo cuánto guardar cada mes."] };
const planificacion = () => `${cab("Planificación", btn(NUEVO[S.plan], `aviso:Se abre el formulario de siempre.`, "", "mas"))}${seg(PL, S.plan, "plan")}${S.estado === "nueva" ? `<div class="t alto">${vacio(...VACIO_PL[S.plan], btn(NUEVO[S.plan], "aviso:Se abre el formulario de siempre.", "fuerte"))}</div>` : { presupuestos: presup, pagos, cuotas, metas }[S.plan]()}`;

// ───── Grupos
const saldosDe = (g) => (S.saldados[g.id] ? [] : g.saldos);
const neto = (g) => suma(saldosDe(g), (s) => s[1]);
const av = (n) => `<span class="av" style="--h:${{ Tú: "#6063F1", Luis: "#0E7490", Sofía: "#BE185D", Marta: "#C2410C", Diego: "#4D7C0F" }[n]}">${n === "Tú" ? "A" : n[0]}</span>`;
const grupos = () => {
  if (S.estado === "nueva") return `${cab("Grupos")}<div class="t alto">${vacio("invita", "Divide gastos con quien quieras", "Yo llevo la cuenta de quién puso qué.", btn("Crear un grupo", "aviso:Se abre «Nuevo grupo», igual que hoy.", "fuerte"))}</div>`;
  const g = GRUPOS.find((x) => x.id === S.grupo), sd = saldosDe(g), te = suma(GRUPOS, (x) => Math.max(0, neto(x))), de = suma(GRUPOS, (x) => Math.max(0, -neto(x)));
  const cuerpo = S.gtab === "saldos" ? (sd.length ? `${dice("cuentaSinTomarPartido", sd[0][1] > 0 ? (sd.length > 1 ? `<b>${sd[0][0]} y ${sd[1][0]} te deben ${Mt(neto(g), 2)} en total.</b>` : `<b>${sd[0][0]} te debe ${Mt(sd[0][1], 2)}.</b>`) + ` Pagos que faltan para quedar a mano: ${sd.length}.` : `<b>Le debes ${Mt(sd[0][1], 2)} a ${sd[0][0]}.</b> Con un pago quedan a mano.`)}<div class="lista">${sd.map(([n, v]) => `<div class="deu">${av(n)}<span class="f-n"><b>${n}</b><small>${v > 0 ? "te debe" : "le debes"}</small></span>${M(Math.abs(v), { k: v > 0 ? "entra" : "" })}${btn(v > 0 ? "Recordar" : "Saldar", v > 0 ? `aviso:Se copia un mensaje para ${n} con el monto y el grupo.` : "saldar:" + g.id, v > 0 ? "" : "fuerte")}</div>`).join("")}</div>${sd[0][1] > 0 ? `<div class="d-b">${btn("Marcar todo como pagado", "saldar:" + g.id)}</div>` : ""}` : vacio("cuentasClaras", "Cuentas claras", `Nadie debe nada en ${g.n}. Si alguien suma un gasto, te aviso.`)) : `<div class="lista">${g.gastos.map(([n, q, t, f, m]) => `<div class="lin gg"><span>${n}<small>${q} ${Mt(t)} · ${f}</small></span><span class="q"><small>${m > 0 ? "te toca recibir" : "te toca pagar"}</small>${M(Math.abs(m), { k: m > 0 ? "entra" : "" })}</span></div>`).join("")}</div>`;
  return `${cab("Grupos", btn("Nuevo grupo", "aviso:Se abre «Nuevo grupo», igual que hoy.", "", "mas"))}<div class="res"><div><span>Te deben</span>${M(te, { k: "medio entra" })}</div><div><span>Debes</span>${M(de, { k: "medio" })}</div></div><div class="par con inv"><div class="t lista">${GRUPOS.map((x) => { const n = neto(x); return `<button type="button" class="fila" data-a="grupo:${x.id}" ${x === g ? 'aria-current="true"' : ""}>${disco(x.ico, x.c)}<span class="f-n"><b>${x.n}</b><small>${x.gente.length} personas</small></span><span class="q"><small>${n > 0 ? "te deben" : n < 0 ? "debes" : "a mano"}</small>${n ? M(Math.abs(n), { k: n > 0 ? "entra" : "" }) : ico("ok")}</span></button>`; }).join("")}</div><section class="t gdet"><header>${disco(g.ico, g.c)}<div><h2>${g.n}</h2><div class="gente">${g.gente.map(av).join("")}<small>${g.gente.join(", ")}</small></div></div>${btn("Nuevo gasto", "aviso:Se abre «Nuevo gasto» del grupo, igual que hoy.", "", "mas")}</header>${seg([["saldos", "Saldos"], ["gastos", "Gastos"]], S.gtab, "gtab")}${cuerpo}</section></div>`;
};

// ───── Estadísticas y Reportes
const delta = (v, a) => { const d = Math.round(((v - a) / a) * 100); return !a ? "" : `<small class="del">${d === 0 ? "igual" : `${d > 0 ? "+" : "−"}${Math.abs(d)} %`}</small>`; };
const necs = () => ["Esencial", "Prioritaria", "Opcional"].map((n) => [n, -suma(gastos().filter((t) => t.nec === n), (t) => t.imp)]);
const apil = () => { const n = necs(), T = suma(n, (x) => x[1]); return `<div class="apil">${n.map(([k, v]) => `<span class="n-${k[0]}" style="flex:${v}" title="${k}: ${Mt(v, 2)}">${v / T > 0.09 ? Math.round((v / T) * 100) + " %" : ""}</span>`).join("")}</div><div class="aley">${n.map(([k, v]) => `<div>${nec(k)}${M(v)}</div>`).join("")}</div>`; };
const estadisticas = () => {
  if (S.estado === "nueva") return `${cab("Estadísticas")}<div class="t alto">${vacio("ayuda", "Todavía no hay nada que medir", "Aquí verás cómo va tu saldo cuando registres tu primer gasto.", btn("Registrar un gasto", "hoja", "fuerte"))}</div>`;
  const g = totG(), may = gastos().reduce((a, t) => (t.imp < a.imp ? t : a)), pc = porCat();
  const subs = Object.entries(gastos().reduce((a, t) => ((a[t.sub] = (a[t.sub] || 0) - t.imp), a), {})).sort((a, b) => b[1] - a[1]);
  const cu = {
    resumen: () => `<div class="res cuatro"><div><span>Te queda</span>${M(totI() - g, { k: "medio" })}</div><div><span>Promedio diario</span>${M(g / HOY, { k: "medio" })}</div><div><span>Mayor gasto</span>${M(-may.imp, { k: "medio" })}<small>${esc(may.n)}</small></div><div><span>Suscripciones</span>${M(68.8, { k: "medio" })}<small>al mes</small></div></div>${dice("reposo", `<b>Tus compras de supermercado subieron en Navidad.</b> El 24 gastaste ${Mt(286.4, 2)} en Plaza Vea, el doble de lo que sueles.`, `<button type="button" class="ir" data-a="veren:Plaza Vea">Ver esas compras${ico("der")}</button>`)}${tarj("Dónde gastaste más", `<small class="apu">Cambio frente a noviembre, al día 28</small>`, `<div class="lista cats gr">${pc.slice(0, 6).map(([c, v]) => `<div class="cat">${disco(CAT[c][0], CAT[c][1])}<span>${c}</span>${delta(v, NOV_CAT[c])}${M(v)}${barra(v / pc[0][1], "", CAT[c][1])}</div>`).join("")}</div>`)}${tarj("Por necesidad", "", apil())}`,
    tendencias: () => `${tarj("Gasto acumulado", "", `<div class="cifra">${M(g, { k: "grande" })}<p>${compara()}</p></div><div class="g" data-g="linea" style="height:260px" role="img" aria-label="Gasto acumulado"></div>`)}<div class="dos">${tarj("Entradas y salidas", "", `${ley()}<div class="g" data-g="meses" style="height:220px" role="img" aria-label="Entradas y salidas por mes"></div>`)}${tarj("Gasto por día de la semana", "", `<p class="apu">Promedio de diciembre, sin contar el alquiler</p><div class="g" data-g="semana" style="height:220px" role="img" aria-label="Gasto promedio por día de la semana"></div>`)}</div>`,
    distribucion: () => `${tarj("Por necesidad", "", apil())}${tarj("Por subcategoría", "", `<div class="lista cats gr">${subs.slice(0, 10).map(([s, v]) => { const t = TX.find((x) => x.sub === s); return `<div class="cat">${disco(icoT(t), colT(t))}<span>${s}</span><small class="del">${((v / g) * 100).toFixed(0)} %</small>${M(v)}${barra(v / subs[0][1], "", colT(t))}</div>`; }).join("")}</div>`)}`,
  };
  return `${cab("Estadísticas", mes())}${seg([["resumen", "Resumen", "barras"], ["tendencias", "Tendencias", "linea"], ["distribucion", "Distribución", "torta"]], S.est, "est")}${cu[S.est]()}`;
};
const reportes = () => {
  if (S.estado === "nueva") return `${cab("Reportes")}<div class="t alto">${vacio("ayuda", "Tu primer reporte sale con tu primer mes", "Registra lo de este mes y aquí lo comparas con el siguiente.")}</div>`;
  const pc = Object.fromEntries(porCat()), fs = Object.keys(REP), n = (v) => (S.montos ? nf(v, 0) : "••••");
  return `${cab("Reportes", btn("Exportar a Excel", "aviso:Se descarga el mismo Excel de hoy.", "", "descargar"))}<div class="t rep"><table><thead><tr><th>Categoría</th><th>Octubre</th><th>Noviembre</th><th>Diciembre</th><th>Promedio</th></tr></thead><tbody>${fs.map((c) => { const v = [...REP[c], pc[c] || 0]; return `<tr><td>${disco(CAT[c][0], CAT[c][1], "peq")}${c}</td>${v.map((x) => `<td>${n(x)}</td>`).join("")}<td>${n(suma(v) / 3)}</td></tr>`; }).join("")}</tbody><tfoot><tr><td>Total en soles</td>${[3260, 3560, totG()].map((x) => `<td>${n(x)}</td>`).join("")}<td>${n((3260 + 3560 + totG()) / 3)}</td></tr></tfoot></table></div>`;
};

// ───── Yala IA
const PREG = ["¿En qué gasté más este mes?", "¿Cómo voy con mis presupuestos?", "¿Gasté más o menos que en noviembre?", "¿Qué tengo que pagar esta semana?"];
const responde = (q) => {
  const [a, b] = porCat(), peor = PRES.map((p) => [p, estadoP(p)]).filter((x) => x[1].e !== "bien").sort((x, y) => y[1].r - x[1].r), sem = PAGOS.filter((p) => p.d <= 3 || p.m === 12);
  const i = PREG.indexOf(q);
  if (i === 0) return `En <b>${a[0]}</b>: ${Mt(a[1], 2)}, casi todo por el alquiler. Después viene <b>${b[0]}</b> con ${Mt(b[1], 2)}.`;
  if (i === 1) return peor.length ? peor.map(([p, e]) => (e.e === "paso" ? `<b>${p.n}</b> pasó por ${Mt(e.u - p.tope, 2)}.` : `<b>${p.n}</b> va por el ${Math.round(e.r * 100)} %.`)).join(" ") + " Lo demás va bien." : "Todos van bien este mes.";
  if (i === 2) return `${compara()}. En total llevas ${Mt(totG(), 2)}.`;
  if (i === 3) return `Son ${sem.length} pagos por ${Mt(suma(sem, (p) => p.imp), 2)}: ${sem.map((p) => `${p.n} el ${p.d}`).join(", ")}.`;
  return "En esta maqueta solo respondo las cuatro preguntas sugeridas. En la web real contesto cualquier pregunta sobre tus datos.";
};
const chat = () => `<div class="chat">${S.chat.length ? S.chat.map((c, i) => (c.yo ? `<p class="yo-d">${esc(c.yo)}</p>` : `<div class="ia-d">${Gota("reposo", 36, "")}<p>${c.ia}</p></div>`)).join("") + (S.piensa ? `<div class="ia-d">${Gota("pensando", 44, "gesto")}<p class="pe">Estoy preparando la respuesta…</p></div>` : "") : `<div class="vacio">${Gota("reposo", 96, "saluda")}<h2>Hola, soy Yala IA</h2><p>Leo tus registros, presupuestos y cuentas para responderte.</p></div>`}</div><div class="pregs">${PREG.filter((q) => !S.chat.some((c) => c.yo === q)).map((q) => `<button type="button" class="b" data-a="preg:${PREG.indexOf(q)}">${q}</button>`).join("")}</div><form class="escribe"><label class="campo"><input id="y-chat" autocomplete="off" placeholder="Pregunta sobre tus finanzas" aria-label="Pregunta sobre tus finanzas"></label><button type="submit" class="bi lleno" aria-label="Enviar">${ico("enviar")}</button></form><p class="apu c">Yala IA puede equivocarse. Revisa las cifras importantes.</p>`;
const ia = () => `<div class="iap">${chat()}</div>`;
const mas = () => `${cab("Más")}<div class="mosaico">${[["bandeja", "Bandeja", "bandeja", "#6063F1"], ["estadisticas", "Estadísticas", "barras", "#0E7490"], ["reportes", "Reportes", "tabla", "#C2410C"], ["ia", "Yala IA", "voz", "#6D28D9"]].map(([k, t, i, c]) => `<button type="button" class="t" data-a="ir:${k}">${k === "ia" ? Gota("reposo", 40) : disco(i, c, "cuad")}<b>${t}</b></button>`).join("")}</div>`;

// ───── Entrar, cargando, hoja de registro
const entrar = () => `<div class="entrar"><div class="en-i">${Gota("bienvenida", 184, "gesto")}<h2>Tu dinero, claro.</h2><p>Lo mismo que ves en tu iPhone, con más espacio para revisarlo.</p></div><div class="en-d"><div class="logo" role="img" aria-label="Yala"></div><h1>Entra a tu Yala</h1><p>Usa la misma cuenta que en tu iPhone.</p>${btn("Continuar con Apple", "estado:datos", "negro")}${btn("Continuar con Google", "estado:datos")}${btn("Entrar con un código QR", "estado:datos", "", "telefono")}<small>Al entrar aceptas la política de privacidad.</small></div></div>`;
const cargando = () => `<div class="cargando"><div class="esp">${Gota("sincronizando", 72, "gesto")}<p><b>Traigo tus datos</b>Puede tardar un poco la primera vez.</p></div><div class="pa"><div class="col"><div class="t sk"><i style="width:30%"></i><i style="width:46%;height:32px"></i><i style="height:180px"></i></div><div class="t sk"><i></i><i></i><i></i><i></i></div></div><div class="col"><div class="t sk"><i style="width:50%"></i><i></i><i></i></div><div class="t sk"><i style="width:50%"></i><i></i><i></i><i></i></div></div></div></div>`;
const hoja = () => `<div class="velo" data-a="cerrar"></div><form class="hoja" id="y-hoja" role="dialog" aria-label="Nuevo registro"><header><h2>Nuevo registro</h2>${bi("x", "cerrar", "Cerrar")}</header><label class="imp"><span>S/</span><input id="h-imp" inputmode="decimal" placeholder="0.00" autocomplete="off" aria-label="Monto"></label><label class="campo"><input id="h-nom" placeholder="Ej.: almuerzo con Carla" autocomplete="off" aria-label="Descripción"></label><fieldset><legend>Categoría</legend><div class="cats-h">${["Alimentación", "Transporte", "Hogar", "Ocio", "Salud", "Compras"].map((c, i) => `<label><input type="radio" name="cat" value="${c}" ${i ? "" : "checked"}><span>${disco(CAT[c][0], CAT[c][1], "peq")}${c}</span></label>`).join("")}</div></fieldset><fieldset><legend>Cuenta</legend><div class="cats-h">${CUENTAS.filter((c) => c.d === "S/").map((c, i) => `<label><input type="radio" name="cta" value="${c.id}" ${i ? "" : "checked"}><span>${c.n}</span></label>`).join("")}</div></fieldset><p class="err" id="h-err" role="alert"></p><button type="submit" class="b fuerte ancho">Guardar</button></form>`;

// ───── Pintar
const PANT = { panel: () => (S.estado === "nueva" ? panelNuevo() : panel()), registros: () => (S.estado === "nueva" ? `${cab("Registros")}<div class="t alto">${vacio("primerRegistro", "Aquí se guardan tus registros", "Anota el primero y te muestro en qué se va tu dinero.", btn("Registrar un gasto", "hoja", "fuerte", "mas"))}</div>` : registros()), bandeja, planificacion, grupos, estadisticas, reportes, ia, mas };
const Y = document.getElementById("yala");
const clave = () => [S.p, S.plan, S.est, S.estado, S.v.panel].join();
let previa = "";
function pinta() {
  Y.className = `y t-${S.tema === "claro" ? "claro" : S.v.oscuro === "A" ? "noche" : "negro"} v-m${S.v.mascota} p-${S.p}`;
  const c = Y.querySelector(".cuerpo"), y = c && previa === clave() ? c.scrollTop : 0, cambia = previa !== clave();
  previa = clave();
  Y.innerHTML = S.estado === "entrar" ? `<div class="cuerpo">${entrar()}</div>` : `${lateral()}<div class="cuerpo">${arriba()}<main class="cont ${cambia ? "nuevo" : ""}">${S.estado === "cargando" ? cargando() : PANT[S.p]()}</main></div>${abajo()}${S.v.mascota === "B" && S.p !== "ia" ? `<div class="flot">${S.flota ? `<section class="burb" aria-label="Yala IA"><header><b>Yala IA</b>${bi("x", "flota", "Cerrar")}</header>${chat()}</section>` : ""}<button type="button" class="gflot" data-a="flota" aria-label="Yala IA">${Gota("reposo", 72, "viva")}</button></div>` : ""}${S.hoja ? hoja() : ""}<div class="tostada" role="status"></div>`;
  Y.querySelector(".cuerpo").scrollTop = y;
  // Una sola se mueve: si el contenido ya tiene una con su gesto, la de la barra se queda quieta.
  if (Y.querySelector(".cuerpo .m-gesto")) Y.querySelectorAll(".m-viva").forEach((g) => g.classList.remove("m-viva"));
  Y.querySelectorAll(".g").forEach(dibuja);
  const ch = Y.querySelector(".chat"); if (ch) ch.scrollTop = ch.scrollHeight;
  document.querySelectorAll("[data-v]").forEach((b) => { const [k, v] = b.dataset.v.split(":"); b.setAttribute("aria-pressed", k in S.v ? S.v[k] === v : S[k] === v); });
}
let tT;
const avisa = (txt, g) => { const t = Y.querySelector(".tostada"); if (!t) return; t.innerHTML = `${g ? Gota(g, 44, "saluda") : ""}<span>${txt}</span>`; t.classList.add("si"); clearTimeout(tT); tT = setTimeout(() => t.classList.remove("si"), 3600); };
const aplica = (b) => { const t = tx(b.dia, b.n, b.cat, b.sub, b.cta, b.nec, b.imp, 1); const i = TX.findIndex((x) => x.dia <= b.dia); TX.splice(i < 0 ? TX.length : i, 0, t); cta(b.cta).s += b.imp; S.borr = S.borr.filter((x) => x.id !== b.id); S.visto.band = 1; };
const pregunta = (q) => { S.chat.push({ yo: q }); S.piensa = true; pinta(); setTimeout(() => { S.piensa = false; S.chat.push({ ia: responde(q) }); pinta(); }, 1100); };
const A = {
  ir: (k) => { S.p = k; S.reg = null; S.flota = false; }, ojo: () => { S.montos = !S.montos; }, hoja: () => { S.hoja = 1; }, cerrar: () => { S.hoja = null; },
  reg: (id) => { S.reg = +id || null; if (S.p !== "registros" && +id) S.p = "registros"; }, cta: (id) => { S.cta = id || null; if (id) S.p = "registros"; }, tipo: (v) => { S.tipo = v; },
  limpiar: () => { S.q = ""; S.tipo = "todos"; S.cta = null; }, buscar: () => { S.p = "registros"; if (S.estado === "nueva") S.estado = "datos"; setTimeout(() => Y.querySelector("#y-q")?.focus({ preventScroll: true }), 0); },
  plan: (v) => { S.p = "planificacion"; S.plan = v; }, pres: (v) => { S.p = "planificacion"; S.plan = "presupuestos"; S.pres = v; }, est: (v) => { S.p = "estadisticas"; S.est = v; }, veren: (q) => { S.p = "registros"; S.q = q; },
  band: (v) => { S.band = v; }, irb: (v) => { S.p = "bandeja"; S.band = v; },
  sug: (v) => { const [id, i] = v.split("/"), b = S.borr.find((x) => x.id === id); [b.cat, b.sub, b.nec] = b.sug[i]; },
  aprobar: (id) => { const b = S.borr.find((x) => x.id === id); aplica(b); return [`${b.n} quedó en Registros`, "loHizo"]; },
  descartar: (id) => { S.borr = S.borr.filter((x) => x.id !== id); S.visto.band = 1; return ["Descartado"]; },
  todos: () => { const l = S.borr.filter((b) => b.cat); l.forEach(aplica); return [l.length === 1 ? "1 registro guardado" : `${l.length} registros guardados`, "loHizo"]; }, rellenar: () => { S.borr = BORR(); S.visto.band = 0; },
  elim: (id) => { const i = TX.findIndex((t) => t.id === +id); cta(TX[i].cta).s -= TX[i].imp; const n = TX[i].n; TX.splice(i, 1); S.reg = null; return [`${esc(n)} eliminado`]; },
  ajustar: (id) => { const p = PRES.find((x) => x.id === id); p.tope = Math.ceil(usado(p) / 50) * 50; return [`${p.n} ahora tiene un tope de ${Mt(p.tope)}`, "loHizo"]; },
  pagar: (d) => { S.visto["pg" + d] = 1; return ["Pago marcado"]; }, grupo: (v) => { S.grupo = v; }, gtab: (v) => { S.gtab = v; }, saldar: (v) => { S.saldados[v] = 1; },
  preg: (i) => { setTimeout(() => pregunta(PREG[i]), 0); }, flota: () => { S.flota = !S.flota; }, estado: (v) => { S.estado = v; }, aviso: (t) => [t],
};
Y.addEventListener("click", (e) => {
  const b = e.target.closest("[data-a]"); if (!b || b.disabled) return;
  const s = b.dataset.a, i = s.indexOf(":"), k = i < 0 ? s : s.slice(0, i), r = A[k](i < 0 ? "" : s.slice(i + 1));
  if (k !== "aviso") pinta();
  if (r) avisa(...r);
  if (k === "hoja") Y.querySelector("#h-imp").focus({ preventScroll: true });
});
Y.addEventListener("input", (e) => { if (e.target.id === "y-q") { S.q = e.target.value; Y.querySelector("#y-lista").innerHTML = listaReg(); } });
Y.addEventListener("submit", (e) => {
  e.preventDefault();
  if (e.target.matches(".escribe")) { const v = e.target.querySelector("input").value.trim(); if (v) pregunta(v); return; }
  const f = new FormData(e.target), n = parseFloat(Y.querySelector("#h-imp").value.replace(/,/g, "")), nom = Y.querySelector("#h-nom").value.trim();
  if (!(n > 0)) { Y.querySelector("#h-err").textContent = "Escribe un monto mayor que cero."; return; }
  const c = f.get("cat"), sub = { Alimentación: "Restaurantes", Transporte: "Taxis y apps", Hogar: "Servicios", Ocio: "Cine", Salud: "Farmacia", Compras: "Regalos" }[c], primera = S.estado === "nueva";
  TX.unshift(tx(HOY, nom || sub, c, sub, f.get("cta"), "Opcional", -n)); cta(f.get("cta")).s -= n; S.hoja = null; S.estado = "datos"; pinta();
  avisa(primera ? "Tu primer registro quedó guardado" : "Registro guardado", "primerRegistro");
});
addEventListener("keydown", (e) => {
  if (e.key === "Escape") { if (S.hoja) { S.hoja = null; pinta(); } else if (document.body.classList.contains("amplia")) amplia(false); }
  if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k") { e.preventDefault(); A.buscar(); pinta(); }
});

// ───── Gráficas: líneas de 2 px, barras de hasta 22 px, dos colores (entradas turquesa, salidas índigo), lo demás en gris
function dibuja(el) {
  const w = el.clientWidth, h = el.clientHeight, k = el.dataset.g; if (!w) return;
  const pad = { l: 4, r: 4, t: 14, b: 24 }, oc = !S.montos, n = (v) => (oc ? "••••" : nf(v, 0));
  let s = "", pts = [];
  if (k === "linea") {
    const g = []; for (let d = 1, a = 0; d <= HOY; d++) { a -= suma(gastos().filter((t) => t.dia === d), (t) => t.imp); g.push(a); }
    const max = Math.ceil(Math.max(...NOV, ...g) / 1000) * 1000, x = (d) => pad.l + ((w - pad.l - pad.r - 44) * (d - 1)) / 30, y = (v) => h - pad.b - ((h - pad.b - pad.t) * v) / max;
    const L = (a) => a.map((v, i) => `${i ? "L" : "M"}${x(i + 1).toFixed(1)} ${y(v).toFixed(1)}`).join("");
    for (let v = 0; v <= max; v += max / 4) s += `<path class="rej" d="M${pad.l} ${y(v)}H${w - 40}"/><text class="eje" x="${w - 34}" y="${y(v) + 4}">${n(v)}</text>`;
    s += [1, 7, 14, 21, 28].map((d) => `<text class="eje" x="${x(d)}" y="${h - 6}" text-anchor="${d === 1 ? "start" : "middle"}">${d}</text>`).join("");
    const fy = y(g[HOY - 1]), ny = y(NOV[29]);
    s += `<path class="area" d="${L(g)}L${x(HOY)} ${y(0)}L${x(1)} ${y(0)}Z"/><path class="ant" d="${L(NOV)}"/><path class="act" d="${L(g)}"/><circle class="pto" cx="${x(HOY)}" cy="${fy}" r="5"/><text class="rotu f" x="${x(16)}" y="${y(g[15]) + 24}">Diciembre</text><text class="rotu" x="${x(16)}" y="${y(NOV[15]) - 12}" text-anchor="end">Noviembre</text>`;
    pts = Array.from({ length: 30 }, (_, i) => ({ x: x(i + 1), t: `<b>${i + 1} de cada mes</b>${i < HOY ? `Diciembre ${Mt(g[i])}<br>` : ""}Noviembre ${Mt(NOV[i])}` }));
  } else {
    const ds = k === "meses" ? [...MESES, ["dic", totI(), totG()]] : [1, 2, 3, 4, 5, 6, 0].map((d) => [DIAS[d].slice(0, 3), -suma(gastos().filter((t) => dsem(t.dia) === d && t.imp > -1000), (t) => t.imp) / 4]);
    const max = Math.max(...ds.flatMap((d) => d.slice(1))), an = (w - 8) / ds.length, y = (v) => h - pad.b - ((h - pad.b - 22) * v) / max, bw = Math.min(k === "meses" ? 16 : 22, an * 0.32), ult = k === "meses" ? ds.length - 1 : ds.findIndex((d) => d[1] === max);
    const B = (x, v, c) => { const Y0 = h - pad.b, a = Math.max(2, Y0 - y(v)), r = Math.min(4, a); return `<path class="${c}" d="M${x} ${Y0}V${Y0 - a + r}Q${x} ${Y0 - a} ${x + r} ${Y0 - a}H${x + bw - r}Q${x + bw} ${Y0 - a} ${x + bw} ${Y0 - a + r}V${Y0}Z"/>`; };
    s = `<path class="rej" d="M0 ${h - pad.b}H${w}"/>` + ds.map((d, i) => { const c = 4 + an * (i + 0.5); return `${k === "meses" ? B(c - bw - 1, d[1], "b-e") + B(c + 1, d[2], "b-s") : B(c - bw / 2, d[1], i === ult ? "b-s" : "b-g")}<text class="eje ${i === ult ? "f" : ""}" x="${c}" y="${h - 6}" text-anchor="middle">${d[0]}</text>${i === ult && k !== "meses" ? `<text class="rotu f" x="${c}" y="${y(d[1]) - 7}" text-anchor="middle">${n(d[1])}</text>` : ""}`; }).join("");
    pts = ds.map((d, i) => ({ x: 4 + an * (i + 0.5), t: k === "meses" ? `<b>${d[0]}</b>Entradas ${Mt(d[1])}<br>Salidas ${Mt(d[2])}` : `<b>${d[0]}</b>${Mt(d[1], 2)} en promedio` }));
  }
  el.innerHTML = `<svg width="${w}" height="${h}">${s}<path class="guia" d="" /></svg><div class="tip" hidden></div>`;
  const tip = el.lastChild, gu = el.querySelector(".guia");
  el.onpointermove = (e) => { const r = el.getBoundingClientRect(), px = e.clientX - r.left, p = pts.reduce((a, b) => (Math.abs(b.x - px) < Math.abs(a.x - px) ? b : a)); tip.hidden = false; tip.innerHTML = p.t; tip.style.left = Math.max(0, Math.min(w - tip.offsetWidth, p.x - tip.offsetWidth / 2)) + "px"; if (k === "linea") gu.setAttribute("d", `M${p.x} 8V${h - pad.b}`); };
  el.onpointerleave = () => { tip.hidden = true; gu.setAttribute("d", ""); };
}
let ancho0 = 0;
const roY = new ResizeObserver(() => { if (Y.clientWidth !== ancho0) { ancho0 = Y.clientWidth; Y.dataset.w = ancho0 <= 760 ? "celular" : ancho0 <= 1120 ? "medio" : "ancho"; Y.querySelectorAll(".g").forEach(dibuja); } });
roY.observe(Y);
