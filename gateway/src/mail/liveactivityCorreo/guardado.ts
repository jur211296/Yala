/**
 * Lo que el servidor recuerda de la tarjeta del correo del banco: los tokens de push-to-start de cada cuenta (KV, con su
 * plantilla) y las tarjetas abiertas (D1, `migrations/0010_correo_tarjeta.sql`).
 */
import { conReintentoD1 } from "../../d1-reintento";
import type { Env } from "../../env";
import { SANDBOX_PREFIX } from "../liveactivity";
import type { DraftPayload } from "../store";
import { parsePlantilla, type Plantilla, type TokenInicio } from "./contrato";

function d1<T>(etiqueta: string, fn: () => Promise<T>): Promise<T> {
  return conReintentoD1(fn, { etiqueta: `correo-tarjeta-${etiqueta}` });
}

// --- Tokens de push-to-start (KV) ---------------------------------------------------------------------------------------

export const TOKEN_INICIO_TTL_SECONDS = 60 * 24 * 3600;
export const TOKEN_INICIO_MAX = 10;

function prefijo(userId: string): string {
  return `latinicio:${userId}:`;
}

interface MetaToken {
  sandbox?: boolean;
  en?: number;
  /** El silencio de noche de ese teléfono (YAL-654). Sin él, el teléfono no tiene silencio para el servidor: como antes. */
  s?: SilencioTelefono;
  /** Live Activities apagadas en ese teléfono (YAL-819): no se le abre tarjeta. Sin él, como antes: encendidas. */
  off?: true;
  /** El token de notificaciones de ese teléfono, para saber que dos entradas son del mismo y avisarle solo a él (YAL-819). */
  a?: string;
}

// --- El silencio de noche de cada teléfono (YAL-654) ---------------------------------------------------------------------

/**
 * Las horas de silencio de un teléfono, tal como las manda la app con su permiso de inicio (`Silencio24` en
 * `Yala/App/Logic/Avisos24/Ajustes24.swift`): de `d` a `h` en minutos desde medianoche, en el huso `z` (IANA). Solo se
 * guarda si está encendido; apagado es lo mismo que no tenerlo. Va en la metadata del token, así que no hay migración.
 */
export interface SilencioTelefono {
  d: number;
  h: number;
  z: string;
}

const MINUTOS_DIA = 24 * 60;

function minutoValido(v: unknown): v is number {
  return typeof v === "number" && Number.isInteger(v) && v >= 0 && v < MINUTOS_DIA;
}

/**
 * Lee `{encendido, desde, hasta, huso}` del cuerpo de `inicio-token`. `null` si falta, está apagado o no se entiende:
 * entonces ese teléfono sigue como hoy (una app anterior no lo manda y no por eso se rechaza su token).
 */
export function parseSilencio(raw: unknown): SilencioTelefono | null {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return null;
  const r = raw as Record<string, unknown>;
  if (r.encendido !== true || !minutoValido(r.desde) || !minutoValido(r.hasta)) return null;
  if (r.desde === r.hasta) return null;
  if (typeof r.huso !== "string" || r.huso.length === 0 || r.huso.length > 64) return null;
  try {
    new Intl.DateTimeFormat("en-US", { timeZone: r.huso });
  } catch {
    return null;
  }
  return { d: r.desde, h: r.hasta, z: r.huso };
}

/**
 * ¿`now` cae dentro del silencio de ese teléfono, en su huso? La regla de `Silencio24.contiene`: el minuto de inicio ya es
 * silencio y el de fin ya no (22:00 sí, 7:00 no), y cruza la medianoche si `d > h`. Ante cualquier error, no.
 */
export function enSilencio(s: SilencioTelefono | undefined | null, now: number): boolean {
  if (!s || s.d === s.h) return false;
  let minuto: number;
  try {
    const partes = new Intl.DateTimeFormat("en-US", { timeZone: s.z, hour: "numeric", minute: "numeric", hourCycle: "h23" }).formatToParts(
      new Date(now),
    );
    const hora = Number(partes.find((p) => p.type === "hour")?.value);
    const min = Number(partes.find((p) => p.type === "minute")?.value);
    if (!Number.isFinite(hora) || !Number.isFinite(min)) return false;
    minuto = (hora % 24) * 60 + min;
  } catch {
    return false;
  }
  return s.d < s.h ? minuto >= s.d && minuto < s.h : minuto >= s.d || minuto < s.h;
}

/**
 * Un token de inicio con lo que mandó su teléfono: su silencio, si tiene las Live Activities apagadas y su token de
 * notificaciones. Con `apagadas`, `token` puede no ser un token de inicio: no se le manda nunca una tarjeta.
 */
export type TokenInicioConSilencio = TokenInicio & { silencio?: SilencioTelefono; apagadas?: true; tokenAviso?: string };

/** Lo que un teléfono dice de sí mismo con `inicio-token` (YAL-819). Una app anterior no lo manda: `{ activas: true }`. */
export interface EstadoTelefono {
  activas: boolean;
  tokenAviso?: string;
}

/**
 * Guarda el token con su plantilla y deja como mucho `TOKEN_INICIO_MAX` por cuenta, los más recientes: iOS rota el token
 * y uno viejo no puede dejar fuera al que vale.
 *
 * Con las Live Activities apagadas (YAL-819) el teléfono queda en una sola entrada marcada `off`, y se van todas las suyas:
 * un token viejo que APNs aún aceptara volvería a aplazar el aviso. Se marca en vez de borrarse porque su silencio de noche
 * y sus textos siguen haciendo falta. Al encenderlas, el token nuevo quita la marca.
 */
export async function guardarTokenInicio(
  env: Env,
  userId: string,
  token: string,
  sandbox: boolean,
  plantilla: Plantilla,
  now = Date.now(),
  silencio: SilencioTelefono | null = null,
  telefono: EstadoTelefono = { activas: true },
): Promise<void> {
  const tokenAviso = telefono.tokenAviso?.toLowerCase();
  const claveToken = `${prefijo(userId)}${token.toLowerCase()}`;
  const clave = !telefono.activas && tokenAviso ? `${prefijo(userId)}${tokenAviso}` : claveToken;
  const metadata: MetaToken = { sandbox, en: now };
  if (silencio) metadata.s = silencio;
  if (!telefono.activas) metadata.off = true;
  if (tokenAviso) metadata.a = tokenAviso;
  await env.KV.put(clave, JSON.stringify(plantilla), {
    expirationTtl: TOKEN_INICIO_TTL_SECONDS,
    metadata,
  });
  const otros: { name: string; metadata?: MetaToken }[] = [];
  for (const k of (await env.KV.list<MetaToken>({ prefix: prefijo(userId) })).keys) {
    if (k.name === clave) continue;
    const delMismo = tokenAviso !== undefined && k.metadata?.a === tokenAviso;
    if (telefono.activas ? delMismo && k.metadata?.off : delMismo || k.name === claveToken) await env.KV.delete(k.name);
    else otros.push(k);
  }
  const sobran = otros.sort((a, b) => (b.metadata?.en ?? 0) - (a.metadata?.en ?? 0)).slice(TOKEN_INICIO_MAX - 1);
  for (const k of sobran) await env.KV.delete(k.name);
}

export async function olvidarTokenInicio(env: Env, userId: string, token: string): Promise<void> {
  await env.KV.delete(`${prefijo(userId)}${token.toLowerCase()}`);
}

export async function listarTokensInicio(env: Env, userId: string): Promise<TokenInicioConSilencio[]> {
  const listado = await env.KV.list<MetaToken>({ prefix: prefijo(userId), limit: TOKEN_INICIO_MAX });
  const out: TokenInicioConSilencio[] = [];
  for (const k of listado.keys) {
    const guardada = await env.KV.get(k.name);
    if (!guardada) continue;
    let plantilla: Plantilla | null = null;
    try {
      plantilla = parsePlantilla(JSON.parse(guardada));
    } catch {
      // Ilegible: ese teléfono no abre tarjeta y la entrada se va con su TTL.
    }
    if (!plantilla) continue;
    const t: TokenInicioConSilencio = { token: k.name.slice(prefijo(userId).length), sandbox: k.metadata?.sandbox === true, plantilla };
    // Se vuelve a validar: lo guardado antes, o a mano, no puede romper la apertura.
    const silencio = parseSilencio(k.metadata?.s ? { encendido: true, desde: k.metadata.s.d, hasta: k.metadata.s.h, huso: k.metadata.s.z } : null);
    if (silencio) t.silencio = silencio;
    if (k.metadata?.off) t.apagadas = true;
    if (k.metadata?.a) t.tokenAviso = k.metadata.a;
    out.push(t);
  }
  return out;
}

// --- Las tarjetas abiertas (D1) ------------------------------------------------------------------------------------------

/** Una fila ya no sirve pasado un día: su tarjeta venció a los 5 minutos y los reintentos duran 30. */
export const FILA_TTL_MS = 24 * 3600 * 1000;

export async function crearFila(env: Env, userId: string, draftId: string, payload: DraftPayload, now: number, venceEn: number): Promise<void> {
  await d1("crear", () =>
    env.DB.batch([
      env.DB.prepare("DELETE FROM correo_tarjeta_actividad WHERE creada_en < ?").bind(now - FILA_TTL_MS),
      env.DB.prepare("DELETE FROM correo_tarjeta WHERE vence_en < ?").bind(now - FILA_TTL_MS),
      env.DB
        .prepare("INSERT OR IGNORE INTO correo_tarjeta (user_id, draft_id, abierta_en, vence_en, aviso) VALUES (?, ?, ?, ?, ?)")
        .bind(userId, draftId, now, venceEn, JSON.stringify(payload)),
    ]),
  );
}

export async function borrarFila(env: Env, userId: string, draftId: string): Promise<void> {
  await d1("borrar", () =>
    env.DB.prepare("DELETE FROM correo_tarjeta WHERE user_id = ? AND draft_id = ?").bind(userId, draftId).run(),
  );
}

export interface FilaVencida {
  user_id: string;
  draft_id: string;
  vence_en: number;
  aviso: string | null;
  cerrada_en: number | null;
  aviso_en: number | null;
  /** Cuándo se usó en algún aparato; las usadas llegan antes de vencer, a retirarse de los demás (YAL-651). */
  usada_en: number | null;
  /** El canal de la tarjeta tal como está guardado (`leerCanalGuardado`). Sin la migración 0012, `null`. */
  canal_id: string | null;
}

/** La migración 0012 no está aplicada: no hay canales, y todo lo demás tiene que seguir igual. */
function sinMigracionDeCanales(err: unknown): boolean {
  return /no such column/i.test(String(err));
}

/**
 * Las vencidas sin usar a las que les falta el cierre o el aviso, y las usadas a las que aún les queda una tarjeta por
 * retirar en otro aparato (YAL-651: su cierre falló por algo pasajero y se reintenta como los demás; su `aviso` ya es NULL,
 * así que el aviso no sale). Una usada con canal se retira por él, aunque no tenga ningún token guardado (YAL-761).
 */
export async function filasVencidas(env: Env, now: number, limite: number): Promise<FilaVencida[]> {
  const leer = (canal: { columna: string; pendiente: string }) =>
    d1("vencidas", () =>
      env.DB.prepare(
        `SELECT user_id, draft_id, vence_en, aviso, cerrada_en, aviso_en, usada_en, ${canal.columna} FROM correo_tarjeta t
          WHERE (vence_en <= ?1 AND usada_en IS NULL AND (cerrada_en IS NULL OR aviso_en IS NULL))
             OR (usada_en IS NOT NULL AND cerrada_en IS NULL AND (${canal.pendiente}EXISTS (
                  SELECT 1 FROM correo_tarjeta_actividad a WHERE a.user_id = t.user_id AND a.draft_id = t.draft_id)))
          ORDER BY vence_en LIMIT ?2`,
      )
        .bind(now, limite)
        .all<FilaVencida>(),
    );
  const res = await leer({ columna: "canal_id", pendiente: "canal_id IS NOT NULL OR " }).catch((err) => {
    if (!sinMigracionDeCanales(err)) throw err;
    return leer({ columna: "NULL AS canal_id", pendiente: "" });
  });
  return res.results ?? [];
}

// --- El canal de difusión y el resultado del cierre (YAL-760, `migrations/0012_correo_tarjeta_canal.sql`) ------------------

/** Un canal de APNs. Los de sandbox y los de producción son distintos, así que el entorno viaja siempre con el id. */
export interface Canal {
  canalId: string;
  sandbox: boolean;
}

/** Cómo se guarda en `canal_id`: el id tal cual y, si es de sandbox, con el prefijo de los tokens (`:` no existe en base64). */
export function canalParaGuardar(c: Canal): string {
  return c.sandbox ? `${SANDBOX_PREFIX}${c.canalId}` : c.canalId;
}

export function leerCanalGuardado(guardado: string): Canal {
  const sandbox = guardado.startsWith(SANDBOX_PREFIX);
  return { canalId: sandbox ? guardado.slice(SANDBOX_PREFIX.length) : guardado, sandbox };
}

/** Anota el canal de la tarjeta (`canalParaGuardar`). `false` si la fila no existe. */
export async function guardarCanal(env: Env, userId: string, draftId: string, canalId: string): Promise<boolean> {
  const r = await d1("canal", () =>
    env.DB.prepare("UPDATE correo_tarjeta SET canal_id = ? WHERE user_id = ? AND draft_id = ?").bind(canalId, userId, draftId).run(),
  );
  return (r.meta?.changes ?? 0) > 0;
}

/** El canal ya se borró en APNs: su id no vuelve a servir. */
export async function olvidarCanal(env: Env, userId: string, draftId: string): Promise<void> {
  await d1("olvidar-canal", () =>
    env.DB.prepare("UPDATE correo_tarjeta SET canal_id = NULL WHERE user_id = ? AND draft_id = ?").bind(userId, draftId).run(),
  );
}

/** El canal de la tarjeta, o `null` si no tiene (o si no hay tarjeta, o falta la migración 0012). */
export async function canalDe(env: Env, userId: string, draftId: string): Promise<string | null> {
  const fila = await d1("leer-canal", () =>
    env.DB.prepare("SELECT canal_id FROM correo_tarjeta WHERE user_id = ? AND draft_id = ?")
      .bind(userId, draftId)
      .first<{ canal_id: string | null }>(),
  ).catch((err) => {
    if (!sinMigracionDeCanales(err)) throw err;
    return null;
  });
  return fila?.canal_id ?? null;
}

export interface FilaConCanal {
  user_id: string;
  draft_id: string;
  canal_id: string;
  cerrada_en: number | null;
}

/** Todas las tarjetas cuyo canal sigue sin borrar. Son las abiertas ahora y las que no se pudieron borrar. */
export async function filasConCanal(env: Env): Promise<FilaConCanal[]> {
  const res = await d1("canales", () =>
    env.DB.prepare("SELECT user_id, draft_id, canal_id, cerrada_en FROM correo_tarjeta WHERE canal_id IS NOT NULL ORDER BY cerrada_en").all<FilaConCanal>(),
  ).catch((err) => {
    if (!sinMigracionDeCanales(err)) throw err;
    return { results: [] as FilaConCanal[] };
  });
  return res.results ?? [];
}

/** Cómo terminó el cierre por push de una tarjeta que nadie usó. Qué dice cada uno: la migración 0012. */
export type Cierre = "enviado" | "enviado_tarde" | "sin_permiso" | "fallido";

/**
 * Asienta cómo terminó el cierre. El primero que se escribe se queda, con una excepción: si venció sin poder cerrarse y
 * después un `end` sí salió, pasa a `enviado_tarde`. Así el cron que asienta `sin_permiso` a la vez que llega el permiso no
 * pisa lo que hizo el permiso, y una tarjeta que venció sin permiso nunca se cuenta como cerrada a tiempo.
 *
 * Nunca lanza: es una medición, y sin la migración 0012 aplicada el cierre y el aviso tienen que salir igual.
 */
export async function asentarCierre(env: Env, userId: string, draftId: string, cierre: Cierre): Promise<void> {
  try {
    await d1("cierre", () =>
      env.DB.prepare(
        `UPDATE correo_tarjeta SET cierre = CASE
            WHEN cierre IS NULL THEN ?1
            WHEN cierre IN ('sin_permiso', 'fallido') AND ?1 IN ('enviado', 'enviado_tarde') THEN 'enviado_tarde'
            ELSE cierre END
          WHERE user_id = ?2 AND draft_id = ?3 AND usada_en IS NULL`,
      )
        .bind(cierre, userId, draftId)
        .run(),
    );
  } catch (err) {
    console.log(`[correo-tarjeta] asentar cierre fallo: ${String(err).slice(0, 80)}`);
  }
}

export async function cierreDe(env: Env, userId: string, draftId: string): Promise<Cierre | null> {
  const fila = await d1("leer-cierre", () =>
    env.DB.prepare("SELECT cierre FROM correo_tarjeta WHERE user_id = ? AND draft_id = ?").bind(userId, draftId).first<{ cierre: Cierre | null }>(),
  );
  return fila?.cierre ?? null;
}

/** Lo que dice el aviso guardado, o `null` si ya no hace falta y se borró. Con él se rehace el último estado de la tarjeta. */
export async function avisoDe(env: Env, userId: string, draftId: string): Promise<string | null> {
  const fila = await d1("leer-aviso", () =>
    env.DB.prepare("SELECT aviso FROM correo_tarjeta WHERE user_id = ? AND draft_id = ?").bind(userId, draftId).first<{ aviso: string | null }>(),
  );
  return fila?.aviso ?? null;
}

/** Las dos cosas que se mandan una sola vez por tarjeta. */
export type Paso = "cerrada_en" | "aviso_en";

/**
 * Reclama un paso de la fila: solo uno lo consigue. El aviso, nadie si la tarjeta ya se usó; el cierre sí, porque usarla
 * en un aparato también la retira de los demás (YAL-651).
 */
export async function reclamar(env: Env, userId: string, draftId: string, paso: Paso, now: number): Promise<boolean> {
  const sinUsar = paso === "aviso_en" ? " AND usada_en IS NULL" : "";
  const r = await d1("reclamar", () =>
    env.DB.prepare(`UPDATE correo_tarjeta SET ${paso} = ? WHERE user_id = ? AND draft_id = ? AND ${paso} IS NULL${sinUsar}`)
      .bind(now, userId, draftId)
      .run(),
  );
  return (r.meta?.changes ?? 0) > 0;
}

/** Suelta un paso que falló por algo pasajero: el minuto siguiente lo reintenta. */
export async function soltar(env: Env, userId: string, draftId: string, paso: Paso): Promise<void> {
  await d1("soltar", () =>
    env.DB.prepare(`UPDATE correo_tarjeta SET ${paso} = NULL WHERE user_id = ? AND draft_id = ?`).bind(userId, draftId).run(),
  );
}

/**
 * Apunta en el aviso los teléfonos que ya lo recibieron en el acto (sus tokens de notificaciones), para que el de los 5
 * minutos no se lo repita (YAL-819). `json_set` no pisa lo que otra petición haya apuntado en el mismo aviso.
 */
export async function apuntarAvisados(env: Env, userId: string, draftId: string, avisados: string[]): Promise<void> {
  await d1("avisados", () =>
    env.DB.prepare(
      `UPDATE correo_tarjeta SET aviso = json_set(aviso, '$.avisados', json(?))
        WHERE user_id = ? AND draft_id = ? AND aviso IS NOT NULL AND aviso_en IS NULL`,
    )
      .bind(JSON.stringify(avisados), userId, draftId)
      .run(),
  );
}

/** El aviso ya salió (o ya no saldrá): el importe y el comercio dejan de hacer falta. */
export async function olvidarAviso(env: Env, userId: string, draftId: string): Promise<void> {
  await d1("olvidar-aviso", () =>
    env.DB.prepare("UPDATE correo_tarjeta SET aviso = NULL WHERE user_id = ? AND draft_id = ?").bind(userId, draftId).run(),
  );
}

/**
 * Marca la tarjeta como usada, salvo que ya lo estuviera o que el aviso ya hubiera salido. Los tokens de las tarjetas NO
 * se borran aquí: quien llama manda antes el cierre a cada una, también a las de los otros aparatos, y olvida las que ya
 * no hacen falta (YAL-651). Las que queden las retira el cron.
 */
export async function marcarUsada(env: Env, userId: string, draftId: string, resultado: string, now: number): Promise<boolean> {
  const upd = await d1("usada", () =>
    env.DB
      .prepare(
        `UPDATE correo_tarjeta SET usada_en = ?, resultado = ?, aviso = NULL
          WHERE user_id = ? AND draft_id = ? AND usada_en IS NULL AND aviso_en IS NULL`,
      )
      .bind(now, resultado, userId, draftId)
      .run(),
  );
  return (upd.meta?.changes ?? 0) > 0;
}

/** Guarda el token de una tarjeta abierta. `sin_tarjeta`: no es de esta cuenta, no existe o ya se usó. */
export async function guardarActividad(
  env: Env,
  userId: string,
  draftId: string,
  guardado: string,
  now: number,
): Promise<"guardada" | "cerrada" | "sin_tarjeta"> {
  await d1("actividad", () =>
    env.DB.prepare(
      `INSERT OR IGNORE INTO correo_tarjeta_actividad (user_id, draft_id, token, creada_en)
       SELECT ?1, ?2, ?3, ?4
        WHERE EXISTS (SELECT 1 FROM correo_tarjeta WHERE user_id = ?1 AND draft_id = ?2 AND usada_en IS NULL)
          AND (SELECT COUNT(*) FROM correo_tarjeta_actividad WHERE user_id = ?1 AND draft_id = ?2) < ?5`,
    )
      .bind(userId, draftId, guardado, now, TOKEN_INICIO_MAX)
      .run(),
  );
  // Se lee DESPUÉS de guardar: si el cron cerró entre medias, o ya había cerrado, esta tarjeta la retira quien llama.
  const fila = await d1("actividad-fila", () =>
    env.DB.prepare("SELECT usada_en, cerrada_en FROM correo_tarjeta WHERE user_id = ? AND draft_id = ?")
      .bind(userId, draftId)
      .first<{ usada_en: number | null; cerrada_en: number | null }>(),
  );
  if (!fila || fila.usada_en !== null) return "sin_tarjeta";
  return fila.cerrada_en !== null ? "cerrada" : "guardada";
}

export async function actividadesDe(env: Env, userId: string, draftId: string): Promise<string[]> {
  const res = await d1("actividades", () =>
    env.DB.prepare("SELECT token FROM correo_tarjeta_actividad WHERE user_id = ? AND draft_id = ?").bind(userId, draftId).all<{ token: string }>(),
  );
  return (res.results ?? []).map((r) => r.token);
}

export async function olvidarActividad(env: Env, userId: string, draftId: string, guardado: string): Promise<void> {
  await d1("olvidar-actividad", () =>
    env.DB.prepare("DELETE FROM correo_tarjeta_actividad WHERE user_id = ? AND draft_id = ? AND token = ?")
      .bind(userId, draftId, guardado)
      .run(),
  );
}

/** Borrado de cuenta. Nunca lanza: la migración puede no estar aplicada. */
export async function borrarTarjetasCorreo(env: Env, userId: string): Promise<void> {
  try {
    await d1("borrar-cuenta", () =>
      env.DB.batch([
        env.DB.prepare("DELETE FROM correo_tarjeta_actividad WHERE user_id = ?").bind(userId),
        env.DB.prepare("DELETE FROM correo_tarjeta WHERE user_id = ?").bind(userId),
      ]),
    );
  } catch (err) {
    console.log(`[correo-tarjeta] borrado fallo: ${String(err).slice(0, 80)}`);
  }
  if (!env.KV) return;
  for (const k of (await env.KV.list({ prefix: prefijo(userId) })).keys) await env.KV.delete(k.name);
}
