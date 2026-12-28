{
  const $ = (i) => document.getElementById(i), vent = $("vent");
  // Mandos del prototipo
  document.addEventListener("click", (e) => {
    const b = e.target.closest("[data-v]"), r = e.target.closest("[data-ir]");
    if (b) { const [k, v] = b.dataset.v.split(":"); if (k in S.v) { S.v[k] = v; if (k === "panel") { S.p = "panel"; S.estado = "datos"; } } else S[k] = v; if (k === "ancho") vent.dataset.ancho = v; pinta(); if (b.dataset.sube) sube(); }
    if (r) { S.estado = "datos"; const [k, v] = r.dataset.ir.split(":"); A[k](v); pinta(); sube(); }
  });
  const sube = () => $("prototipo").scrollIntoView({ behavior: matchMedia("(prefers-reduced-motion:reduce)").matches ? "auto" : "smooth", block: "start" });
  window.amplia = (si) => { document.body.classList.toggle("amplia", si); if (si) { S.ancho = "escritorio"; vent.dataset.ancho = "escritorio"; pinta(); } };
  $("ampliar").onclick = () => amplia(true); $("salir").onclick = () => amplia(false);

  // Dónde vive la mascota
  $("lugares").innerHTML = [
    ["reposo", "Yala IA", "Es la cara del chat. Vive en la barra lateral y en cada respuesta.", "ir:ia"],
    ["propone", "Consejos con salida", "Te dice la nota de salud, un presupuesto pasado o una categoría que falta. Siempre con algo que hacer.", "ir:bandeja"],
    ["sincronizando", "Esperas largas", "Si traer tus datos tarda, te lo cuenta ella en vez de un círculo girando.", "estado:cargando"],
    ["ayuda", "Pantallas vacías", "Explica qué verás ahí y te deja el primer paso.", "estado:nueva"],
    ["cuentasClaras", "Buenos momentos", "Tu primer registro, un grupo en cero o una meta casi lista.", "grupo:cumple"],
    ["bienvenida", "La entrada", "Saluda antes de iniciar sesión y en tu primera visita.", "estado:entrar"],
  ].map(([g, t, p, a]) => `<div>${Gota(g, 96, "gesto")}<h3>${t}</h3><p>${p}</p><button type="button" class="ver" data-lug="${a}">Verlo en la maqueta</button></div>`).join("");
  $("lugares").addEventListener("click", (e) => { const b = e.target.closest("[data-lug]"); if (!b) return; const [k, v] = b.dataset.lug.split(":"); S.estado = "datos"; if (k === "grupo") S.p = "grupos"; if (k === "estado") S.p = "panel"; A[k](v); pinta(); sube(); });

  // Referencias
  const M = "https://mobbin.com/screens/";
  $("refs").innerHTML = [
    ["copilot", "Copilot Money", "0abca29e-c16e-45bb-9134-21dbc0c20c37", "Panel", "Las cuentas con su saldo viven en la barra lateral, y el gasto del mes es una línea contra una guía. De ahí salen «Tus cuentas» y la gráfica contra noviembre."],
    ["copilot-registros", "Copilot Money", "5cdd8c30-c4d9-414a-9f26-9a87bda95830", "Registros", "Filas densas agrupadas por día y el detalle al costado, sin tapar la lista. Es la base de Registros y Bandeja."],
    ["monarch", "Monarch", "8a6bfcbd-3e6e-4506-88c2-2480e41c55f9", "Panel", "Cada tarjeta abre con su cifra y la comparación en la misma línea, y el menú elegido es un gris, no un color."],
    ["rocket", "Rocket Money", "f075dbe0-f75d-4955-9fbb-bca17ef8bb3d", "Panel", "Una cifra protagonista, una frase que la explica y una sola tabla debajo. Es el orden del Panel."],
    ["wise", "Wise", "3054ca6a-0f2b-4bcc-bc6f-bef7b9132a13", "Gastos en oscuro", "Un oscuro plano, sin brillos, donde solo el dato lleva color. Es la regla del modo oscuro."],
    ["reddit", "Reddit", "df12753a-4605-49dd-a6e1-f50584f0eec4", "Vacío con mascota", "La mascota, un título, una línea y un solo botón. Es la receta de nuestros vacíos."],
  ].map(([f, n, id, q, p]) => `<figure><img src="img/ref-${f}.webp" width="960" height="655" loading="lazy" alt="${n}: ${q}"><h3>${n} · ${q}</h3><p>${p}</p><a class="ver" href="${M}${id}">Abrir en Mobbin</a></figure>`).join("");

  // Plan
  $("piezas").innerHTML = [
    ["Base: colores, letra y botones", "Los tokens de la app en claro y oscuro, seis tamaños de letra, un juego de botones y la cifra. Se van los degradados.", "styles.css, app.css, tema.ts, Monto.tsx, Cifra.tsx, preferencias.ts, fonts/, base-visual.test.ts"],
    ["La Gota", "El dibujo con sus estados y gestos, «La Gota te dice», los vacíos y el interruptor de Ajustes.", "nuevos: mascota/Gota.tsx, GotaDice.tsx, Vacio.tsx, mascota.css, textos en 16 idiomas; Configurar.tsx"],
    ["Marco y navegación", "Barra lateral con Registrar, cuentas y Yala IA; íconos en ancho medio; barra y «+» del celular.", "Shell.tsx, icons.tsx, app.css, navegacion.ts, i18n/areas/navegacion.ts, navegacion.test.ts"],
    ["Panel", "El orden nuevo, la gráfica contra el mes pasado y «Configurar Panel» respetado.", "Panel.tsx, panel/Tarjetas.tsx, panel/InsightsIA.tsx, panel.css, insights-ia.css, panel.ts, panel-tarjetas.test.ts"],
    ["Registros", "Un día por tarjeta, columnas, filtros en una línea y el detalle al costado.", "Registros.tsx, FilaRegistro.tsx, RegistrosFiltros.tsx, RegistrosCalendario.tsx, registros-filtros.css, calendario.css"],
    ["Bandeja", "Pasa de panel lateral a pantalla propia, con la categoría sugerida y «Guardar los completos».", "Bandeja.tsx, BandejaDetalle.tsx, bandeja.css, Shell.tsx, i18n/areas/bandeja.ts, bandeja.test.ts"],
    ["Presupuestos y Pagos", "Lista con lo que te queda, detalle al costado, ámbar en vez de rojo y el calendario compacto.", "Presupuestos.tsx, PresupuestoDetalle.tsx, presupuestos.css, Pagos.tsx, PagoDetalle.tsx, PagosCalendario.tsx, pagos.css"],
    ["Cuotas y Metas", "Una barra por cuota, lo que pagas y lo que te pagan juntos, y metas con su ritmo.", "Cuotas.tsx, cuotas.css, Metas.tsx, metas.css, i18n/areas/cuotas.ts, i18n/areas/metas.ts"],
    ["Grupos y Personas", "La lista con quién debe a quién, los saldos con la Gota y cuentas claras.", "Grupos.tsx, GrupoResumen.tsx, GastoGrupo.tsx, GrupoGestion.tsx, GrupoEstadisticas.tsx, Personas.tsx, grupos-detalle.css, personas.css"],
    ["Estadísticas y Reportes", "Gráficas con dos colores, comparación por categoría y la tabla de reportes.", "Estadisticas.tsx, estadisticas/ (Tendencias, Distribucion, Grafica, Sankey), Reportes.tsx, reportes.css, SaludFinanciera.tsx"],
    ["Yala IA, entrada, Cuentas y Ajustes", "El chat con la Gota, la pantalla de entrar y las dos que faltan con el mismo estilo.", "ChatIA.tsx, chat-ia.css, App.tsx, QrLogin.tsx, Cuentas.tsx, CuentaDetalle.tsx, cuentas.css, Configurar.tsx, ajustes.css"],
    ["Hojas y repaso final", "Nuevo registro, búsqueda e importar; después, ancho medio, oscuro, contraste y textos largos en los 16 idiomas.", "Apuntar.tsx, apuntar.css, formulario.css, Hoja.tsx, Busqueda.tsx, Importar.tsx, importar.css"],
  ].map(([t, d, a], i) => `<tr><td>${i + 1}</td><td><b>${t}</b>${d}</td><td>${a}</td></tr>`).join("");

  // Voto
  const DEC = [
    ["panel", "¿Cómo se ordena el Panel?", "Las dos llevan lo mismo. Cambia qué manda.", [["A", "Dos columnas", "A la izquierda el mes, a la derecha lo que espera por ti."], ["B", "Portada", "La gráfica a todo el ancho y debajo tres tarjetas iguales."]], "A"],
    ["mascota", "¿Dónde vive la Gota?", "Cambia dónde la encuentras para preguntarle algo.", [["A", "En la barra lateral", "Siempre a la mano, sin tapar nada. En el celular va arriba, junto a la Bandeja."], ["B", "Flotando abajo a la derecha", "Como en el iPhone: abre el chat encima de cualquier pantalla. A ratos tapa parte del contenido."]], "A"],
    ["oscuro", "¿Qué oscuro usamos?", "Los dos son planos. El iPhone trae el azul noche de fábrica.", [["A", "Azul noche", "El color de fábrica del iPhone, sin el degradado de arriba."], ["B", "Negro", "El tema Oscuro que la web usa hoy."]], "A"],
    ["cuentas", "¿Dónde van tus cuentas?", "En ancho medio y en el celular van en una tira en el Panel.", [["A", "En la barra lateral", "Ves el saldo de cada una desde cualquier pantalla."], ["B", "En una tira en el Panel", "Como en el iPhone, y la barra queda más corta."]], "A"],
  ];
  const PANTS = [["panel", "Panel"], ["registros", "Registros"], ["bandeja", "Bandeja"], ["planificacion", "Planificación"], ["grupos", "Grupos"], ["estadisticas", "Estadísticas"], ["ia", "Yala IA"], ["marco", "Menú y barra"], ["celular", "Celular"]];
  $("decs").innerHTML = DEC.map(([k, t, p, o, r]) => `<fieldset class="dec" style="border:0;margin:0;padding:0"><h3>${t}</h3><p>${p}</p><div class="opc">${o.map(([v, n, d]) => `<label><input type="radio" id="v-${k}-${v}" name="${k}" value="${v}"><b>${n}${v === r ? "<em>Recomendada</em>" : ""}</b><span>${d}</span></label>`).join("")}</div><button type="button" class="ver" data-prueba="${k}">Ver mi elección en la maqueta</button></fieldset>`).join("");
  $("pants").innerHTML = PANTS.map(([k, t]) => `<div><b>${t}</b><div class="ops" role="group" aria-label="${t}"><button type="button" data-pv="${k}:si" aria-pressed="false">Me gusta</button><button type="button" data-pv="${k}:cambiar" aria-pressed="false">Cambiar</button></div><input id="v-n-${k}" data-pn="${k}" aria-label="Comentario de ${t}" placeholder="Comentario"></div>`).join("");
  let voto = { decisiones: {}, pantallas: {}, nota: "", veredicto: "" }, db = null, t = 0, tocado = false;
  const LOCAL = "yala-web-rediseno-voto";
  const est = (x) => { $("v-est").textContent = x; };
  const muestra = () => {
    DEC.forEach(([k]) => { const v = voto.decisiones[k]; if (v && $(`v-${k}-${v}`)) $(`v-${k}-${v}`).checked = true; });
    PANTS.forEach(([k]) => { const p = voto.pantallas[k] || {}; document.querySelectorAll(`[data-pv^="${k}:"]`).forEach((b) => b.setAttribute("aria-pressed", b.dataset.pv === `${k}:${p.v}`)); const i = $(`v-n-${k}`); if (document.activeElement !== i) i.value = p.nota || ""; });
    if (document.activeElement !== $("v-nota")) $("v-nota").value = voto.nota || "";
    if (voto.veredicto) est(voto.veredicto === "aprobado" ? "Diseño aprobado." : "Quedó como «hay que cambiarlo».");
  };
  const guarda = () => {
    tocado = true; try { localStorage.setItem(LOCAL, JSON.stringify(voto)); } catch {}
    clearTimeout(t); est("Guardando…");
    t = setTimeout(async () => {
      if (!db) return est("Guardado en este navegador. Usa «Copiar mi voto» y pégalo en el chat.");
      try { await db.doc("votos/jurgen").set({ ...voto, cuando: new Date().toISOString() }); est(voto.veredicto === "aprobado" ? "Guardado. Diseño aprobado." : voto.veredicto ? "Guardado. Quedó como «hay que cambiarlo»." : "Guardado."); }
      catch { est("No se pudo guardar. Usa «Copiar mi voto» y pégalo en el chat."); }
    }, 500);
  };
  const f = $("form-voto");
  f.addEventListener("submit", (e) => e.preventDefault());
  f.addEventListener("change", (e) => { if (e.target.type === "radio") { voto.decisiones[e.target.name] = e.target.value; S.v[e.target.name] = e.target.value; pinta(); guarda(); } });
  f.addEventListener("input", (e) => { const k = e.target.dataset.pn; if (k) { voto.pantallas[k] = { ...voto.pantallas[k], nota: e.target.value }; guarda(); } else if (e.target.id === "v-nota") { voto.nota = e.target.value; guarda(); } });
  f.addEventListener("click", (e) => {
    const p = e.target.closest("[data-pv]"), q = e.target.closest("[data-prueba]");
    if (p) { const [k, v] = p.dataset.pv.split(":"); voto.pantallas[k] = { ...voto.pantallas[k], v }; muestra(); guarda(); }
    if (q) { S.p = "panel"; S.estado = "datos"; if (q.dataset.prueba === "oscuro") S.tema = "oscuro"; pinta(); sube(); }
  });
  $("v-si").onclick = () => { voto.veredicto = "aprobado"; guarda(); };
  $("v-no").onclick = () => { voto.veredicto = "cambiar"; guarda(); };
  $("v-copia").onclick = async () => {
    const x = ["Mi voto · Rediseño de Yala web", ...DEC.map(([k, q, , o]) => `${q} ${(o.find((y) => y[0] === voto.decisiones[k]) || [, "sin elegir"])[1]}`), ...PANTS.filter(([k]) => voto.pantallas[k]).map(([k, n]) => `${n}: ${{ si: "me gusta", cambiar: "cambiar" }[voto.pantallas[k].v] || ""} ${voto.pantallas[k].nota || ""}`), voto.nota && `Nota: ${voto.nota}`, voto.veredicto && `Veredicto: ${voto.veredicto}`].filter(Boolean).join("\n");
    try { await navigator.clipboard.writeText(x); est("Copiado. Pégalo en el chat."); } catch { est("Tu navegador no dejó copiar."); }
  };
  try { const l = JSON.parse(localStorage.getItem(LOCAL) || "null"); if (l) voto = { ...voto, ...l }; } catch {}
  muestra();
  (async () => {
    db = (await window.claude?.use?.("db")) || null; if (!db) return;
    try { const s = await db.doc("votos/jurgen").get(); if (s.exists && !tocado) { const d = s.data(); voto = { decisiones: { ...d.decisiones }, pantallas: { ...d.pantallas }, nota: d.nota || "", veredicto: d.veredicto || "" }; muestra(); } else if (tocado) guarda(); } catch {}
  })();
  new ResizeObserver(() => { $("nota-ancho").hidden = S.ancho !== "escritorio" || vent.clientWidth > 1120; }).observe(vent);
  vent.dataset.ancho = "escritorio"; pinta();
}
