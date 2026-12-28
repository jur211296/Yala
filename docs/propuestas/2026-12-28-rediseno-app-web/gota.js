// La Gota (la mascota «Yala IA»), trazo a trazo desde Yala/App/DesignSystem/Mascota/MascotaDibujo.swift: mismo lienzo de
// 200 × 200, mismas caras y mismos objetos por estado. Los gestos, desde MascotaPose.swift, viven en estilo.css.
const Gota = (() => {
  const X = 100, Y = 134, W = 14, H = 20, IZQ = 82, DER = 118;
  const t = "#17151F";
  const ojo = (tipo, x) => {
    if (tipo === "feliz") return `<path d="M${x - 8.7} ${Y + 3} Q${x} ${Y - 12.4} ${x + 8.7} ${Y + 3}" fill="none" stroke="${t}" stroke-width="4.2" stroke-linecap="round"/>`;
    if (tipo === "cerrado") return `<path d="M${x - 8.4} ${Y} Q${x} ${Y + 7.6} ${x + 8.4} ${Y}" fill="none" stroke="${t}" stroke-width="4.2" stroke-linecap="round"/>`;
    const dx = tipo === "arriba" ? -2.5 : tipo === "derecha" ? 3.5 : 0, dy = tipo === "arriba" ? -3 : tipo === "derecha" ? 1.5 : 0;
    const h = H * (tipo === "grande" ? 1.14 : tipo === "sereno" ? 0.72 : 1);
    return `<ellipse cx="${x + dx}" cy="${Y + dy}" rx="${W / 2}" ry="${h / 2}" fill="${t}"/><circle cx="${x + dx - 1.96}" cy="${Y + dy - h * 0.2}" r="2.4" fill="#fff" opacity=".9"/>`;
  };
  const boca = (b) => {
    const y = Y + 22;
    if (b === "o") return `<ellipse cx="${X}" cy="${y + 2}" rx="3.4" ry="4.2" fill="${t}"/>`;
    const d = { chica: "M-6 0Q0 5 6 0", sonrisa: "M-10 -1Q0 10 10 -1", plana: "M-6 1L6 1", ondulada: "M-9 2Q-4.5 -2 0 2Q4.5 6 9 2", lado: "M-3 2Q3 4 8 -1" }[b];
    return `<path transform="translate(${X} ${y})" d="${d}" fill="none" stroke="${t}" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>`;
  };
  const cejas = (c) => {
    if (!c) return "";
    const y = Y - 21;
    const s = { curioso: [[IZQ - 6, y + 1, IZQ + 5, y], [DER - 5, y - 5, DER + 6, y - 8]], pensando: [[IZQ - 6, y - 4, IZQ + 5, y - 2], [DER - 5, y + 1, DER + 6, y + 1]], uy: [[IZQ - 6, y + 2, IZQ + 5, y - 3], [DER - 5, y - 3, DER + 6, y + 2]], sereno: [[IZQ - 6, y + 1, IZQ + 5, y + 1], [DER - 5, y + 1, DER + 6, y + 1]] }[c];
    return `<path d="${s.map((p) => `M${p[0]} ${p[1]}L${p[2]} ${p[3]}`).join("")}" stroke="${t}" stroke-width="3.4" stroke-linecap="round"/>`;
  };
  const CARAS = { reposo: ["abierto", "chica"], feliz: ["feliz", "sonrisa"], curioso: ["grande", "o", "curioso"], pensando: ["arriba", "lado", "pensando"], mira: ["derecha", "chica"], uy: ["abierto", "ondulada", "uy"], sereno: ["sereno", "plana", "sereno"], dormido: ["cerrado", "chica"] };
  const CARA_DE = { reposo: "reposo", bienvenida: "feliz", primerRegistro: "feliz", ayuda: "curioso", pensando: "pensando", sincronizando: "pensando", error: "uy", presupuestoPasado: "sereno", escucha: "mira", propone: "curioso", loHizo: "feliz", cuentaSinTomarPartido: "reposo", cuentasClaras: "feliz", invita: "curioso", hito: "feliz" };
  const CH = "M0 -14C2 -4 4 -2 14 0C4 2 2 4 0 14C-2 4 -4 2 -14 0C-4 -2 -2 -4 0 -14Z";
  const chispa = (x, y, s, c, k = "") => `<g transform="translate(${x} ${y}) scale(${s})"><path class="${k}" d="${CH}" fill="${c}"/></g>`;
  const papel = (x, y, w, h, r) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="#fff" stroke="#D9D5EA" stroke-width="2"/>`;
  const lin = (a, w = 3, c = "#8A87A8") => `<path d="${a.map((l) => `M${l[0]} ${l[1]}h${l[2]}`).join("")}" stroke="${c}" stroke-width="${w}" stroke-linecap="round"/>`;
  const estrella = (x, y, s, c) => `<path transform="translate(${x} ${y}) scale(${s})" d="M0 -10L3 -3L10 0L3 3L0 10L-3 3L-10 0L-3 -3Z" fill="${c}"/>`;
  const OBJ = {
    primerRegistro: `<g class="g-papel">${papel(88, 8, 24, 30, 4)}${lin([[93, 18, 14], [93, 24, 10], [93, 30, 12]], 2.4)}</g>`,
    ayuda: `<g class="g-pop">${papel(146, 20, 40, 38, 13)}<text x="166" y="48" text-anchor="middle" font-size="24" font-weight="700" fill="#4338CA" font-family="ui-rounded,system-ui">?</text></g>`,
    pensando: `<g class="g-puntos" fill="#8A87A8"><circle cx="152" cy="34" r="5"/><circle cx="165" cy="34" r="5"/><circle cx="178" cy="34" r="5"/></g>${chispa(40, 44, 0.8, "#F5A524", "g-tw")}`,
    sincronizando: `<g class="g-spin" fill="none" stroke="#8A87A8" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"><path d="M150 40a16 16 0 1 1 6 12"/><path d="M149 51L156 52L155 45"/></g>`,
    error: `<g class="g-pop"><circle cx="166" cy="40" r="20" fill="#fff" stroke="#D9D5EA" stroke-width="2"/><path d="M155 45Q155 36 164 36Q167 29 174 32Q181 33 180 41Q185 42 184 47ZM152 54L180 26" fill="none" stroke="#56536A" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></g>`,
    presupuestoPasado: `<rect x="182" y="60" width="12" height="120" rx="6" fill="#6063F1"/><rect class="g-pop" x="182" y="44" width="12" height="18" rx="6" fill="#F59E0B"/>`,
    bienvenida: `<g class="g-pop">${chispa(166, 38, 1.1, "#F5A524")}${chispa(34, 70, 0.6, "#00C2CB")}</g>`,
    escucha: `<g class="g-onda" fill="#6063F1">${[10, 22, 30, 18, 8].map((h, i) => `<rect x="${150 + i * 9}" y="${40 - h / 2}" width="5" height="${h}" rx="2.5"/>`).join("")}</g>`,
    propone: `<g class="g-pop">${papel(140, 14, 50, 40, 8)}${lin([[148, 26, 26], [148, 34, 20], [148, 42, 24]])}</g>${chispa(188, 14, 0.7, "#F5A524", "g-tw")}`,
    loHizo: `<g class="g-pop">${chispa(166, 40, 1.3, "#F5A524")}${chispa(144, 16, 0.55, "#00C2CB")}</g>`,
    cuentaSinTomarPartido: `<g class="g-bal" fill="none" stroke="#8A87A8" stroke-linecap="round" stroke-linejoin="round"><path stroke-width="3.4" d="M166 16V52M144 24H188M154 54H178"/><path stroke-width="2.6" d="M144 24L136 40H152ZM188 24L180 40H196Z"/></g>`,
    cuentasClaras: `<g class="g-pop"><circle cx="166" cy="40" r="19" fill="#0F7A4B"/><text x="166" y="47" text-anchor="middle" font-size="20" font-weight="800" fill="#fff" font-family="ui-rounded,system-ui">0</text></g>`,
    invita: `<g class="g-pop">${papel(144, 24, 42, 30, 5)}<path d="M146 27L165 42L184 27" fill="none" stroke="#6063F1" stroke-width="2.6" stroke-linejoin="round"/></g>`,
    hito: `<g class="g-pop">${estrella(40, 40, 1.1, "#F59E0B")}${estrella(164, 34, 1.3, "#00C2CB")}${estrella(178, 92, 0.8, "#FF4FA8")}${estrella(24, 96, 0.8, "#6063F1")}</g>`,
  };
  const SIL = "M100 28C115 52 158 84 158 124C158 158 132 182 100 182C68 182 42 158 42 124C42 84 85 52 100 28Z";
  /** estado, lado en px y movimiento: "" quieta · "saluda" un saltito al aparecer · "viva" respira y parpadea · "gesto" el ciclo de su estado. */
  return (estado = "reposo", lado = 56, mov = "") => {
    const [o, b, c] = CARAS[CARA_DE[estado] || "reposo"];
    return `<svg class="gota ${mov ? "m-" + mov : ""} e-${estado}" width="${lado}" height="${lado}" viewBox="0 0 200 200" aria-hidden="true"><ellipse cx="100" cy="190" rx="44" ry="5.5" fill="#000" opacity=".16"/><g class="g-todo"><g class="g-cuerpo"><path d="${SIL}" fill="url(#gota-c)"/><ellipse cx="130" cy="178" rx="70" ry="34" fill="#494BB7" opacity=".32" clip-path="url(#gota-s)"/><path d="M60 134Q60 112 71 97" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="6.5" stroke-linecap="round"/><rect x="84" y="78" width="32" height="7" rx="3.5" fill="#2B2D6C"/><path d="M86 88.5Q100 91.5 114 88.5" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="2.2" stroke-linecap="round"/></g><g class="g-ojos">${ojo(o, IZQ)}${ojo(o, DER)}</g>${cejas(c)}${boca(b)}</g>${OBJ[estado] || ""}</svg>`;
  };
})();
const chispaIA = (l = 14) => `<svg class="chispa" width="${l}" height="${l}" viewBox="-14 -14 28 28" role="img" aria-label="Lo preparó Yala IA"><path d="M0 -14C2 -4 4 -2 14 0C4 2 2 4 0 14C-2 4 -4 2 -14 0C-4 -2 -2 -4 0 -14Z" fill="#F5A524"/></svg>`;
