/**
 * El orden de tus cuentas, cuáles suman en «Tu dinero hoy», el diseño de una tarjeta y sus otras divisas (YAL-869):
 *
 *   POST /api/cuentas/orden     {orden: [id, …]}                    las activas tuyas, en su orden nuevo
 *   POST /api/cuentas/dinero    {id, suma: true}                    si es dinero para usar
 *   POST /api/cuentas/diseno    {id, diseno: {…} | null}            `null`: su diseño original
 *   POST /api/cuentas/linea     {tarjeta, divisa, saldo?, idioma}   añade una línea en otra divisa
 *   POST /api/cuentas/vincular  {tarjeta, cuenta}                   una cuenta que ya existe pasa a ser su línea
 *   POST /api/cuentas/separar   {cuenta}                            la línea vuelve a ser una cuenta suelta
 *
 * Los tres primeros son preferencias que la app ya sincroniza, por las funciones de web9_24: cambian solo lo de esa cuenta y
 * conservan lo demás. Sin ella aplicada, 409 `escritura_apagada` y no se guarda nada. Las líneas van por `web_upsert_account`:
 * vincular y separar solo escriben el enlace, ningún movimiento cambia (`AccountLineService`).
 *
 * Una línea no cuenta para el límite del plan gratis: añadirla o vincularla nunca se frena; separarla sí, porque pasa a contar.
 */
import { lineNode, resolveLines } from "../../../shared-core/src/logic/accountLines";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { empaquetar, type WebRpc } from "./escrituraPersonal";
import { esSaldo, leerCuentas, ponerSaldoInicial, TARJETA, type FilaCuenta } from "./escrituraCatalogos";
import { disenoParaGuardar } from "./lecturas/disenoTarjeta";
import { agrupar } from "./lecturas/cuentas";
import { divisasOcupadas, nombreDeLinea, porQueNoSeVincula, puedeTenerLineas } from "./lecturas/lineasDeTarjeta";
import { frenarCuentas } from "./limitesDelPlan";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";
import { NOMBRES_SEMILLA } from "./semillaCategorias";

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;
const id = (v: unknown): string | null => (typeof v === "string" && UUID.test(v) ? v.toLowerCase() : null);
const cuerpo = (p: PeticionDeEscritura): Record<string, unknown> => (p.cuerpo && typeof p.cuerpo === "object" && !Array.isArray(p.cuerpo) ? (p.cuerpo as Record<string, unknown>) : {});
const mal = (campo: string): RespuestaDeEscritura => ({ ok: false, error: "invalid", campo });
const suId = (c: FilaCuenta) => c.sync_id.toLowerCase();
const divisaDe = (c: FilaCuenta) => (c.currency_code ?? "USD").toUpperCase();

/** Una preferencia: si el iPhone escribió después, la suya manda y se vuelve a leer. */
async function preferencia(p: PeticionDeEscritura, fn: WebRpc, args: Record<string, unknown>, body: unknown): Promise<RespuestaDeEscritura> {
  const r = await p.rpc(fn, { ...args, p_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return r.value.applied === false ? { ok: false, error: "conflict" } : { ok: true, status: 200, body };
}

async function ordenar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const { orden } = cuerpo(p);
  const ids = Array.isArray(orden) ? orden.map(id) : [];
  if (ids.length === 0 || ids.length > 500 || ids.includes(null) || new Set(ids).size !== ids.length) return mal("orden");
  const grupos = agrupar((await leerCuentas(p.lector)).filter((c) => c.is_archived !== true && c.is_system_account !== true));
  const por = new Map(grupos.map((g) => [suId(g.cuenta), g]));
  if (ids.some((x) => !por.has(x!))) return mal("orden");
  // Una cuenta que nació mientras se ordenaba va al final. Cada tarjeta lleva detrás sus líneas, como `sortOrderNames`.
  const todos = [...ids.map((x) => por.get(x!)!), ...grupos.filter((g) => !ids.includes(suId(g.cuenta)))];
  const nombres = todos.flatMap((g) => [g.cuenta, ...g.lineas]).map((c) => c.name?.trim() ?? "").filter((n) => n && !n.includes("|"));
  if (nombres.length === 0) return mal("orden");
  return preferencia(p, "web_set_accounts_order", { p_names: nombres.join("|") }, { ordenadas: ids.length });
}

/** La cuenta que se elige o se diseña: no una línea, que sigue a su tarjeta. Las de Grupos se eligen, como en la app, pero no se diseñan. */
async function laSuya(p: PeticionDeEscritura, conGrupos = false): Promise<FilaCuenta | RespuestaDeEscritura> {
  const x = id(cuerpo(p).id);
  if (!x) return mal("id");
  const cuentas = await leerCuentas(p.lector);
  const c = cuentas.find((f) => suId(f) === x);
  if (!c) return { ok: false, error: "not_found" };
  if (c.is_system_account === true && !conGrupos) return { ok: false, error: "not_allowed" };
  return resolveLines(cuentas.map(lineNode)).get(x)?.kind === "line" ? mal("id") : c;
}

async function dinero(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const { suma } = cuerpo(p);
  if (typeof suma !== "boolean") return mal("suma");
  const c = await laSuya(p, true);
  if ("ok" in c) return c;
  // Lo de su tipo no se escribe: así una cuenta que nadie tocó sigue a su tipo.
  const deSuTipo = c.type !== TARJETA;
  return preferencia(p, "web_set_account_money", { p_account: suId(c), p_counts: suma === deSuTipo ? null : suma }, { id: suId(c), suma });
}

async function diseno(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = cuerpo(p);
  if (!("diseno" in o)) return mal("diseno");
  const c = await laSuya(p);
  if ("ok" in c) return c;
  const d = disenoParaGuardar(o.diseno, c.type);
  if (d === "malo") return mal("diseno");
  return preferencia(p, "web_set_account_design", { p_account: suId(c), p_design: d }, { id: suId(c) });
}

async function escribirCuenta(p: PeticionDeEscritura, x: string, plano: Record<string, unknown>): Promise<RespuestaDeEscritura | null> {
  const paquete = empaquetar("accounts", plano);
  if (!paquete.ok) return mal(paquete.campo);
  const r = await p.rpc("web_upsert_account", { p_sync_id: x, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? null : r;
}

async function anadir(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = cuerpo(p);
  const x = id(o.tarjeta);
  if (!x) return mal("tarjeta");
  const divisa = typeof o.divisa === "string" ? o.divisa.toUpperCase() : "";
  if (!Object.hasOwn(STATIC_RATES_PER_USD, divisa)) return mal("divisa");
  const saldo = o.saldo ?? 0;
  if (!esSaldo(saldo)) return mal("saldo");
  const cuentas = await leerCuentas(p.lector);
  const tarjeta = cuentas.find((c) => suId(c) === x);
  if (!tarjeta) return { ok: false, error: "not_found" };
  const nodos = cuentas.map(lineNode);
  if (!puedeTenerLineas(lineNode(tarjeta))) return { ok: false, error: "not_allowed" };
  if (divisasOcupadas(x, nodos).has(divisa)) return mal("divisa_ocupada");
  const nueva = crypto.randomUUID();
  const nombre = nombreDeLinea(tarjeta.name?.trim() ?? "", divisa, cuentas.map((c) => c.name ?? ""));
  if ([...nombre].length > 120) return mal("nombre");
  const fallo = await escribirCuenta(p, nueva, {
    name: nombre, currency_code: divisa, type: tarjeta.type ?? "General", color_hex: tarjeta.color_hex ?? "#6366F1", icon_name: tarjeta.icon_name ?? "building.columns.fill",
    is_archived: false, exclude_from_statistics: tarjeta.exclude_from_statistics === true, parent_account_id: x,
  });
  if (fallo) return fallo;
  if (saldo === 0) return { ok: true, status: 201, body: { id: nueva, creada: true } };
  const idioma = typeof o.idioma === "string" && Object.hasOwn(NOMBRES_SEMILLA, o.idioma) ? o.idioma : "es";
  const puesto = await ponerSaldoInicial(p, nueva, divisa, saldo, idioma);
  return { ok: true, status: 201, body: { id: nueva, creada: true, saldo: puesto ? "guardado" : "no_guardado" } };
}

async function vincular(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = cuerpo(p);
  const [tarjeta, cuenta] = [id(o.tarjeta), id(o.cuenta)];
  if (!tarjeta) return mal("tarjeta");
  if (!cuenta) return mal("cuenta");
  const cuentas = await leerCuentas(p.lector);
  if (![tarjeta, cuenta].every((x) => cuentas.some((c) => suId(c) === x))) return { ok: false, error: "not_found" };
  const motivo = porQueNoSeVincula(cuenta, tarjeta, cuentas.map(lineNode));
  if (motivo) return mal(motivo);
  return (await escribirCuenta(p, cuenta, { parent_account_id: tarjeta })) ?? { ok: true, status: 200, body: { id: cuenta } };
}

async function separar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const x = id(cuerpo(p).cuenta);
  if (!x) return mal("cuenta");
  const cuentas = await leerCuentas(p.lector);
  const c = cuentas.find((f) => suId(f) === x);
  if (!c) return { ok: false, error: "not_found" };
  if (c.is_system_account === true) return { ok: false, error: "not_allowed" };
  if (!c.parent_account_id) return { ok: true, status: 200, body: { id: x, sin_cambios: true } };
  const freno = await frenarCuentas(p, cuentas, cuentas.map((f) => (f === c ? { ...f, parent_account_id: null } : f)));
  if (freno) return freno;
  return (await escribirCuenta(p, x, { parent_account_id: null })) ?? { ok: true, status: 200, body: { id: x, divisa: divisaDe(c) } };
}

export const RUTAS_DE_TARJETAS: readonly (readonly [string, RutaDeEscritura])[] = [
  ["/api/cuentas/orden", { escribir: ordenar }],
  ["/api/cuentas/dinero", { escribir: dinero }],
  ["/api/cuentas/diseno", { escribir: diseno }],
  ["/api/cuentas/linea", { escribir: anadir }],
  ["/api/cuentas/vincular", { escribir: vincular }],
  ["/api/cuentas/separar", { escribir: separar }],
];
