/**
 * La web con la nube de prueba, en un puerto local, para mirarla y sacar capturas:
 *   npx vite build && npx vite-node test/paridad2-prestamos-personas/servidor.ts [puerto] [antes]
 * Con `antes`, la nube no enseña la marca del préstamo: Estadísticas lo cuenta como hasta YAL-857.
 */
import { readFileSync } from "node:fs";
import { createServer } from "node:http";
import { extname } from "node:path";
import { abrir, AHORROS, BCP, DIEGO, pagoDe, PAGO, puente, YO } from "./nube";

const puerto = Number(process.argv[2] ?? 8857);
const nube = await abrir({
  sinColumnas: process.argv[3] === "antes",
  pagos: [
    pagoDe(PAGO.uno, YO, DIEGO, 500, "2027-01-03", { is_loan: true, note: "Pasaje a Cusco", loan_due_date: "2027-01-30T17:00:00.000Z" }),
    pagoDe(PAGO.dos, DIEGO, YO, 200, "2027-01-10"),
  ],
  sembrarMas: (s, ana) => s.seed("tx_items", ana, [...puente(1, PAGO.uno, "2027-01-03", -500, BCP), ...puente(2, PAGO.dos, "2027-01-10", 200, AHORROS)]),
});
const DIST = new URL("../../dist/client/", import.meta.url);
const TIPOS: Record<string, string> = { ".js": "text/javascript", ".css": "text/css", ".html": "text/html", ".svg": "image/svg+xml", ".png": "image/png", ".webp": "image/webp", ".woff2": "font/woff2" };
createServer(async (req, res) => {
  const ruta = req.url ?? "/";
  if (/^\/(api|auth)\//.test(ruta)) {
    const trozos: Buffer[] = [];
    for await (const t of req) trozos.push(t as Buffer);
    const cuerpo = Buffer.concat(trozos).toString();
    const r = req.method === "POST" ? await nube.pedir(ruta, cuerpo ? JSON.parse(cuerpo) : {}) : await nube.browser.request(ruta).then(async (x) => [x.status, await x.json().catch(() => null)] as const);
    res.writeHead(r[0], { "Content-Type": "application/json" });
    return res.end(JSON.stringify(r[1]));
  }
  const f = ruta.split("?")[0]!.slice(1);
  let datos: Buffer;
  try {
    datos = readFileSync(new URL(extname(f) ? f : "index.html", DIST));
  } catch {
    return res.writeHead(404).end();
  }
  res.writeHead(200, { "Content-Type": TIPOS[extname(f) || ".html"] ?? "application/octet-stream" });
  res.end(datos);
}).listen(puerto, () => console.log(`http://localhost:${puerto}`));
