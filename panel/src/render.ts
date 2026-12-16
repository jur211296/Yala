import { dec, escapeHtml as e, int } from "./format";
import type { Bar, Card, PanelView, Point, Seg } from "./view";

/**
 * La página. Estilo de la maqueta aprobada (`docs/telemetria/maqueta-panel.html`): secciones con su frase arriba y
 * tarjetas debajo, claro y oscuro. Sin JavaScript y sin nada de fuera salvo las fuentes de Google.
 * Todo texto que viene de datos pasa por `escapeHtml`.
 *
 * Desde el 16-dic-2026 (card «Panel de telemetría: sin staging, a todo el ancho y con gráficas grandes»): la página usa
 * todo el ancho (los párrafos conservan su medida de lectura); cada gráfica lleva ejes, etiquetas y un tooltip por
 * punto o barra (el `<title>` del SVG o del elemento, nativo, sin JavaScript); y «Ver en grande» (`<details>`) abre la
 * tarjeta a todo el ancho con la cifra de cada punto escrita.
 */
const CSS = `
:root{--bg:#f5f5fa;--surface:#fff;--ink:#17172a;--muted:#5d5f78;--line:#e2e2ee;--accent:#6063f1;--accent-soft:#ececfe;--ok:#1f8a5b;--warn:#b26a00;--bad:#c2384a;--pending:#7c4ddb;--pending-soft:#f2ecfe;
--f-display:"Bricolage Grotesque","Avenir Next",system-ui,sans-serif;--f-body:"Instrument Sans",-apple-system,"Segoe UI",sans-serif;--f-data:"JetBrains Mono",ui-monospace,"SF Mono",monospace}
@media (prefers-color-scheme:dark){:root:not([data-theme="light"]){--bg:#11121b;--surface:#1a1b28;--ink:#ececf6;--muted:#a3a5bf;--line:#2b2c3d;--accent:#8b8dff;--accent-soft:#24254a;--ok:#4cc58d;--warn:#e6a23c;--bad:#ff6b7d;--pending:#b79bff;--pending-soft:#2a2140;color-scheme:dark}}
:root[data-theme="dark"]{--bg:#11121b;--surface:#1a1b28;--ink:#ececf6;--muted:#a3a5bf;--line:#2b2c3d;--accent:#8b8dff;--accent-soft:#24254a;--ok:#4cc58d;--warn:#e6a23c;--bad:#ff6b7d;--pending:#b79bff;--pending-soft:#2a2140;color-scheme:dark}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--ink);font-family:var(--f-body);font-size:15px;line-height:1.5;padding:0 max(16px,env(safe-area-inset-right,0px)) 48px max(16px,env(safe-area-inset-left,0px))}
.wrap{width:100%;max-width:2200px;margin:0 auto;display:grid;gap:40px;padding-inline:clamp(0px,2vw,24px)}
h1,h2{font-family:var(--f-display);text-wrap:balance;margin:0;letter-spacing:-.01em}
h1{font-size:clamp(28px,6vw,40px);font-weight:700}h2{font-size:24px;font-weight:700}
p{margin:0;max-width:66ch}
.eyebrow{font-family:var(--f-data);font-size:11px;letter-spacing:.08em;text-transform:uppercase;color:var(--muted)}
header.top{padding-top:28px;display:grid;gap:10px}
nav.sec{position:sticky;top:0;z-index:5;background:var(--bg);padding-block:10px;display:flex;gap:6px;overflow-x:auto;border-bottom:1px solid var(--line);scrollbar-width:none}
nav.sec a{text-decoration:none;color:var(--ink);font-weight:500;font-size:14px;padding:6px 12px;border-radius:999px;white-space:nowrap}
nav.sec a:hover,nav.sec a:focus-visible{background:var(--accent-soft);color:var(--accent);outline:none}
section.s{display:grid;gap:16px;scroll-margin-top:64px}
.lead{font-family:var(--f-display);font-size:clamp(19px,3.6vw,23px);line-height:1.3;font-weight:500;max-width:40ch}
.lead b{color:var(--accent);font-weight:700}
.cards{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(340px,100%),1fr));gap:14px}
.card.wide,.card:has(>details[open]){grid-column:1/-1}
.card:has(>details[open])>.chart,.card:has(>details[open])>.bars{display:none}
.card{background:var(--surface);border:1px solid var(--line);border-radius:14px;padding:16px;display:grid;gap:8px;align-content:start;min-width:0}
.card.pending{border-style:dashed}
.row{display:flex;justify-content:space-between;align-items:baseline;gap:8px;flex-wrap:wrap}
.k{font-size:13px;color:var(--muted);font-weight:500}
.chip{font-family:var(--f-data);font-size:11px;padding:3px 8px;border-radius:999px;white-space:nowrap;border:1px solid transparent}
.chip.medido{background:var(--accent-soft);color:var(--accent)}.chip.servidor{color:var(--muted);border-color:var(--line)}.chip.pending{background:var(--pending-soft);color:var(--pending)}
.num{font-family:var(--f-data);font-size:30px;font-weight:600;font-variant-numeric:tabular-nums;line-height:1.1}
.num small{font-size:14px;color:var(--muted);font-weight:400}
.delta{font-family:var(--f-data);font-size:12px}.up{color:var(--ok)}.down{color:var(--bad)}.flat{color:var(--muted)}
.say{font-size:14px}.note{font-size:13px;color:var(--muted)}
.chart{width:100%;height:auto;display:block;overflow:visible}
.chart text{font-family:var(--f-data);font-size:11px;fill:var(--muted)}
.chart .grid{stroke:var(--line);stroke-width:1}
.chart .line{fill:none;stroke:var(--accent);stroke-width:2.5;stroke-linejoin:round;stroke-linecap:round}
.chart .area{fill:var(--accent-soft);opacity:.7}
.chart .last{fill:var(--accent)}
.chart text.val{fill:var(--ink);font-weight:600}
.chart .col rect.hit{fill:transparent}
.chart .col circle{fill:var(--accent);opacity:0}
.chart .col line{stroke:var(--accent);stroke-width:1;opacity:0}
.chart .col:hover circle,.chart .col:hover line{opacity:1}
.chart .col:hover rect.hit{fill:var(--accent-soft);opacity:.35}
.chart.big rect.colbar{fill:var(--accent);opacity:.85}
.chart.big .col:hover rect.colbar{opacity:1}
.chart.big text.val{font-size:12px}
details.more{border-top:1px solid var(--line);padding-top:8px}
details.more>summary{cursor:pointer;font-size:13px;color:var(--accent);font-weight:600;list-style:none}
details.more>summary::-webkit-details-marker{display:none}
details.more>summary::before{content:"⤢ ";}
details.more[open]>summary::before{content:"✕ ";}
details.more[open]>summary .open{display:none}details.more:not([open])>summary .close{display:none}
details.more>div{padding-top:12px;display:grid;gap:12px}
.tbl{width:100%;border-collapse:collapse;font-size:14px}
.tbl th{text-align:left;font-weight:600;color:var(--muted);font-size:12px;border-bottom:1px solid var(--line);padding:6px 8px}
.tbl td{padding:8px;border-bottom:1px solid var(--line);font-variant-numeric:tabular-nums}
.tbl td:nth-child(n+3),.tbl th:nth-child(n+3){text-align:right;font-family:var(--f-data)}
.tbl tr:hover td{background:var(--accent-soft)}
.tblwrap{overflow-x:auto}
.bars{display:grid;gap:6px}
.bar{display:grid;grid-template-columns:minmax(0,12em) 1fr 6.5em;gap:8px;align-items:center;font-size:13px}
.bars.big{gap:10px}.bars.big .bar{font-size:15px;grid-template-columns:minmax(0,18em) 1fr 8em}.bars.big .bar i{height:16px}
.bar:hover span{color:var(--ink)}
.bar span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;color:var(--muted)}
.bar i{display:block;height:8px;border-radius:4px;background:var(--accent);min-width:2px}
.bar.warn i{background:var(--warn)}.bar.bad i{background:var(--bad)}.bar.ok i{background:var(--ok)}
.bar b{font-family:var(--f-data);font-weight:600;text-align:right;font-variant-numeric:tabular-nums}
footer{border-top:1px solid var(--line);padding-top:16px;display:grid;gap:6px;font-size:13px;color:var(--muted)}
.empty{padding:28px 0;display:grid;gap:10px}
`;

const TAG_TEXT: Record<Card["tag"], string> = { medido: "medido", servidor: "del servidor", "sin datos": "sin datos aún" };

function segs(lead: Seg[]): string {
  return lead.map((s) => (s.b ? `<b>${e(s.t)}</b>` : e(s.t))).join("");
}

/** Etiquetas del eje Y: 0, la mitad y el máximo, escritas con la misma forma que la cifra de los puntos. */
function yTicks(max: number): number[] {
  return [0, max / 2, max];
}

function axisMax(points: Point[]): number {
  return Math.max(1, ...points.map((p) => p.value));
}

/** Gráfica de línea de la tarjeta: ejes, máximo y último valor escritos, tooltip por punto. */
function lineChart(points: Point[]): string {
  if (points.length < 2) return "";
  const W = 400, H = 170, l = 30, r = 40, t = 12, b = 24;
  const max = axisMax(points);
  const x = (i: number) => l + (i / (points.length - 1)) * (W - l - r);
  const y = (v: number) => t + (1 - v / max) * (H - t - b);
  const step = (W - l - r) / (points.length - 1);
  const line = points.map((p, i) => `${x(i).toFixed(1)},${y(p.value).toFixed(1)}`).join(" ");
  const area = `${x(0).toFixed(1)},${y(0).toFixed(1)} ${line} ${x(points.length - 1).toFixed(1)},${y(0).toFixed(1)}`;
  const grid = yTicks(max)
    .map((v) => `<line class="grid" x1="${l}" x2="${W - r}" y1="${y(v).toFixed(1)}" y2="${y(v).toFixed(1)}"/><text x="${l - 6}" y="${(y(v) + 4).toFixed(1)}" text-anchor="end">${e(fmtTick(v, points))}</text>`)
    .join("");
  const xl = [0, Math.floor((points.length - 1) / 2), points.length - 1]
    .map((i, k) => `<text x="${x(i).toFixed(1)}" y="${H - 6}" text-anchor="${k === 0 ? "start" : k === 2 ? "end" : "middle"}">${e(points[i].label)}</text>`)
    .join("");
  const cols = points
    .map(
      (p, i) =>
        `<g class="col"><title>${e(p.label)}: ${e(p.display)}</title><rect class="hit" x="${(x(i) - step / 2).toFixed(1)}" y="${t}" width="${step.toFixed(1)}" height="${H - t - b}"/>` +
        `<line x1="${x(i).toFixed(1)}" x2="${x(i).toFixed(1)}" y1="${t}" y2="${y(0).toFixed(1)}"/><circle cx="${x(i).toFixed(1)}" cy="${y(p.value).toFixed(1)}" r="4"/></g>`,
    )
    .join("");
  const lastP = points[points.length - 1];
  const last = `<circle class="last" cx="${x(points.length - 1).toFixed(1)}" cy="${y(lastP.value).toFixed(1)}" r="3.5"/><text class="val" x="${(x(points.length - 1) + 6).toFixed(1)}" y="${(y(lastP.value) + 4).toFixed(1)}">${e(lastP.display)}</text>`;
  return `<svg class="chart" viewBox="0 0 ${W} ${H}" role="img" aria-label="${e(`${points[0].label} a ${lastP.label}; último ${lastP.display}`)}">${grid}<polygon class="area" points="${area}"/><polyline class="line" points="${line}"/>${xl}${last}${cols}</svg>`;
}

/** La misma serie en grande: una columna por punto con su cifra encima y su día debajo, tooltip en cada una. */
function bigChart(points: Point[]): string {
  if (points.length < 2) return "";
  const n = points.length;
  const colW = 44, W = Math.max(720, n * colW + 50), H = 320, l = 40, t = 24, b = 66;
  const max = axisMax(points);
  const cw = (W - l - 10) / n;
  const y = (v: number) => t + (1 - v / max) * (H - t - b);
  const grid = yTicks(max)
    .map((v) => `<line class="grid" x1="${l}" x2="${W - 10}" y1="${y(v).toFixed(1)}" y2="${y(v).toFixed(1)}"/><text x="${l - 6}" y="${(y(v) + 4).toFixed(1)}" text-anchor="end">${e(fmtTick(v, points))}</text>`)
    .join("");
  const cols = points
    .map((p, i) => {
      const cx = l + i * cw + cw / 2;
      const top = y(p.value);
      const bw = Math.max(4, cw * 0.62);
      return (
        `<g class="col"><title>${e(p.label)}: ${e(p.display)}</title><rect class="hit" x="${(l + i * cw).toFixed(1)}" y="${t - 18}" width="${cw.toFixed(1)}" height="${H - t - b + 18}"/>` +
        `<rect class="colbar" x="${(cx - bw / 2).toFixed(1)}" y="${top.toFixed(1)}" width="${bw.toFixed(1)}" height="${Math.max(0, y(0) - top).toFixed(1)}" rx="3"/>` +
        `<text class="val" x="${cx.toFixed(1)}" y="${(top - 6).toFixed(1)}" text-anchor="middle">${e(p.display)}</text>` +
        `<text x="${cx.toFixed(1)}" y="${H - b + 16}" text-anchor="end" transform="rotate(-40 ${cx.toFixed(1)} ${H - b + 16})">${e(p.label)}</text></g>`
      );
    })
    .join("");
  return `<div class="tblwrap"><svg class="chart big" viewBox="0 0 ${W} ${H}" style="min-width:${Math.min(W, 1200)}px" role="img" aria-label="${e(`${points[0].label} a ${points[n - 1].label}`)}">${grid}${cols}</svg></div>`;
}

/** Marca del eje con decimales solo si la serie los usa («35,3»), y entera si no. */
function fmtTick(v: number, points: Point[]): string {
  return points.some((p) => p.display.includes(",")) ? dec(v) : int(v);
}

function tableHtml(t: NonNullable<Card["table"]>): string {
  return `<div class="tblwrap"><table class="tbl"><thead><tr>${t.head.map((h) => `<th>${e(h)}</th>`).join("")}</tr></thead><tbody>${t.rows
    .map((r) => `<tr>${r.map((c) => `<td>${e(c)}</td>`).join("")}</tr>`)
    .join("")}</tbody></table></div>`;
}

function barsHtml(list: Bar[], big = false): string {
  if (!list.length) return "";
  const max = Math.max(1, ...list.map((b) => b.value));
  return `<div class="bars${big ? " big" : ""}">${list
    .map((b) => {
      const w = Math.max(1, Math.round((b.value / max) * 100));
      const tip = b.title ?? `${b.label}: ${b.display}`;
      return `<div class="bar${b.level && b.level !== "info" ? ` ${b.level}` : ""}" title="${e(tip)}"><span>${e(b.label)}</span><i style="width:${w}%"></i><b>${e(b.display)}</b></div>`;
    })
    .join("")}</div>`;
}

function card(c: Card): string {
  const pending = c.tag === "sin datos";
  const chart = c.spark ? lineChart(c.spark) : "";
  // «Ver en grande»: la serie en columnas con cada cifra, o las barras más grandes. Las tarjetas con tabla ya van a todo
  // el ancho y no lo necesitan.
  const more =
    c.spark && c.spark.length >= 2
      ? bigChart(c.spark)
      : c.bars && c.bars.length > 0 && !c.table
        ? barsHtml(c.bars, true)
        : "";
  return `<div class="card${pending ? " pending" : ""}${c.table ? " wide" : ""}">
<div class="row"><span class="k">${e(c.title)}</span><span class="chip ${pending ? "pending" : c.tag}">${TAG_TEXT[c.tag]}</span></div>
${c.big !== undefined ? `<div class="row"><span class="num">${e(c.big)}${c.bigSmall ? ` <small>${e(c.bigSmall)}</small>` : ""}</span>${c.delta ? `<span class="delta ${c.delta.dir}">${e(c.delta.text)}</span>` : ""}</div>` : ""}
${chart}${c.bars ? barsHtml(c.bars) : ""}${c.table ? tableHtml(c.table) : ""}
${c.say ? `<p class="say">${e(c.say)}</p>` : ""}${c.note ? `<p class="note">${e(c.note)}</p>` : ""}
${more ? `<details class="more"><summary><span class="open">Ver en grande</span><span class="close">Cerrar</span></summary><div>${more}</div></details>` : ""}
</div>`;
}

export function renderPage(view: PanelView, footer: { throughDay: string | null; lastRun: string; generatedAt: string }): string {
  const head = `<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>Panel de Yala</title><meta name="robots" content="noindex">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Bricolage+Grotesque:wght@500;700&family=Instrument+Sans:wght@400;500;600&family=JetBrains+Mono:wght@400;600&display=swap">
<style>${CSS}</style></head><body><div class="wrap">`;
  const foot = `<footer><p>Al día hasta el ${e(footer.throughDay ?? "—")} (UTC). ${e(footer.lastRun)}</p>
<p>Nada que identifique a nadie: ni correo, ni cuenta, ni montos, ni textos. Un corte con menos de 3 aparatos se pinta «menos de 3».</p>
<p>Generado ${e(footer.generatedAt)}.</p></footer></div></body></html>`;

  if (!view.hasData) {
    return `${head}<header class="top"><span class="eyebrow">Panel de Yala</span><h1>Panel de Yala</h1></header>
<div class="empty"><p class="lead">Todavía no hay ningún día resumido.</p><p class="note">El resumen corre cada madrugada (06:00 UTC). La primera corrida rellena los últimos 85 días.</p></div>${foot}`;
  }
  const nav = view.sections.map((s) => `<a href="#${s.id}">${e(s.title)}</a>`).join("");
  const body = view.sections
    .map((s) => `<section class="s" id="${s.id}"><h2>${e(s.title)}</h2><p class="lead">${segs(s.lead)}</p><div class="cards">${s.cards.map(card).join("")}</div></section>`)
    .join("");
  return `${head}<header class="top"><span class="eyebrow">Semana ${e(view.week.label)}</span><h1>Panel de Yala</h1>
<p>Cada número va con una frase que se entiende sin saber de métricas. «Medido» sale de lo que mandan la app y el servidor; «del servidor», de contar en la base o en los avisos de Apple.</p></header>
<nav class="sec" aria-label="Secciones">${nav}</nav>${body}${foot}`;
}
