// Saca las capturas de una guía publicada: abre el artifact sin cuenta (Chrome con perfil vacío, ventana
// fuera de pantalla), entra en el frame de la página, lee el bloque <script id="data"> a trozos (de una
// vez llega cortado) y escribe {id: data URI} de cada ítem con `img`.
//
// Uso (en una máquina con Google Chrome, la Max): node extraer_capturas.mjs <url-del-artifact> capturas.json
// Solo funciona con un artifact público. Después: python3 construir.py salida.html capturas.json
import { spawn } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const [url, salida] = process.argv.slice(2);
if (!url || !salida) { console.error("uso: node extraer_capturas.mjs <url> <capturas.json>"); process.exit(2); }
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const perfil = mkdtempSync(join(tmpdir(), "guia-capturas-"));
const puerto = 9300 + Math.floor(Math.random() * 500);
const chrome = spawn(CHROME, [`--user-data-dir=${perfil}`, `--remote-debugging-port=${puerto}`, "--no-first-run",
  "--no-default-browser-check", "--window-position=-3000,-3000", "--window-size=1400,900", "about:blank"], { stdio: "ignore" });
const dormir = (ms) => new Promise((r) => setTimeout(r, ms));
const lista = async () => (await fetch(`http://127.0.0.1:${puerto}/json/list`)).json();
function cdp(wsUrl) {
  const ws = new WebSocket(wsUrl); let id = 0; const pend = new Map();
  ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { pend.get(d.id)(d); pend.delete(d.id); } };
  const listo = new Promise((r) => (ws.onopen = r));
  const call = async (method, params = {}) => { await listo; const i = ++id; ws.send(JSON.stringify({ id: i, method, params })); return new Promise((r) => pend.set(i, r)); };
  return { call, cerrar: () => ws.close() };
}
const evaluar = async (f, expression) => (await f.call("Runtime.evaluate", { expression, returnByValue: true })).result?.result?.value;
function fin(codigo) { try { chrome.kill("SIGTERM"); } catch {} setTimeout(() => { try { rmSync(perfil, { recursive: true, force: true }); } catch {} process.exit(codigo); }, 1500); }

try {
  let p; for (let i = 0; i < 40 && !p; i++) { try { p = (await lista()).find((t) => t.type === "page"); } catch {} await dormir(250); }
  const c = cdp(p.webSocketDebuggerUrl);
  await c.call("Page.navigate", { url });
  for (let i = 0; i < 60; i++) {
    await dormir(1500);
    for (const t of (await lista()).filter((t) => t.type === "iframe")) {
      const f = cdp(t.webSocketDebuggerUrl);
      const n = await evaluar(f, "(()=>{const d=document.getElementById('data');return d?d.textContent.length:0})()") || 0;
      if (!n) { f.cerrar(); continue; }
      let texto = "";
      for (let o = 0; o < n; o += 200000) texto += await evaluar(f, `document.getElementById('data').textContent.slice(${o}, ${o + 200000})`) || "";
      f.cerrar();
      if (texto.length !== n) throw new Error(`bloque incompleto: ${texto.length} de ${n}`);
      const imgs = Object.fromEntries(JSON.parse(texto).filter((x) => x.img).map((x) => [x.id, x.img]));
      writeFileSync(salida, JSON.stringify(imgs, Object.keys(imgs).sort(), 1));
      console.log(`${Object.keys(imgs).length} capturas → ${salida}`);
      fin(0); await dormir(5000);
    }
  }
  console.error("no encontré el bloque de datos (¿el artifact es público?)"); fin(1);
} catch (e) { console.error(String(e)); fin(1); }
