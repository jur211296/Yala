/**
 * El límite del plan gratis en la web (YAL-860): 4 cuentas y 3 presupuestos activos, como el iPhone (`FeatureGateService`).
 *
 * - `frenarCuentas` y `frenarPresupuestos`: lo que llaman crear, sacar del archivo y activar antes de escribir. Devuelven el
 *   403 `requiere_pro` con su motivo, o `null` si cabe. Editar lo que ya existe nunca se frena, aunque se pase del límite.
 * - `GET /api/plan/limites`: las que cuentan hoy y si Pro terminó, para enseñar el candado antes del formulario y para elegir.
 * - `POST /api/plan/conservar` `{cuentas?, presupuestos?}`: al terminar Pro, lo que se queda. Lo demás se archiva (la tarjeta
 *   con su línea) o queda inactivo; nada se borra. Solo sin Pro y solo si había de más.
 *
 * Se cuenta como `[Account].billableUserAccounts`: ni archivadas, ni la de Grupos, y una tarjeta en dos monedas es una.
 *
 * El plan vive en la D1 y la base no lo ve: por eso se mira aquí. Si no se puede leer, se deja pasar y se anota: frenar a
 * quien paga es peor que una cuenta de más.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { lineNode, resolveLines } from "../../../shared-core/src/logic/accountLines";
import { num, type AccountRow } from "../../../shared-core/src/logic/types";
import type { ToolContext } from "../../../shared-core/src/toolCore";
import { LIMITE_CUENTAS, LIMITE_PRESUPUESTOS, type LimitesDelPlan } from "../client/app/planGratis";
import { empaquetar } from "./escrituraPersonal";
import { plan } from "./lecturas/plan";
import type { Lectura } from "./rutas";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

type Motivo = "limite_cuentas" | "limite_presupuestos";

const COLS_CUENTA = "sync_id,name,type,currency_code,color_hex,icon_name,is_archived,is_system_account,parent_account_id";
/** Un derecho que acaba de vencer puede ser una renovación que Apple aún no avisó: no se pide elegir hasta un día después. */
export const MARGEN_FIN_DE_PRO_MS = 24 * 3_600_000;

function anotar(motivo: string, err: unknown): void {
  console.log(JSON.stringify({ evento: "web_limites_del_plan", motivo, error: err instanceof Error ? err.message.slice(0, 120) : "desconocido" }));
}

/** Las cuentas que cuentan para el límite (`billableUserAccounts`). */
export function cuentasQueCuentan<T extends AccountRow>(filas: readonly T[]): T[] {
  const roles = resolveLines(filas.map(lineNode));
  return filas.filter((c) => c.is_archived !== true && c.is_system_account !== true && roles.get(c.sync_id.toLowerCase())?.kind !== "line");
}

/** `true` con Pro, y también si no se puede saber. */
async function sinLimite(p: Pick<PeticionDeEscritura, "env" | "sub" | "nowMs">): Promise<boolean> {
  try {
    return (await plan(p.env.DRAFTS_DB, p.sub, p.nowMs)).pro;
  } catch (err) {
    anotar("plan", err);
    return true;
  }
}

const pasado = (motivo: Motivo, limite: number): RespuestaDeEscritura => ({ ok: true, status: 403, body: { error: "requiere_pro", motivo, limite } });

/** `antes` y `despues`: las cuentas como están y como quedarían. Solo frena si crece y pasa del límite. */
export async function frenarCuentas(p: PeticionDeEscritura, antes: readonly AccountRow[], despues: readonly AccountRow[]): Promise<RespuestaDeEscritura | null> {
  const quedan = cuentasQueCuentan(despues).length;
  if (quedan <= LIMITE_CUENTAS || quedan <= cuentasQueCuentan(antes).length) return null;
  return (await sinLimite(p)) ? null : pasado("limite_cuentas", LIMITE_CUENTAS);
}

export async function leerCuentasDelPlan(ctx: ToolContext): Promise<AccountRow[]> {
  return (await ctx.reader.all<AccountRow>("accounts", [["select", COLS_CUENTA], NOT_DELETED])).rows;
}

interface FilaPresupuesto {
  sync_id: string;
  name: string | null;
  limit_amount: number | string | null;
  currency_code: string | null;
  is_active: boolean | null;
  created_at: string | null;
}

async function presupuestosActivos(ctx: ToolContext): Promise<FilaPresupuesto[]> {
  const { rows } = await ctx.reader.all<FilaPresupuesto>("budgets", [["select", "sync_id,name,limit_amount,currency_code,is_active,created_at"], NOT_DELETED]);
  return rows.filter((b) => b.is_active !== false);
}

/** Uno más que pasa a estar activo. `propio`: el que se edita, que no se cuenta dos veces. */
export async function frenarPresupuestos(p: PeticionDeEscritura, propio: string | null): Promise<RespuestaDeEscritura | null> {
  if (await sinLimite(p)) return null;
  const otros = (await presupuestosActivos(p.lector)).filter((b) => b.sync_id.toLowerCase() !== propio?.toLowerCase());
  return otros.length >= LIMITE_PRESUPUESTOS ? pasado("limite_presupuestos", LIMITE_PRESUPUESTOS) : null;
}

/** ¿Tuvo Pro en esta cuenta y ya terminó? `false` si no se puede saber. */
async function terminoPro(env: PeticionDeEscritura["env"], sub: string, nowMs: number): Promise<boolean> {
  const f = await env.DRAFTS_DB.prepare("SELECT entitlement_expires_at FROM account_entitlements WHERE user_id = ?")
    .bind(sub.toLowerCase())
    .first<{ entitlement_expires_at: number | null }>();
  if (!f || f.entitlement_expires_at === null) return false;
  // Un 0 es una compra devuelta: terminó en el momento.
  return Number(f.entitlement_expires_at) + (Number(f.entitlement_expires_at) === 0 ? 0 : MARGEN_FIN_DE_PRO_MS) <= nowMs;
}

export async function limitesDelPlan(l: Pick<Lectura, "lector" | "env" | "sub" | "nowMs">): Promise<LimitesDelPlan> {
  const [pro, termino, filas, activos] = await Promise.all([
    sinLimite(l),
    terminoPro(l.env, l.sub, l.nowMs).catch((err: unknown) => {
      anotar("termino", err);
      return false;
    }),
    leerCuentasDelPlan(l.lector),
    presupuestosActivos(l.lector),
  ]);
  const roles = resolveLines(filas.map(lineNode));
  const lineasDe = (id: string) => filas.filter((c) => {
    const r = roles.get(c.sync_id.toLowerCase());
    return r?.kind === "line" && r.principalId === id.toLowerCase() && c.is_archived !== true;
  });
  const texto = (v: unknown) => (typeof v === "string" && v ? v : null);
  return {
    pro,
    termino: !pro && termino,
    cuentas: cuentasQueCuentan(filas)
      .map((c) => {
        const x = c as AccountRow & { color_hex?: unknown; icon_name?: unknown };
        return {
          id: c.sync_id,
          nombre: c.name ?? "",
          divisas: [c, ...lineasDe(c.sync_id)].map((y) => (y.currency_code ?? "USD").toUpperCase()),
          icono: texto(x.icon_name),
          color: texto(x.color_hex),
        };
      })
      .sort((a, b) => a.nombre.localeCompare(b.nombre) || a.id.localeCompare(b.id)),
    presupuestos: activos
      .sort((a, b) => (b.created_at ?? "").localeCompare(a.created_at ?? "") || a.sync_id.localeCompare(b.sync_id))
      .map((b) => ({ id: b.sync_id, nombre: b.name ?? "", limite: num(b.limit_amount) ?? 0, divisa: (b.currency_code ?? "USD").toUpperCase() })),
  };
}

// ─── Elegir qué se conserva ────────────────────────────────────────────────────────────────────────────────────

/** Los elegidos, si son justo los que caben y todos existen. `null`: no vale. */
function elegidos(v: unknown, hay: readonly { id: string }[], limite: number): Set<string> | null {
  if (!Array.isArray(v) || v.some((x) => typeof x !== "string")) return null;
  const ids = new Set((v as string[]).map((x) => x.toLowerCase()));
  const existen = new Set(hay.map((x) => x.id.toLowerCase()));
  return ids.size === limite && [...ids].every((x) => existen.has(x)) ? ids : null;
}

async function conservar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = p.cuerpo as Record<string, unknown> | null;
  if (!b || typeof b !== "object" || Array.isArray(b)) return { ok: false, error: "invalid", campo: "cuerpo" };
  // A diferencia de los frenos, aquí la duda no archiva nada: solo con el plan leído y sin Pro.
  let hoy: LimitesDelPlan;
  try {
    if ((await plan(p.env.DRAFTS_DB, p.sub, p.nowMs)).pro) return { ok: false, error: "not_allowed" };
    hoy = await limitesDelPlan(p);
  } catch (err) {
    anotar("conservar", err);
    return { ok: false, error: "upstream" };
  }
  if (hoy.pro || !hoy.termino) return { ok: false, error: "not_allowed" };

  const sobranCuentas = hoy.cuentas.length > LIMITE_CUENTAS;
  const sobranPresupuestos = hoy.presupuestos.length > LIMITE_PRESUPUESTOS;
  const cuentas = sobranCuentas ? elegidos(b.cuentas, hoy.cuentas, LIMITE_CUENTAS) : null;
  if (sobranCuentas && !cuentas) return { ok: false, error: "invalid", campo: "cuentas" };
  const presupuestos = sobranPresupuestos ? elegidos(b.presupuestos, hoy.presupuestos, LIMITE_PRESUPUESTOS) : null;
  if (sobranPresupuestos && !presupuestos) return { ok: false, error: "invalid", campo: "presupuestos" };

  // Cada paso se puede repetir: si uno falla, lo hecho se queda y la hoja vuelve a salir con lo que falta.
  let archivadas = 0;
  if (cuentas) {
    const filas = await leerCuentasDelPlan(p.lector);
    const roles = resolveLines(filas.map(lineNode));
    for (const c of hoy.cuentas.filter((x) => !cuentas.has(x.id.toLowerCase()))) {
      const lineas = filas.filter((f) => {
        const r = roles.get(f.sync_id.toLowerCase());
        return r?.kind === "line" && r.principalId === c.id.toLowerCase() && f.is_archived !== true;
      });
      // Las líneas primero: archivada solo la tarjeta, su línea quedaría suelta y contaría como otra cuenta.
      for (const id of [...lineas.map((f) => f.sync_id), c.id]) {
        const r = await p.rpc("web_archive_account", { p_sync_id: id, p_archived: true, p_row_hlc: p.reloj.siguiente() });
        if (!r.ok) return r;
      }
      archivadas++;
    }
  }
  let inactivos = 0;
  if (presupuestos) {
    for (const x of hoy.presupuestos.filter((y) => !presupuestos.has(y.id.toLowerCase()))) {
      const e = empaquetar("budgets", { is_active: false });
      if (!e.ok) return { ok: false, error: "invalid", campo: "presupuestos" };
      const r = await p.rpc("web_upsert_budget", { p_sync_id: x.id, p_fields: e.campos, p_row_hlc: p.reloj.siguiente() });
      if (!r.ok) return r;
      inactivos++;
    }
  }
  return { ok: true, status: 200, body: { archivadas, inactivos } };
}

export const CONSERVAR: RutaDeEscritura = { escribir: conservar };
