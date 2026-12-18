/**
 * Paridad de Yala web con iOS, parte 8 de 9 (YAL-589): el correo del banco y las reglas de captura de cada cuenta, como
 * Ajustes → Correo del banco y la hoja «Reglas» de una cuenta en la app.
 *
 * - `POST /api/correo/estado` `{}` → `{correo, motivo?, cuentas}`. `correo`: la dirección `auto+<code>@yalainbox.com` (o
 *   `null` si la persona no la activó), la última recepción y la confirmación de Gmail; lo da la entrada
 *   `WebMailSettings` del gateway (`GATEWAY_WEB_MAIL`), que es quien tiene el D1 del correo. Sin el binding o con la
 *   entrada apagada, `correo: null` y `motivo` («apagado» o «no_disponible»): las reglas siguen funcionando. `cuentas`:
 *   las cuentas vivas con sus reglas, leídas con el token de lectura.
 * - `POST /api/correo/activar` `{}` → `{correo}`: crea la dirección si hace falta (idempotente, como la app).
 * - `POST /api/correo/reglas` `{cuenta, reglas: [{id?, tipo, valor, modo?}]}`: reemplaza las reglas de una cuenta por
 *   `web_upsert_account` (web6_01). Conserva las entradas que esta versión no entiende (`kind` de una versión futura),
 *   como `AccountCaptureRule.encode(_:preservingUnknownFrom:)`: si no, editar aquí borraría las nuevas de todos los
 *   aparatos.
 *
 * El JSON de `capture_rules_raw` se escribe como lo escribe la app (`JSONEncoder` con claves ordenadas y fechas ISO-8601
 * SIN fracción de segundo: el `.iso8601` de Swift no lee milisegundos, y una regla con ellos se perdería en el iPhone).
 *
 * Lo leído del correo no pasa por aquí: el gateway lo deja en su cola y el iPhone lo baja a la Bandeja al abrir Yala.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { empaquetar } from "./escrituraPersonal";
import {
  escribirReglas,
  isoSwift,
  leerReglas,
  mismaCondicion,
  MODOS_DE_REGLA,
  REGLAS_MAX,
  TIPOS_DE_REGLA,
  UUID_RE,
  VALOR_MAX,
  valorLimpio,
  type CuentaConReglas,
  type ModoDeRegla,
  type Regla,
  type TipoDeRegla,
} from "./lecturas/reglasCaptura";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

// ─── La entrada del gateway ──────────────────────────────────────────────────────────────────────────────────────

/** Lo que devuelve `WebMailSettings` (`gateway/src/web/mailSettings.ts`). */
export interface EstadoCorreo {
  direccion: string | null;
  ultimaRecepcionMs: number | null;
  gmailCodigo: { codigo: string; recibidoMs: number } | null;
  gmailEnlace: { url: string; recibidoMs: number } | null;
}
export type ErrorCorreo = "disabled" | "token" | "role" | "upstream";
export type ResultadoCorreo = ({ ok: true } & EstadoCorreo) | { ok: false; error: ErrorCorreo };

/** El service binding al gateway (entrada `WebMailSettings`). */
export interface MailSettingsBinding {
  estado(token: string): Promise<ResultadoCorreo>;
  activar(token: string): Promise<ResultadoCorreo>;
}

/** Lo que recibe una ruta: las dos llamadas ya con el token de la sesión. */
export interface ClienteCorreo {
  estado(): Promise<ResultadoCorreo>;
  activar(): Promise<ResultadoCorreo>;
}

/**
 * Las dos llamadas con el token de ahora y, si el gateway responde `role` (token de antes de web3_02), UNA renovación y
 * otro intento. Un throw del binding es `upstream`: nunca lanza.
 */
export function clienteCorreo(binding: MailSettingsBinding, tokenActual: () => string, renovar: () => Promise<string | null>): ClienteCorreo {
  const llamar = async (fn: (t: string) => Promise<ResultadoCorreo>): Promise<ResultadoCorreo> => {
    const seguro = async (t: string): Promise<ResultadoCorreo> => {
      try {
        return await fn(t);
      } catch (err) {
        console.log(JSON.stringify({ evento: "web_correo_binding_error", motivo: err instanceof Error ? err.name : "desconocido" }));
        return { ok: false, error: "upstream" };
      }
    };
    const r = await seguro(tokenActual());
    if (r.ok || r.error !== "role") return r;
    const nuevo = await renovar();
    return nuevo ? seguro(nuevo) : r;
  };
  return {
    estado: () => llamar((t) => binding.estado(t)),
    activar: () => llamar((t) => binding.activar(t)),
  };
}

/** El estado para la página (sin el `ok`), o el motivo para no enseñarlo. */
function estadoDePagina(r: ResultadoCorreo): { correo: EstadoCorreo | null; motivo?: "apagado" | "no_disponible" } {
  if (r.ok) {
    const { direccion, ultimaRecepcionMs, gmailCodigo, gmailEnlace } = r;
    return { correo: { direccion, ultimaRecepcionMs, gmailCodigo, gmailEnlace } };
  }
  return { correo: null, motivo: r.error === "disabled" ? "apagado" : "no_disponible" };
}

type Fallo = { ok: false; error: "invalid" | "not_found" | "not_allowed"; campo?: string };
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });

/**
 * Del cuerpo de la página a la lista de reglas. Las que ya existían conservan su fecha; las nuevas, la de ahora. Las
 * repetidas (misma condición) se quedan una vez. Responde con el campo que falla.
 */
export function reglasDelCuerpo(lista: unknown, anteriores: Regla[], nowMs: number): { ok: true; reglas: Regla[] } | Fallo {
  if (!Array.isArray(lista) || lista.length > REGLAS_MAX) return entrada("reglas");
  const porId = new Map(anteriores.map((r) => [r.id, r]));
  const out: Regla[] = [];
  for (const e of lista) {
    if (!e || typeof e !== "object" || Array.isArray(e)) return entrada("reglas");
    const o = e as Record<string, unknown>;
    if (typeof o.tipo !== "string" || !(TIPOS_DE_REGLA as readonly string[]).includes(o.tipo)) return entrada("tipo");
    const modo = o.modo === undefined || o.modo === null ? "allWords" : o.modo;
    if (typeof modo !== "string" || !(MODOS_DE_REGLA as readonly string[]).includes(modo)) return entrada("modo");
    if (typeof o.valor !== "string") return entrada("valor");
    const valor = valorLimpio(o.valor);
    if (!valor || [...valor].length > VALOR_MAX) return entrada("valor");
    let id: string;
    if (o.id === undefined || o.id === null) id = crypto.randomUUID().toUpperCase();
    else if (typeof o.id === "string" && UUID_RE.test(o.id)) id = o.id.toUpperCase();
    else return entrada("id");
    const regla: Regla = { id, tipo: o.tipo as TipoDeRegla, valor, modo: modo as ModoDeRegla, creada: porId.get(id)?.creada ?? isoSwift(nowMs) };
    if (out.some((r) => r.id === regla.id || mismaCondicion(r, regla))) continue;
    out.push(regla);
  }
  return { ok: true, reglas: out };
}

// ─── Las rutas ───────────────────────────────────────────────────────────────────────────────────────────────────

interface FilaCuenta {
  sync_id: string;
  name: string | null;
  capture_rules_raw: string | null;
  is_archived: boolean | null;
  is_system_account: boolean | null;
}

async function leerCuentas(p: PeticionDeEscritura): Promise<FilaCuenta[]> {
  const r = await p.lector.reader.all<FilaCuenta>("accounts", [["select", "sync_id,name,capture_rules_raw,is_archived,is_system_account"], NOT_DELETED]);
  return r.rows.filter((c) => c.is_system_account !== true && typeof c.sync_id === "string");
}

async function estado(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const [correo, filas] = await Promise.all([
    p.correo ? p.correo.estado() : Promise.resolve<ResultadoCorreo>({ ok: false, error: "upstream" }),
    leerCuentas(p),
  ]);
  const cuentas: CuentaConReglas[] = filas
    .map((c) => ({ id: c.sync_id.toLowerCase(), nombre: c.name ?? "", archivada: c.is_archived === true, reglas: leerReglas(c.capture_rules_raw).reglas }))
    .sort((a, b) => Number(a.archivada) - Number(b.archivada) || a.nombre.localeCompare(b.nombre, "es"));
  return { ok: true, status: 200, body: { ...estadoDePagina(correo), cuentas } };
}

async function activar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  if (!p.correo) return { ok: false, error: "upstream" };
  const r = await p.correo.activar();
  if (!r.ok) return { ok: false, error: r.error === "disabled" ? "disabled" : r.error === "role" ? "role" : "upstream" };
  return { ok: true, status: 200, body: estadoDePagina(r) };
}

async function guardarReglas(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = p.cuerpo && typeof p.cuerpo === "object" && !Array.isArray(p.cuerpo) ? (p.cuerpo as Record<string, unknown>) : null;
  if (!o) return entrada("cuerpo");
  const cuenta = typeof o.cuenta === "string" && UUID_RE.test(o.cuenta) ? o.cuenta.toLowerCase() : null;
  if (!cuenta) return entrada("cuenta");
  const fila = (await leerCuentas(p)).find((c) => c.sync_id.toLowerCase() === cuenta);
  if (!fila) return { ok: false, error: "not_found" };
  const antes = leerReglas(fila.capture_rules_raw);
  const leidas = reglasDelCuerpo(o.reglas, antes.reglas, p.nowMs);
  if (!leidas.ok) return leidas;
  const raw = escribirReglas(leidas.reglas, antes.desconocidas);
  // Se compara con lo guardado reescrito igual: un JSON con las claves en otro orden no es un cambio.
  if (raw === escribirReglas(antes.reglas, antes.desconocidas)) return { ok: true, status: 200, body: { cuenta, reglas: leidas.reglas, sin_cambios: true } };
  const paquete = empaquetar("accounts", { capture_rules_raw: raw });
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc("web_upsert_account", { p_sync_id: cuenta, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { cuenta, reglas: leidas.reglas } };
}

export const ESTADO_CORREO: RutaDeEscritura = { escribir: estado };
export const ACTIVAR_CORREO: RutaDeEscritura = { escribir: activar };
export const GUARDAR_REGLAS: RutaDeEscritura = { escribir: guardarReglas };
