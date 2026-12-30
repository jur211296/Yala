/**
 * Lo que se hace con el dinero de las metas desde la web, además de agregar y retirar (YAL-851). Port de `MetasServicio.usar`,
 * `responderBaja` y `registrarInteres`, y de `CuentaInteresView.guardarTasa`:
 *
 * - «Usar» (`usar`): un gasto de la cuenta con `meta_ref = uso:<META>`. Baja la meta y no cuenta en los presupuestos.
 * - «¿De qué meta salen?» (`salio`): descuenta de la meta elegida lo que la cuenta bajó de más, hasta lo que tiene ahí.
 * - La TREA y el depósito a plazo de una cuenta (`tasa`).
 * - «Registrar interés» (`interes`): un ingreso con `meta_ref = interes` y su reparto entre las metas de la cuenta. Son varias
 *   escrituras: si una falla, se deshacen las anteriores.
 *
 * Los topes y las cifras salen de la misma lectura que pinta la pantalla (`lecturas/metas.ts`).
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { loadPrefs, zoneOf } from "../../../shared-core/src/toolCore";
import { crear } from "./escrituraMovimientos";
import { NOTA_MAX } from "./topes";
import { empaquetar } from "./escrituraPersonal";
import { movimientoRaw, movimientosGuardados } from "./escrituraPlanificacion";
import { metas as leerMetas, type Metas } from "./lecturas/metas";
import { cents, Estado, INTERES, repartoDeInteres, USO } from "./lecturas/metasCalculo";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);
const entrada = (campo: string) => ({ ok: false, error: "invalid", campo }) as const;
const NO_ESTA: RespuestaDeEscritura = { ok: false, error: "not_found" };
const hecho = (body: Record<string, unknown>): RespuestaDeEscritura => ({ ok: true, status: 200, body });
const cuerpoDe = (p: PeticionDeEscritura) => (p.cuerpo && typeof p.cuerpo === "object" ? p.cuerpo : {}) as Record<string, unknown>;
const zona = async (p: PeticionDeEscritura) => (await zoneOf(p.lector, {}, loadPrefs(p.lector))).tz;

/** Los movimientos guardados de una meta; `null` si no está; `"ilegible"`, y entonces no se reescriben: se perdería su historia. */
async function movimientos(p: PeticionDeEscritura, meta: string): Promise<{ raw: string | null; lista: unknown[] } | null | "ilegible"> {
  const [f] = await p.lector.reader.one<{ movements_raw: string | null }>("savings_goals", [["select", "sync_id,movements_raw"], NOT_DELETED, ["sync_id", `eq.${meta}`]], 1);
  if (!f) return null;
  const lista = movimientosGuardados(f.movements_raw);
  return lista ? { raw: f.movements_raw, lista } : "ilegible";
}

async function guardarMovimientos(p: PeticionDeEscritura, meta: string, raw: string | null): Promise<RespuestaDeEscritura | null> {
  const e = empaquetar("savings_goals", { movements_raw: raw });
  if (!e.ok) return entrada(e.campo);
  const r = await p.rpc("web_upsert_savings_goal", { p_sync_id: meta, p_fields: e.campos, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? null : r;
}

const metaDe = (foto: Metas, id: string) => foto.metas.find((m) => m.id.toLowerCase() === id);

/** `POST /api/metas/usar {id, cuenta, importe, fecha, nota?, subcategoria?}`. Sin descripción, el nombre de la meta. */
async function usar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const c = cuerpoDe(p);
  const [id, cuenta] = [uuid(c.id), uuid(c.cuenta)];
  if (!id) return entrada("id");
  const foto = await leerMetas(p.lector);
  const meta = metaDe(foto, id);
  if (!meta) return NO_ESTA;
  const donde = meta.por_cuenta.find((x) => x.id === cuenta && x.nombre !== null);
  if (!donde) return entrada("cuenta");
  const importe = typeof c.importe === "number" ? c.importe : 0;
  if (cents(importe) > Math.max(0, cents(donde.monto))) return entrada("monto_tope");
  // Como el selector de la app: hasta hoy.
  if (typeof c.fecha !== "string" || c.fecha > foto.hoy) return entrada("fecha");
  const nota = typeof c.nota === "string" && c.nota.trim() ? c.nota : [...meta.nombre].slice(0, NOTA_MAX).join("");
  return crear({ ...p, cuerpo: { tipo: "gasto", importe, divisa: donde.divisa, cuenta: donde.id, fecha: c.fecha, nota, subcategoria: c.subcategoria ?? null } }, { meta_ref: `${USO}${id.toUpperCase()}` });
}

/** `POST /api/metas/salio {id, cuenta}`: de esta meta salió lo que la cuenta bajó de más. */
async function salio(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const c = cuerpoDe(p);
  const [id, cuenta] = [uuid(c.id), uuid(c.cuenta)];
  if (!id) return entrada("id");
  const foto = await leerMetas(p.lector);
  if (!foto.baja || foto.baja.cuenta !== cuenta) return entrada("cuenta");
  const tiene = Math.max(0, cents(metaDe(foto, id)?.por_cuenta.find((x) => x.id === cuenta)?.monto ?? 0));
  const descuento = Math.min(cents(foto.baja.faltan), tiene);
  if (descuento <= 0) return entrada("id");
  const m = await movimientos(p, id);
  if (!m) return NO_ESTA;
  if (m === "ilegible") return { ok: false, error: "not_allowed" };
  const fallo = await guardarMovimientos(p, id, JSON.stringify([...m.lista, movimientoRaw("baja", cuenta!, descuento, p.nowMs)]));
  return fallo ?? hecho({ id, descontado: descuento / 100 });
}

const DIA = /^\d{4}-\d{2}-\d{2}$/;

/** `POST /api/metas/tasa {cuenta, trea, vence}`: la TREA como fracción (0.045 es 4.5 %) y el día en que vence el plazo; `null` los quita. */
async function tasa(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const c = cuerpoDe(p);
  const cuenta = uuid(c.cuenta);
  if (!cuenta) return entrada("cuenta");
  const trea = c.trea === null ? null : typeof c.trea === "number" && Number.isFinite(c.trea) && c.trea >= 0 && c.trea <= 10 ? c.trea : undefined;
  if (trea === undefined) return entrada("trea");
  const vence = c.vence === null ? null : typeof c.vence === "string" && DIA.test(c.vence) && !Number.isNaN(Date.parse(c.vence)) ? (c.vence as Day) : undefined;
  if (vence === undefined) return entrada("vence");
  const e = empaquetar("accounts", { annual_yield_rate: trea && trea > 0 ? trea : null, term_deposit_maturity: vence ? zonedDayStartUtc(vence, await zona(p)).toISOString() : null });
  if (!e.ok) return entrada(e.campo);
  const [f] = await p.lector.reader.one<{ sync_id: string }>("accounts", [["select", "sync_id"], NOT_DELETED, ["sync_id", `eq.${cuenta}`]], 1);
  if (!f) return NO_ESTA;
  const r = await p.rpc("web_upsert_account", { p_sync_id: cuenta, p_fields: e.campos, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? hecho({ id: cuenta }) : r;
}

/** `POST /api/metas/interes {cuenta, importe, nota}`: el interés que pagó el banco, con fecha de hoy. `nota`: «Intereses», en el idioma de la página. */
async function interes(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const c = cuerpoDe(p);
  const foto = await leerMetas(p.lector);
  const cuenta = foto.cuentas.find((x) => x.id === uuid(c.cuenta));
  if (!cuenta) return entrada("cuenta");
  const importe = typeof c.importe === "number" ? c.importe : 0;
  const e = new Estado();
  for (const m of foto.metas) for (const x of m.por_cuenta) e.sumar(m.id.toLowerCase(), x.id, cents(x.monto));
  const suyas = foto.metas.filter((m) => m.por_cuenta.some((x) => x.id === cuenta.id)).map((m) => m.id.toLowerCase());
  const partes = Object.entries(repartoDeInteres(cents(importe), cents(cuenta.saldo), cuenta.id, suyas, e)).filter(([, parte]) => parte > 0);
  const leidas: { meta: string; raw: string | null; nuevo: string }[] = [];
  for (const [meta, parte] of partes) {
    const m = await movimientos(p, meta);
    if (!m || m === "ilegible") return { ok: false, error: "not_allowed" };
    leidas.push({ meta, raw: m.raw, nuevo: JSON.stringify([...m.lista, movimientoRaw("interes", cuenta.id, parte, p.nowMs)]) });
  }
  const hoy = dayInZone(new Date(p.nowMs), await zona(p));
  const creado = await crear({ ...p, cuerpo: { tipo: "ingreso", importe, divisa: cuenta.divisa || null, cuenta: cuenta.id, fecha: hoy, nota: c.nota, subcategoria: null } }, { meta_ref: INTERES });
  if (!creado.ok) return creado;
  for (const [i, x] of leidas.entries()) {
    const fallo = await guardarMovimientos(p, x.meta, x.nuevo);
    if (!fallo) continue;
    for (const y of leidas.slice(0, i)) await guardarMovimientos(p, y.meta, y.raw ?? "");
    const fuera = await p.rpc("web_delete_tx_item", { p_sync_id: (creado.body as { id: string }).id, p_row_hlc: p.reloj.siguiente() });
    if (!fuera.ok) console.error(JSON.stringify({ evento: "web_interes_sin_retirar", motivo: fuera.error }));
    return fallo;
  }
  return creado;
}

export const USAR_META: RutaDeEscritura = { escribir: usar };
export const SALIO_DE_META: RutaDeEscritura = { escribir: salio };
export const TASA_DE_CUENTA: RutaDeEscritura = { escribir: tasa };
export const REGISTRAR_INTERES: RutaDeEscritura = { escribir: interes };
