/**
 * El Worker «yala-web»: sirve la página y hace de servidor de la web. Rutas:
 *
 *   GET  /api/config            clave pública de Turnstile y entorno (sin sesión)
 *   GET  /api/me                con sesión: el nombre de la cuenta, si es «solo Grupos» y si tiene el alta pendiente. Sin ella, 401
 *   POST /api/onboarding/activar    el alta desde la web (paridad 9/9): activa la cuenta en la nube (`onboarding.ts`)
 *   POST /api/onboarding/completar  la termina: semilla, cuentas con su saldo inicial y divisa principal
 *   (las lecturas sin Grupos —de /api/panel a /api/pagos— están en `rutas.ts`)
 *   GET  /api/panel             saldos, entradas y salidas del mes y últimos registros (núcleo compartido)
 *   GET  /api/registros         movimientos de 50 en 50, con filtros (`buscar_movimientos`)
 *   GET  /api/categorias        categorías y subcategorías, para filtrar y para apuntar
 *   GET  /api/bandeja           lo pendiente en la Bandeja del iPhone y lo enviado que aún no recogió
 *   GET  /api/bandeja/archivados  lo guardado o descartado de la Bandeja (lote 14)
 *   GET  /api/estadisticas      Resumen, Distribución y Tendencias de un período (`?periodo=`, lote 2)
 *   GET  /api/pagos             próximos cobros de 30 días y suscripciones (lote 2)
 *   POST /api/borradores        apuntar un gasto: a la cola común de borradores (decisión D9)
 *   POST /api/borradores/editar     cambia un borrador de la web que el iPhone aún no recogió ({id, …}, lote 3)
 *   POST /api/borradores/descartar  lo retira de la cola ({id}, lote 3)
 *   POST …                      escribir directo en la nube personal: las rutas de `rutasEscritura.ts` (escritura directa)
 *   POST /api/ia/…              IA (partes 6 a 9): las rutas de `ia.ts`, por la entrada `WebAIGateway` del gateway
 *   GET  /api/grupos            Grupos (lote 3, lectura): resumen y una tarjeta por grupo, por el gateway
 *   GET  /api/grupos/detalle    un grupo (`?id=`): banda, deudas, saldos, gastos y pagos
 *   GET  /api/grupos/exportar   los gastos, los pagos y tu balance de todos tus grupos sin archivar, para descargarlos juntos
 *   POST /api/grupos/gasto-exacto   un gasto con cuotas exactas por persona (dividir una boleta, paridad 4/9)
 *   GET  /api/sesiones          las sesiones web de la cuenta
 *   POST /api/sesiones/cerrar   cierra otra sesión web de la cuenta ({id}); `cerrar-otras` cierra todas menos esta
 *   POST /api/cuenta/activar-completo  una cuenta «solo Grupos» pasa al alta (YAL-859); `seguir-en-grupos` vuelve antes de crear nada
 *   POST /api/cuenta/eliminar   elimina la cuenta ({confirmado: true}): sale de sus grupos y borra todo, por el gateway
 *   GET  /api/dispositivo/sesiones          el iPhone («Navegadores conectados»), con el token de su sesión
 *   POST /api/dispositivo/sesiones/cerrar   ídem, una ({id}) o `cerrar-todas`
 *   POST /auth/start            verifica Turnstile y manda al login de Apple o Google (vía Supabase)
 *   GET  /auth/callback         vuelta del login: entra (o explica por qué no) y deja la cookie
 *   POST /auth/password         SOLO staging: lo mismo con contraseña, para las pruebas de punta a punta
 *   POST /auth/logout           cierra la sesión web y la de Supabase que llevaba dentro
 *   POST /auth/qr/start         entrar con el iPhone: verifica Turnstile y da un código QR ligado a este navegador
 *   POST /auth/qr/renovar       el código siguiente (cada 60 s, hasta 10 min) sin volver a Turnstile
 *   POST /auth/qr/estado        ¿lo aprobó el iPhone? Aprobado: abre la sesión web y deja la cookie
 *   GET  /api/dispositivo/vincular?codigo=   el iPhone lee un código: qué navegador y desde dónde
 *   POST /api/dispositivo/vincular           el iPhone lo aprueba, tras Face ID ({codigo})
 *   lo demás                    la página (Vite), con las mismas cabeceras de seguridad
 *
 * Los POST con cookie exigen `Origin` = este origen (además de la cookie `SameSite=Lax`): un formulario de otro sitio no
 * puede hacer entrar, salir ni apuntar a nadie. Las rutas `/api/dispositivo/*` no leen la cookie: solo el Bearer.
 */
import { loginReturnUrl, isStaging, publicOrigin, type Env } from "./env";
import { configProblems } from "./config";
import { defaultFetch, guardEgress, type Fetcher } from "./egress";
import { withHeaders } from "./headers";
import { lectorDePrestamos } from "./prestamosDelFlujo";
import { allow, clientIp } from "./ratelimit";
import { cloudKind } from "./cloud";
import {
  authorizeReadOnly,
  closeWebSession,
  currentUser,
  exchangeReadOnly,
  grantReadOnly,
  logout,
  passwordLogin,
  pkceLogin,
  refreshTokens,
  socialAuthorizeUrl,
  type Account,
  type NormalSession,
} from "./supabase";
import { verifyTurnstile } from "./turnstile";
import { makeReaderVerifier, type ReaderVerifier } from "./verify";
import { bearer, makeAppVerifier, type AppVerifier } from "./device";
import { approximateCity, describeBrowser } from "./ua";
import {
  QR_CHAIN_SECONDS,
  QR_CODE_TTL_SECONDS,
  QR_COOKIE,
  browserHash,
  displayCode,
  newPairingCode,
  normalizeCode,
  pairing,
  qrChallenge,
  qrCookie,
  qrVerifier,
  type PairingRecord,
} from "./pairing";
import { NOT_DELETED } from "../../../shared-core/src/data";
import { InvalidInputError, toolContext } from "./data";
import { subirFotoA, verFoto } from "./logoDePago";
import { rutaDeLectura } from "./rutas";
import { registroParaGrupo } from "./escrituraMovimientos";
import { rutaDeEscritura, RUTAS_DE_ALTA, RUTAS_DE_ESCRITURA, type MapaDeEscritura, type PeticionDeEscritura, type RutaDeEscritura } from "./rutasEscritura";
import { estadoDelAlta } from "./onboarding";
import { conRenovacion, llamarRpc, nodoWeb, RelojHlc, respuestaDeError } from "./escrituraPersonal";
import { clienteCorreo } from "./correoBanco";
import { clienteConexiones } from "./iaConectadas";
import { permisosDeIA, SIN_PERMISOS } from "./lecturas/permisosIA";
import { clienteIA, leerCuerpoDeIA, respuestaDeErrorIA, rutaDeIA, RUTAS_DE_IA, type MapaDeIA, type RutaDeIA } from "./ia";
import { diaDelCupo, discardWebDraft, editWebDraft, insertWebDraft, parseWebDraft, WEB_DRAFTS_PER_DAY } from "./drafts";
import { converterFor, groupDetail, groupsExport, groupsList, GroupsUnavailableError, misPrestamos, unGrupo, type CorteDePersona } from "./groups";
import { parseJoin, parseOpeningBalance, parseRole } from "./groupsAdmin";
import { soloVentas } from "./lecturas/cuotas";
import type { VentaALaPersona } from "./lecturas/personas";
import {
  escribirGastoExacto,
  parseExactExpense,
  parseExpense,
  parseExpenseEdit,
  parseGroupSettings,
  parseInviteRef,
  parseMember,
  parseMoveRecord,
  parseMyName,
  parseNewGroup,
  parseNewPerson,
  parseRowRef,
  parseLoan,
  parseLoanDate,
  parseSettlement,
  writeErrorResponse,
  type GroupsWriterBinding,
  type WebCreateGroupResult,
  type WebJoinResult,
  type WebInviteResult,
  type WebInvitesResult,
  type WebWriteResult,
  type WebExactExpenseInput,
} from "./groupsWrite";
import { equalSplit } from "../../../shared-core/src/logic/groupSplit";
import { loadPrefs, loadRates, resolvePreferredCurrency, zoneOf, type ToolContext } from "../../../shared-core/src/toolCore";
import { isPid, sessionIndex, toPublic, type SessionEntry } from "./sessions";
import {
  LOGIN_COOKIE,
  LOGIN_TTL_SECONDS,
  SESSION_COOKIE,
  clearSessionCookie,
  createSession,
  deleteSession,
  deleteSessionByKey,
  kvKey,
  loadSession,
  loginCookie,
  randomToken,
  readCookie,
  remainingSeconds,
  s256,
  saveSession,
  savePendingLogin,
  sessionCookie,
  takePendingLogin,
  type Session,
} from "./session";

export interface AppDeps {
  /** El `fetch` de salida SIN envolver: la app lo pasa siempre por la lista cerrada. */
  fetcher?: Fetcher;
  verify?: ReaderVerifier;
  /** Verifica el token de la app (iPhone) en `/api/dispositivo/*`. */
  appVerify?: AppVerifier;
  nowSec?: () => number;
  /** Las rutas de escritura directa (`rutasEscritura.ts`); las pruebas pasan las suyas. */
  escritura?: MapaDeEscritura;
  /** El milisegundo del reloj HLC de la escritura directa. */
  nowMs?: () => number;
  /** Las rutas de IA (`ia.ts`); las pruebas pasan las suyas. */
  ia?: MapaDeIA;
}

/** Margen con el que se refresca el acceso antes de que caduque. */
const REFRESH_MARGIN_SECONDS = 60;
const MAX_FORM_BYTES = 8 * 1024;
const MAX_JSON_BYTES = 4 * 1024;

export type Aviso = "sin-nube" | "solo-grupos" | "error" | "cancelado" | "caducada" | "verificacion" | "salida" | "limite";

function log(evento: string, extra: Record<string, unknown> = {}) {
  console.log(JSON.stringify({ evento, ...extra }));
}

function json(body: unknown, status = 200, extra: HeadersInit = {}): Response {
  return Response.json(body, { status, headers: extra });
}

function goTo(path: string, cookies: string[] = []): Response {
  const headers = new Headers({ Location: path });
  for (const c of cookies) headers.append("Set-Cookie", c);
  return new Response(null, { status: 303, headers });
}

function aviso(a: Aviso, cookies: string[] = []): Response {
  return goTo(`/?aviso=${a}`, cookies);
}

function sameOrigin(request: Request, env: Env): boolean {
  return request.headers.get("Origin") === publicOrigin(env);
}

async function readForm(request: Request): Promise<FormData | null> {
  // Sin `Content-Length` (chunked) no se sabe el tamaño antes de leer: se rechaza. Los formularios de los navegadores
  // siempre lo mandan.
  const raw = request.headers.get("Content-Length");
  const len = raw === null ? NaN : Number(raw);
  if (!Number.isFinite(len) || len > MAX_FORM_BYTES) return null;
  const type = request.headers.get("Content-Type") ?? "";
  if (!type.startsWith("application/x-www-form-urlencoded") && !type.startsWith("multipart/form-data")) return null;
  try {
    return await request.formData();
  } catch {
    return null;
  }
}

/** Un cuerpo JSON pequeño. `null` si no es JSON, no dice su tamaño o pasa de `max`. */
async function readJson(request: Request, max = MAX_JSON_BYTES): Promise<unknown | null> {
  const raw = request.headers.get("Content-Length");
  const len = raw === null ? NaN : Number(raw);
  if (!Number.isFinite(len) || len > max) return null;
  if (!(request.headers.get("Content-Type") ?? "").startsWith("application/json")) return null;
  try {
    return await request.json();
  } catch {
    return null;
  }
}

export function createApp(deps: AppDeps = {}) {
  const nowSec = deps.nowSec ?? (() => Math.floor(Date.now() / 1000));

  return {
    async fetch(request: Request, env: Env): Promise<Response> {
      const url = new URL(request.url);
      const problems = configProblems(env);
      if (problems.length > 0) {
        console.error(JSON.stringify({ evento: "config_invalida", problemas: problems }));
        return withHeaders(env as Env, url.pathname, json({ error: "no_disponible" }, 503, { "Retry-After": "300" }));
      }
      const fetcher = guardEgress(env, deps.fetcher ?? defaultFetch);
      const verify = deps.verify ?? makeReaderVerifier(env);
      const appVerify = deps.appVerify ?? makeAppVerifier(env);
      const ctx = { env, fetcher, verify, appVerify, now: nowSec(), escritura: deps.escritura ?? RUTAS_DE_ESCRITURA, ia: deps.ia ?? RUTAS_DE_IA, nowMs: deps.nowMs ?? (() => Date.now()) };
      let res: Response;
      try {
        res = await route(request, url, ctx);
      } catch (err) {
        console.error(JSON.stringify({ evento: "web_error", ruta: url.pathname, error: err instanceof Error ? err.name : "desconocido" }));
        if (err instanceof InvalidInputError && url.pathname.startsWith("/api/")) res = json({ error: "entrada" }, 400);
        else if (err instanceof GroupsUnavailableError) res = json({ error: "grupos_no_disponible", motivo: err.reason }, 503, { "Retry-After": "30" });
        else res = url.pathname.startsWith("/api/") ? json({ error: "no_disponible" }, 503) : aviso("error");
      }
      return withHeaders(env, url.pathname, res);
    },
  };
}

interface Ctx {
  env: Env;
  fetcher: Fetcher;
  verify: ReaderVerifier;
  appVerify: AppVerifier;
  now: number;
  escritura: MapaDeEscritura;
  ia: MapaDeIA;
  nowMs: () => number;
}

async function route(request: Request, url: URL, ctx: Ctx): Promise<Response> {
  const { env } = ctx;
  const path = url.pathname;
  const method = request.method.toUpperCase();

  if (path.startsWith("/api/dispositivo/")) return deviceRoute(request, path, method, ctx);

  if (path.startsWith("/api/")) {
    if (method === "GET") {
      if (path === "/api/config") return json({ turnstileSiteKey: env.TURNSTILE_SITE_KEY, entorno: env.ENVIRONMENT });
      if (path === "/api/me")
        return withLive(request, ctx, async (live) =>
          json({
            nombre: live.account.nombre,
            correo: live.account.correo,
            equipoCompartido: live.session.shared,
            soloGrupos: live.session.soloGrupos,
            // Con quién se guarda en este navegador lo de Yala IA (la conversación del día, las preguntas que quedan): no dice quién es.
            persona: await claveDePersona(live.session.sub),
            ...(live.session.alta ? { alta: true } : {}),
          }),
        );
      if (path === "/api/grupos") return withLive(request, ctx, (live) => listGroups(ctx, live));
      if (path === "/api/grupos/exportar") return withLive(request, ctx, (live) => groupsGuard(async () => json(await groupsExport(ctx.env.GATEWAY_GROUPS, live.session.access))));
      if (path === "/api/grupos/detalle") return withLive(request, ctx, (live) => oneGroup(ctx, live, url.searchParams.get("id")));
      if (path === "/api/grupos/invitaciones") return withLive(request, ctx, (live) => groupInvites(ctx, live, url.searchParams.get("id")));
      if (path === "/api/sesiones") return withLive(request, ctx, async (live) => json({ sesiones: await liveEntries(ctx, live.session.sub, live.session.pid) }));
      if (path === "/api/pagos/foto") return withFull(request, ctx, (live) => verFoto(env, ctx.fetcher, live.session.access, live.session.sub, url.searchParams.get("ref")));
      // El resto de lecturas (Panel, Registros, Estadísticas…) están en `rutas.ts`.
      const ruta = rutaDeLectura(path);
      if (ruta)
        return (ruta.alcance === "viva" ? withLive : withFull)(request, ctx, async (live) => {
          const lector = readCtx(ctx, live);
          const prestamos = lectorDePrestamos(lector, env.GATEWAY_GROUPS, live.session.access);
          return json(await ruta.leer({ lector, q: url.searchParams, env, sub: live.session.sub, nowMs: ctx.now * 1000, prestamos }));
        });
      return json({ error: "no_existe" }, 404);
    }
    if (method !== "POST") return json({ error: "metodo" }, 405);
    if (!sameOrigin(request, env)) return json({ error: "origen" }, 403);
    if (path === "/api/borradores") return withFull(request, ctx, (live) => newDraft(request, ctx, live));
    if (path === "/api/borradores/editar") return withFull(request, ctx, (live) => changeDraft(request, ctx, live));
    if (path === "/api/borradores/descartar") return withFull(request, ctx, (live) => dropDraft(request, ctx, live));
    if (path === "/api/grupos/gasto") return withLive(request, ctx, (live) => groupWrite(request, ctx, live, "gasto"));
    if (path === "/api/grupos/gasto-exacto") return withLive(request, ctx, (live) => groupWrite(request, ctx, live, "exacto"));
    if (path === "/api/grupos/registro") return withFull(request, ctx, (live) => moveRecord(request, ctx, live));
    if (path === "/api/grupos/pago") return withLive(request, ctx, (live) => groupWrite(request, ctx, live, "pago"));
    if (path === "/api/grupos/invitar") return withLive(request, ctx, (live) => groupWrite(request, ctx, live, "invitar"));
    const gestion = GESTION_DE_GRUPOS[path];
    if (gestion) return withLive(request, ctx, (live) => groupManage(request, ctx, live, gestion));
    if (path === "/api/sesiones/cerrar") return withLive(request, ctx, (live) => closeOne(request, ctx, live.session.sub, live.session.access, live.session.pid));
    // El alta desde la web (paridad 9/9): solo con la marca de alta en la sesión.
    const alta = rutaDeEscritura(path, RUTAS_DE_ALTA);
    if (alta) return withLive(request, ctx, (live) => altaWrite(request, ctx, live, alta, path));
    if (path === "/api/cuenta/eliminar") return withLive(request, ctx, (live) => eliminarCuenta(request, ctx, live));
    if (path === "/api/cuenta/activar-completo") return withLive(request, ctx, (live) => activarCompleto(ctx, live));
    if (path === "/api/cuenta/seguir-en-grupos") return withLive(request, ctx, (live) => Promise.resolve(seguirEnGrupos(live)));
    if (path === "/api/sesiones/cerrar-otras") return withLive(request, ctx, (live) => closeAll(ctx, live.session.sub, live.session.access, live.session.pid));
    // Escritura directa en la nube personal (`rutasEscritura.ts`): solo con la nube completa.
    const escritura = rutaDeEscritura(path, ctx.escritura);
    if (escritura) return withFull(request, ctx, (live) => personalWrite(request, ctx, live, escritura));
    // IA (`ia.ts`): cada ruta dice si le basta la sesión o pide la nube completa.
    const ia = rutaDeIA(path, ctx.ia);
    if (ia) return (ia.alcance === "viva" ? withLive : withFull)(request, ctx, (live) => handleIA(request, ctx, live, ia));
    return json({ error: "no_existe" }, 404);
  }

  if (path.startsWith("/auth/qr/")) {
    if (method !== "POST") return json({ error: "metodo" }, 405);
    if (!sameOrigin(request, env)) return json({ error: "origen" }, 403);
    const bucket = path === "/auth/qr/start" ? "RL_AUTH" : "RL_QR";
    if (!(await allow(env, bucket, clientIp(request)))) return json({ error: "limite" }, 429, { "Retry-After": "60" });
    if (path === "/auth/qr/start") return qrStart(request, ctx);
    if (path === "/auth/qr/renovar") return qrRenew(request, ctx);
    if (path === "/auth/qr/estado") return qrStatus(request, ctx);
    return json({ error: "no_existe" }, 404);
  }

  if (path.startsWith("/auth/")) {
    if (!(await allow(env, "RL_AUTH", clientIp(request)))) {
      return method === "GET" ? aviso("limite") : new Response("Demasiados intentos. Prueba en un minuto.", { status: 429, headers: { "Retry-After": "60" } });
    }
    if (path === "/auth/callback" && method === "GET") return callback(request, url, ctx);
    if (method !== "POST") return new Response("No existe", { status: 404 });
    if (!sameOrigin(request, env)) return new Response("Origen no permitido", { status: 403 });
    if (path === "/auth/start") return start(request, ctx);
    if (path === "/auth/logout") return signOut(request, ctx);
    if (path === "/auth/password" && isStaging(env)) return passwordEntry(request, ctx);
    return new Response("No existe", { status: 404 });
  }

  // La página. Solo GET y HEAD; el resto no tiene nada que hacer aquí.
  if (method !== "GET" && method !== "HEAD") return new Response("No existe", { status: 405 });
  return env.ASSETS.fetch(request);
}

// ─── Entrar ────────────────────────────────────────────────────────────────────────────────────────────────────

async function start(request: Request, ctx: Ctx): Promise<Response> {
  const { env, fetcher } = ctx;
  const form = await readForm(request);
  const provider = form?.get("provider");
  if (provider !== "apple" && provider !== "google") return aviso("error");
  const shared = form?.get("compartido") === "1";
  const turnstile = form?.get("cf-turnstile-response");
  const human = await verifyTurnstile(env, fetcher, typeof turnstile === "string" ? turnstile : null, request.headers.get("CF-Connecting-IP"));
  if (!human) {
    log("web_turnstile_rechazado");
    return aviso("verificacion");
  }
  const verifier = randomToken();
  const nonce = await savePendingLogin(env.WEB_KV, { verifier, shared, provider });
  const location = socialAuthorizeUrl(env, provider, loginReturnUrl(env), await s256(verifier));
  return goTo(location, [loginCookie(nonce, LOGIN_TTL_SECONDS)]);
}

async function callback(request: Request, url: URL, ctx: Ctx): Promise<Response> {
  const { env, fetcher } = ctx;
  const clear = loginCookie("", 0);
  const pending = await takePendingLogin(env.WEB_KV, readCookie(request, LOGIN_COOKIE));
  if (url.searchParams.has("error")) return aviso("cancelado", [clear]);
  const code = url.searchParams.get("code");
  if (!pending) return aviso("caducada", [clear]);
  if (!code || code.length > 512) return aviso("error", [clear]);
  const normal = await pkceLogin(env, fetcher, code, pending.verifier);
  if (!normal) return aviso("caducada", [clear]);
  return finishLogin(ctx, request, normal, pending.shared, [clear], pending.provider ?? null);
}

async function passwordEntry(request: Request, ctx: Ctx): Promise<Response> {
  const form = await readForm(request);
  const email = form?.get("email");
  const password = form?.get("password");
  if (typeof email !== "string" || typeof password !== "string" || email.length > 200 || password.length > 200) return aviso("error");
  const normal = await passwordLogin(ctx.env, ctx.fetcher, email, password);
  if (!normal) return aviso("error");
  return finishLogin(ctx, request, normal, form?.get("compartido") === "1", [], "email");
}

/**
 * Con la sesión NORMAL recién abierta: comprueba la nube, consigue la de solo lectura y cierra la normal. Pase lo que
 * pase, la normal no sale de esta función abierta.
 *
 * Paridad 9/9, el alta desde la web: una cuenta sin nube (`none`) entra con la marca de alta y la página le enseña el
 * alta en vez del Panel; una completa que activó la web y no terminó el alta (cerró el navegador a medias: la marca
 * `alta:<sub>` del KV), también. Si web7_05 no está aplicada (`estadoDelAlta` no disponible) o no se sabe el proveedor,
 * todo sigue como antes: «sin nube» no entra. Una cuenta completa de siempre no hace ninguna llamada de más.
 */
async function finishLogin(
  ctx: Ctx,
  request: Request,
  normal: NormalSession,
  shared: boolean,
  cookies: string[] = [],
  provider: string | null = null,
): Promise<Response> {
  const { env, fetcher } = ctx;
  try {
    const kind = await cloudKind(env, fetcher, normal.access);
    // Lote 3 (decisión D3): «solo Grupos» entra, y la web le enseña Grupos y Configurar.
    if (kind === "none" && !provider) {
      log("web_entrada_sin_nube", { tipo: kind, motivo: "sin_proveedor" });
      return aviso("sin-nube", cookies);
    }
    const verifier = randomToken();
    const grant = await grantReadOnly(env, fetcher, normal, { verifier, challenge: await s256(verifier), state: randomToken(16) });
    if (!grant.ok) {
      log("web_permiso_fallido", { paso: grant.step, estado: grant.status ?? null });
      return aviso("error", cookies);
    }
    let alta: string | null = null;
    if (kind === "none") {
      const estado = await estadoDelAlta((fn, args) => llamarRpc(env, fetcher, grant.tokens.access, fn, args));
      if (!estado.disponible) {
        await logout(env, fetcher, grant.tokens.access);
        log("web_entrada_sin_nube", { tipo: kind, motivo: "alta_no_disponible" });
        return aviso("sin-nube", cookies);
      }
      alta = provider;
    } else if (kind === "complete") {
      alta = await env.WEB_KV.get(altaKey(normal.userId));
    }
    const opened = await openReaderSession(ctx, request, grant.tokens, normal.userId, shared, kind === "groups_only", alta);
    if (!opened) return aviso("error", cookies);
    log("web_entrada", { compartido: shared, soloGrupos: kind === "groups_only", alta: alta !== null });
    return goTo("/", [...cookies, opened.cookie]);
  } finally {
    await logout(env, fetcher, normal.access);
  }
}

/**
 * Con los tokens de solo lectura recién canjeados: los comprueba (rol de la web, de este usuario), abre la sesión web,
 * la apunta en la lista de sesiones y cierra la que el navegador ya trajera. `null` si los tokens no valen (y entonces
 * se cierran). La comparten entrar con Apple o Google y el QR.
 */
async function openReaderSession(
  ctx: Ctx,
  request: Request,
  tokens: { access: string; refresh: string },
  expectedSub: string,
  shared: boolean,
  soloGrupos = false,
  alta: string | null = null,
): Promise<{ cookie: string } | null> {
  const { env, fetcher, verify, now } = ctx;
  const check = await verify(tokens.access, expectedSub);
  if (!check.ok) {
    // No es de solo lectura, o no es de la web, o no es de este usuario: no se guarda. Se cierra para no dejarla viva.
    await logout(env, fetcher, tokens.access);
    log("web_permiso_rechazado", { motivo: check.reason });
    return null;
  }
  let token: string;
  const pid = randomToken(9);
  try {
    token = await createSession(
      env.WEB_KV,
      { sub: check.claims.sub, sid: check.claims.sessionId, access: tokens.access, accessExp: check.claims.exp, refresh: tokens.refresh },
      shared,
      now,
      pid,
      soloGrupos,
      alta,
    );
    const browser = describeBrowser(request.headers.get("User-Agent"));
    await sessionIndex(env, check.claims.sub).put(
      { pid, k: await kvKey(token), sid: check.claims.sessionId, creada: now, uso: now, compartido: shared, ...browser, ciudad: approximateCity(request) },
      now + remainingSeconds({ createdAt: now, lastSeen: now, shared }, now),
    );
  } catch (err) {
    // Sin dónde guardarla, la sesión de lectura no la usaría nadie: se cierra en vez de dejarla viva.
    await logout(env, fetcher, tokens.access);
    throw err;
  }
  // Si el navegador ya traía una sesión (volvió a entrar sin salir), la anterior se cierra: una cookie vieja no debe
  // seguir valiendo 30 días.
  await closeSession(ctx, readCookie(request, SESSION_COOKIE));
  return { cookie: sessionCookie(token, shared, remainingSeconds({ createdAt: now, lastSeen: now, shared }, now)) };
}

// ─── Con sesión ────────────────────────────────────────────────────────────────────────────────────────────────

type Fresh = { ok: true; changed: boolean } | { ok: false; gone: boolean };

/** Refresca el acceso si está por caducar (o si `force`). `gone`: la sesión ya no sirve y se borra. */
async function ensureFresh(ctx: Ctx, session: Session, force = false): Promise<Fresh> {
  const { env, fetcher, verify, now } = ctx;
  if (!force && session.accessExp - now > REFRESH_MARGIN_SECONDS) return { ok: true, changed: false };
  const r = await refreshTokens(env, fetcher, session.refresh);
  if (!r.ok) {
    if (r.kind === "rejected") log("web_sesion_retirada", { motivo: `supabase_${r.code}` });
    return { ok: false, gone: r.kind === "rejected" };
  }
  const check = await verify(r.value.access, session.sub);
  if (!check.ok) {
    if (check.reason === "unavailable") return { ok: false, gone: false };
    await logout(env, fetcher, r.value.access);
    log("web_sesion_retirada", { motivo: `token_${check.reason}` });
    return { ok: false, gone: true };
  }
  session.access = r.value.access;
  session.refresh = r.value.refresh;
  session.accessExp = check.claims.exp;
  session.sid = check.claims.sessionId;
  return { ok: true, changed: true };
}

function unauthorized(hadCookie: boolean): Response {
  return json({ error: "sin_sesion" }, 401, hadCookie ? { "Set-Cookie": clearSessionCookie() } : {});
}

interface Live {
  token: string;
  session: Session;
  account: Account;
  /** El handler renovó los tokens (escribir en Grupos con un token de antes de web3_02): hay que guardarlos. */
  refreshed?: boolean;
  /** La cuenta se eliminó: esta sesión ya no se guarda ni renueva su cookie. */
  cerrada?: boolean;
}

/** Borra una sesión que ya no sirve: la del KV y su entrada en la lista. */
async function dropSession(ctx: Ctx, token: string, session: Session): Promise<void> {
  await deleteSession(ctx.env.WEB_KV, token);
  if (session.pid) await sessionIndex(ctx.env, session.sub).remove(session.pid);
}

/**
 * La sesión de esta cookie, VIVA: refrescada si toca y comprobada contra Supabase (`GET /user`) en cada petición. Esa
 * comprobación es lo que hace que una sesión cerrada desde el iPhone deje de leer al momento: PostgREST no mira si la
 * sesión de Supabase sigue abierta, `GET /user` sí. Si sigue viva, corre `handler` y renueva la cookie al salir.
 */
async function withLive(request: Request, ctx: Ctx, handler: (live: Live) => Promise<Response>): Promise<Response> {
  const { env, fetcher, now } = ctx;
  const token = readCookie(request, SESSION_COOKIE);
  const session = await loadSession(env.WEB_KV, token, now);
  if (!token || !session) return unauthorized(!!token);
  if (!(await allow(env, "RL_API", session.sid))) return json({ error: "limite" }, 429, { "Retry-After": "60" });
  // La lista de sesiones manda. Una sesión que no está en ella (cerrada desde el iPhone u otra pestaña, aunque el KV aún
  // sirva una copia vieja en otro punto de presencia; o del lote 0, sin id) no lee, y se borra.
  if (!session.pid || !(await sessionIndex(env, session.sub).has(session.pid, now))) {
    log("web_sesion_retirada", { motivo: session.pid ? "fuera_de_la_lista" : "sin_id" });
    await logout(env, fetcher, session.access);
    await deleteSession(env.WEB_KV, token);
    return unauthorized(true);
  }

  let fresh = await ensureFresh(ctx, session);
  if (!fresh.ok) {
    if (!fresh.gone) return json({ error: "no_disponible" }, 503, { "Retry-After": "30" });
    await dropSession(ctx, token, session);
    return unauthorized(true);
  }
  let changed = fresh.changed;
  let user = await currentUser(env, fetcher, session.access);
  if (user.status === "stale" && !changed) {
    // El JWT dejó de valer antes de lo previsto (reloj, rotación de claves): un refresh y otra vez.
    fresh = await ensureFresh(ctx, session, true);
    if (!fresh.ok) {
      if (!fresh.gone) return json({ error: "no_disponible" }, 503, { "Retry-After": "30" });
      await dropSession(ctx, token, session);
      return unauthorized(true);
    }
    changed = true;
    user = await currentUser(env, fetcher, session.access);
  }
  // Solo `gone` borra: un 4xx sin código de GoTrue (un proxy, un WAF) dice que no se sabe, no que la sesión murió.
  if (user.status === "unknown" || user.status === "stale") return json({ error: "no_disponible" }, 503, { "Retry-After": "30" });
  if (user.status !== "alive") {
    log("web_sesion_retirada", { motivo: `user_${user.status}` });
    await dropSession(ctx, token, session);
    return unauthorized(true);
  }

  const live: Live = { token, session, account: user.account };
  const res = await handler(live);
  if (live.cerrada) return res;
  const wrote = await saveSession(env.WEB_KV, token, session, now, changed || live.refreshed === true);
  if (wrote && session.pid) await touchEntry(ctx, session).catch(() => undefined);
  if (wrote && !session.shared) res.headers.append("Set-Cookie", sessionCookie(token, false, remainingSeconds(session, now)));
  return res;
}

/** Mueve «último uso» (y el `session_id`, si un refresh lo cambió) en la entrada de la lista. */
async function touchEntry(ctx: Ctx, session: Session): Promise<void> {
  if (!session.pid) return;
  await sessionIndex(ctx.env, session.sub).touch(session.pid, ctx.now, session.sid, ctx.now + remainingSeconds(session, ctx.now));
}

function readCtx(ctx: Ctx, live: Live): ToolContext {
  const lector = toolContext(ctx.env, ctx.fetcher, live.session.access, new Date(ctx.now * 1000));
  const grupos = ctx.env.GATEWAY_GROUPS;
  if (!grupos) return lector;
  let leidos: Promise<ReadonlySet<string>> | undefined;
  return { ...lector, personLoans: () => (leidos ??= misPrestamos(lector, grupos, live.session.access)) };
}

/**
 * Como `withLive`, para lo que vive en la nube COMPLETA (Panel, Registros, Bandeja, Apuntar, Estadísticas, Pagos). Una
 * cuenta «solo Grupos» recibe 409 `solo_grupos` y la página le explica por qué (lote 3, decisión D3).
 */
async function withFull(request: Request, ctx: Ctx, handler: (live: Live) => Promise<Response>): Promise<Response> {
  return withLive(request, ctx, (live) => {
    if (live.session.soloGrupos) return Promise.resolve(json({ error: "solo_grupos" }, 409));
    // Paridad 9/9: con el alta a medias no hay nada personal que leer ni escribir; la página enseña el alta.
    if (live.session.alta) return Promise.resolve(json({ error: "alta_pendiente" }, 409));
    return handler(live);
  });
}

// ─── Grupos (lote 3, lectura) ──────────────────────────────────────────────────────────────────────────────────

/** «Una sola moneda» convierte con la tasa de hoy de las filas de la persona; sin filas, con la tabla estática. */
async function groupsRates(ctx: Ctx, live: Live) {
  const hoy = new Date(ctx.now * 1000).toISOString().slice(0, 10);
  return { libro: await loadRates(readCtx(ctx, live), hoy), hoy };
}

async function groupsConverter(ctx: Ctx, live: Live) {
  const { libro, hoy } = await groupsRates(ctx, live);
  return converterFor(libro, hoy);
}

const GROUP_ID_RE = /^[A-Za-z0-9._:-]{1,120}$/;

/**
 * Un gateway que no lee es un 503 que se DEVUELVE, no que se lanza: `withLive` guarda los tokens renovados después del
 * handler, y un throw se saltaba ese guardado (el refresh ya rotado quedaba sin escribir y Supabase podía revocar la
 * sesión por reuso del viejo).
 */
async function groupsGuard(run: () => Promise<Response>): Promise<Response> {
  try {
    return await run();
  } catch (err) {
    if (err instanceof GroupsUnavailableError) {
      log("web_grupos_no_disponible", { motivo: err.reason });
      return json({ error: "grupos_no_disponible", motivo: err.reason }, 503, { "Retry-After": "30" });
    }
    throw err;
  }
}

async function listGroups(ctx: Ctx, live: Live): Promise<Response> {
  // `puedeEscribir`: si esta web puede añadir gastos, para que la nota de la lista no mande al iPhone.
  return groupsGuard(async () => {
    const [tasas, preferida] = await Promise.all([groupsRates(ctx, live), divisaPrincipal(ctx, live)]);
    const lista = await groupsList(ctx.env.GATEWAY_GROUPS, live.session.access, converterFor(tasas.libro, tasas.hoy), preferida ? { divisa: preferida, ...tasas } : null);
    return json({ ...lista, puedeEscribir: !!ctx.env.GATEWAY_GROUPS_WRITER, divisaPrincipal: preferida });
  });
}

/**
 * La moneda principal de la persona: la que propone un grupo nuevo (GRU-40) y a la que van las estadísticas con todas las monedas
 * (GRU-11). Una cuenta «solo Grupos» o con el alta a medias no tiene, y si no se puede leer se sigue sin ella.
 */
async function divisaPrincipal(ctx: Ctx, live: Live): Promise<string | null> {
  if (live.session.soloGrupos || live.session.alta) return null;
  try {
    const lector = readCtx(ctx, live);
    const guardada = resolvePreferredCurrency(await loadPrefs(lector), []);
    if (!guardada.inferred) return guardada.code;
    const cuentas = await lector.reader.all<{ currency_code: string | null }>("accounts", [["select", "currency_code"], NOT_DELETED]);
    return resolvePreferredCurrency(new Map(), cuentas.rows.map((c) => c.currency_code)).code;
  } catch {
    return null;
  }
}

/**
 * Lo que falta cobrar de las ventas en cuotas a una persona, para su ficha (YAL-855). Viven en la nube personal, en el grupo de
 * ustedes dos sin archivar. Una cuenta «solo Grupos» o con el alta a medias no tiene; si no se pueden leer, la ficha sale sin ellas.
 */
async function ventasALaPersona(ctx: Ctx, live: Live, cortes: readonly CorteDePersona[]): Promise<VentaALaPersona[]> {
  const suyos = new Set(cortes.filter((c) => c.esPersona && !c.archivado).map((c) => c.grupo));
  if (live.session.soloGrupos || live.session.alta || suyos.size === 0) return [];
  const ventas = (await soloVentas(readCtx(ctx, live)))?.por_cobrar ?? [];
  return ventas.filter((v) => v.persona !== null && suyos.has(v.persona)).map(({ id, titulo, divisa, faltan }) => ({ id, titulo, divisa, faltan }));
}

async function oneGroup(ctx: Ctx, live: Live, id: string | null): Promise<Response> {
  if (!id || !GROUP_ID_RE.test(id)) return json({ error: "entrada" }, 400);
  return groupsGuard(async () => {
    const [convert, preferida] = await Promise.all([groupsConverter(ctx, live), divisaPrincipal(ctx, live)]);
    const detail = await groupDetail(ctx.env.GATEWAY_GROUPS, live.session.access, id, convert, !!ctx.env.GATEWAY_GROUPS_WRITER, preferida);
    if (!detail) return json({ error: "no_existe" }, 404);
    return json("cortes" in detail ? { ...detail, ventas: await ventasALaPersona(ctx, live, detail.cortes) } : detail);
  });
}

// ─── Grupos (lote 3, escritura: opción A) ──────────────────────────────────────────────────────────────────────

/**
 * Añadir un gasto, saldar o invitar, por la entrada `WebGroupsWriter` del gateway (`groupsWrite.ts`). Una cuenta
 * «solo Grupos» también escribe: es justo para quien la usa.
 *
 * Un token emitido antes de web3_02 lleva el rol de solo lectura y el gateway responde `role`: se renueva una vez (el hook
 * ya da `yala_web`) y se repite. La renovación se marca en `live` para que `withLive` la guarde.
 */
async function groupWrite(request: Request, ctx: Ctx, live: Live, op: "gasto" | "exacto" | "pago" | "invitar"): Promise<Response> {
  const writer = ctx.env.GATEWAY_GROUPS_WRITER;
  if (!writer) return json({ error: "escritura_apagada" }, 409);
  const body = await readJson(request);
  if (body === null) return json({ error: "entrada" }, 400);
  let call: (token: string) => Promise<WebWriteResult | WebInviteResult>;
  if (op === "gasto") {
    const parsed = parseExpense(body);
    if (!parsed.ok) return json({ error: "entrada", campo: parsed.campo }, 400);
    call = (token) => writer.addExpense(token, parsed.value);
  } else if (op === "exacto") {
    // UN gasto con reparto exacto, como en el iPhone (YAL-597). Si el gateway aún no lo acepta, varios de reparto igual
    // sin perder un céntimo (`escribirGastoExacto`), para que el orden de despliegue no rompa nada.
    const parsed = parseExactExpense(body);
    if (!parsed.ok) return json({ error: "entrada", campo: parsed.campo }, 400);
    call = (token) => escribirGastoExacto((t, i) => writer.addExpense(t, i), token, parsed.value, equalSplit);
  } else if (op === "pago") {
    const parsed = parseSettlement(body);
    if (!parsed.ok) return json({ error: "entrada", campo: parsed.campo }, 400);
    call = (token) => writer.addSettlement(token, parsed.value);
  } else {
    const grupo = typeof (body as { grupo?: unknown }).grupo === "string" ? (body as { grupo: string }).grupo : "";
    if (!GROUP_ID_RE.test(grupo)) return json({ error: "entrada", campo: "grupo" }, 400);
    call = (token) => writer.createInvite(token, grupo);
  }
  return runGroupWrite(ctx, live, op, call);
}

/**
 * Pasar un gasto tuyo a un grupo (YAL-850): el registro se lee aquí y el gateway crea el gasto y lo enlaza en una transacción. Un
 * gateway anterior no conoce `moveRecord`: sin él, o sin web9_10 en la base, `escritura_apagada` y no se escribe nada.
 */
async function moveRecord(request: Request, ctx: Ctx, live: Live): Promise<Response> {
  const writer = ctx.env.GATEWAY_GROUPS_WRITER;
  if (!writer || typeof writer.moveRecord !== "function") return json({ error: "escritura_apagada" }, 409);
  const body = await readJson(request);
  if (body === null) return json({ error: "entrada" }, 400);
  const registro = await registroParaGrupo(readCtx(ctx, live), (body as { registro?: unknown }).registro);
  if (registro === "entrada") return json({ error: "entrada", campo: "registro" }, 400);
  if (registro === null) return json({ error: "no_existe" }, 404);
  if (registro === "no") return json({ error: "no_permitido", motivo: "registro" }, 403);
  const parsed = parseMoveRecord(body, registro);
  if (!parsed.ok) return json({ error: "entrada", campo: parsed.campo }, 400);
  return runGroupWrite(ctx, live, "registro", (token) => writer.moveRecord!(token, parsed.value));
}

type AnyWriteResult = WebWriteResult | WebInviteResult | WebCreateGroupResult | WebInvitesResult | WebJoinResult;

/**
 * Llama al gateway con el token de la sesión y traduce la respuesta. Un token sin el rol de escritura (emitido antes de
 * web3_02) se renueva una vez y se repite. Lo comparten las operaciones del lote 3 y las de la paridad 5/9.
 */
async function runGroupWrite(ctx: Ctx, live: Live, op: string, call: (token: string) => Promise<AnyWriteResult>): Promise<Response> {
  let r: AnyWriteResult;
  try {
    r = await call(live.session.access);
    if (!r.ok && r.error === "role") {
      const fresh = await ensureFresh(ctx, live.session, true);
      if (fresh.ok && fresh.changed) {
        live.refreshed = true;
        r = await call(live.session.access);
      }
    }
  } catch (err) {
    log("web_grupos_escritura_error", { op, motivo: String(err).slice(0, 80) });
    return json({ error: "grupos_no_disponible" }, 503, { "Retry-After": "30" });
  }
  if (!r.ok) {
    log("web_grupos_escritura_rechazada", { op, motivo: r.error, detalle: r.detail ?? "" });
    const { status, body: out } = writeErrorResponse(r);
    return json(out, status, status === 503 ? { "Retry-After": "30" } : {});
  }
  log("web_grupos_escritura", { op });
  if ("url" in r) return json({ enlace: r.url, caduca: r.expiresAt }, 201);
  if ("invites" in r)
    return json({ enlaces: r.invites.map((i) => ({ enlace: i.token, url: i.url, creado: i.createdAt, caduca: i.expiresAt, usos: i.uses, maxUsos: i.maxUses })) });
  // Entrar a un grupo (YAL-878): dentro, o a la espera de que un administrador apruebe.
  if ("already" in r) return json({ estado: r.status === "active" ? "dentro" : "espera", grupo: r.groupId });
  const estado = r.status === "already" ? "ya_estaba" : "hecho";
  if ("groupId" in r) return json({ estado, grupo: r.groupId }, r.status === "already" ? 200 : 201);
  return json({ estado }, r.status === "already" ? 200 : 201);
}

// ─── Grupos, paridad 5/9 (YAL-586): crear y ajustar grupos, editar y borrar gastos y pagos, miembros y enlaces ─────

type Gestion = {
  op: string;
  /** El método de `WebGroupsWriter`: si el binding no lo tiene (un doble de prueba anterior), escritura apagada. */
  metodo: keyof GroupsWriterBinding;
  /** El formulario, o el campo que falla. */
  parse: (body: unknown) => { ok: true; value: unknown } | { ok: false; campo: string };
  call: (w: GroupsWriterBinding, token: string, value: never) => Promise<AnyWriteResult>;
};

const grupoDe = (body: unknown): { ok: true; value: string } | { ok: false; campo: string } => {
  const g = (body as { grupo?: unknown } | null)?.grupo;
  return typeof g === "string" && GROUP_ID_RE.test(g) ? { ok: true, value: g } : { ok: false, campo: "grupo" };
};

/** Cada ruta, su formulario y su operación del gateway. Ninguna manda deltas: el gateway los arma. */
const GESTION_DE_GRUPOS: Record<string, Gestion> = {
  "/api/grupos/nuevo": { op: "nuevo", metodo: "createGroup", parse: parseNewGroup, call: (w, t, v) => w.createGroup!(t, v) },
  // YAL-880: una persona, sin crear un grupo.
  "/api/grupos/persona": { op: "persona", metodo: "createPerson", parse: parseNewPerson, call: (w, t, v) => w.createPerson!(t, v) },
  "/api/grupos/ajustes": { op: "ajustes", metodo: "updateGroup", parse: parseGroupSettings, call: (w, t, v) => w.updateGroup!(t, v) },
  "/api/grupos/gasto-editar": { op: "gasto_editar", metodo: "editExpense", parse: parseExpenseEdit, call: (w, t, v) => w.editExpense!(t, v) },
  "/api/grupos/gasto-borrar": { op: "gasto_borrar", metodo: "deleteExpense", parse: parseRowRef, call: (w, t, v) => w.deleteExpense!(t, v) },
  "/api/grupos/pago-borrar": { op: "pago_borrar", metodo: "deleteSettlement", parse: parseRowRef, call: (w, t, v) => w.deleteSettlement!(t, v) },
  "/api/grupos/prestamo": { op: "prestamo", metodo: "addLoan", parse: parseLoan, call: (w, t, v) => w.addLoan!(t, v) },
  "/api/grupos/prestamo-fecha": { op: "prestamo_fecha", metodo: "updateLoanDate", parse: parseLoanDate, call: (w, t, v) => w.updateLoanDate!(t, v) },
  "/api/grupos/miembro-aprobar": { op: "miembro_aprobar", metodo: "approveMember", parse: parseMember, call: (w, t, v) => w.approveMember!(t, v) },
  "/api/grupos/miembro-quitar": { op: "miembro_quitar", metodo: "removeMember", parse: parseMember, call: (w, t, v) => w.removeMember!(t, v) },
  "/api/grupos/salir": { op: "salir", metodo: "leaveGroup", parse: grupoDe, call: (w, t, v) => w.leaveGroup!(t, v) },
  "/api/grupos/mi-nombre": { op: "mi_nombre", metodo: "renameMember", parse: parseMyName, call: (w, t, v) => w.renameMember!(t, v) },
  "/api/grupos/enlace-revocar": { op: "enlace_revocar", metodo: "revokeInvite", parse: parseInviteRef, call: (w, t, v) => w.revokeInvite!(t, v) },
  // YAL-878: administrar, saldos iniciales y entrar con una invitación.
  "/api/grupos/eliminar": { op: "eliminar", metodo: "deleteGroup", parse: grupoDe, call: (w, t, v) => w.deleteGroup!(t, v) },
  "/api/grupos/ceder": { op: "ceder", metodo: "transferGroup", parse: parseMember, call: (w, t, v) => w.transferGroup!(t, v) },
  "/api/grupos/miembro-rol": { op: "miembro_rol", metodo: "setMemberRole", parse: parseRole, call: (w, t, v) => w.setMemberRole!(t, v) },
  "/api/grupos/saldo-inicial": { op: "saldo_inicial", metodo: "saveOpeningBalance", parse: parseOpeningBalance, call: (w, t, v) => w.saveOpeningBalance!(t, v) },
  "/api/grupos/saldo-inicial-borrar": { op: "saldo_inicial_borrar", metodo: "deleteOpeningBalance", parse: parseRowRef, call: (w, t, v) => w.deleteOpeningBalance!(t, v) },
  "/api/grupos/unirse": { op: "unirse", metodo: "joinGroup", parse: parseJoin, call: (w, t, v) => w.joinGroup!(t, v) },
};

async function groupManage(request: Request, ctx: Ctx, live: Live, g: Gestion): Promise<Response> {
  const writer = ctx.env.GATEWAY_GROUPS_WRITER;
  if (!writer) return json({ error: "escritura_apagada" }, 409);
  const body = await readJson(request);
  if (body === null) return json({ error: "entrada" }, 400);
  const parsed = g.parse(body);
  if (!parsed.ok) return json({ error: "entrada", campo: parsed.campo }, 400);
  if (typeof writer[g.metodo] !== "function") return json({ error: "escritura_apagada" }, 409);
  return runGroupWrite(ctx, live, g.op, (token) => g.call(writer, token, parsed.value as never));
}

/** Los enlaces de invitación vivos de un grupo (solo para quien lo administra). Lectura, pero por la entrada que escribe. */
async function groupInvites(ctx: Ctx, live: Live, id: string | null): Promise<Response> {
  const writer = ctx.env.GATEWAY_GROUPS_WRITER;
  if (!writer?.listInvites) return json({ error: "escritura_apagada" }, 409);
  if (!id || !GROUP_ID_RE.test(id)) return json({ error: "entrada", campo: "grupo" }, 400);
  return runGroupWrite(ctx, live, "enlaces", (token) => writer.listInvites!(token, id));
}

// ─── Escritura directa en la nube personal ──────────────────────────────────────────────────────────────────────

/**
 * Corre una ruta de `rutasEscritura.ts` con lo común ya resuelto: el cuerpo JSON, el reloj HLC de esta sesión y `rpc`, que
 * llama a las funciones de web6_01 con el token de la sesión. Si un token de antes de web3_02 responde `role`, se
 * renueva UNA vez (por petición, no por llamada) y se marca en `live` para que `withLive` lo guarde.
 */
async function personalWrite(request: Request, ctx: Ctx, live: Live, ruta: RutaDeEscritura, extra: Partial<PeticionDeEscritura> = {}): Promise<Response> {
  const cuerpo = await readJson(request, ruta.maxBytes);
  if (cuerpo === null) return json({ error: "entrada" }, 400);
  const reloj = new RelojHlc(await nodoWeb(live.session.pid ?? live.session.sub), ctx.nowMs);
  let renovado = false;
  const renovar = async (): Promise<string | null> => {
    if (renovado) return null;
    renovado = true;
    const fresh = await ensureFresh(ctx, live.session, true);
    if (!fresh.ok || !fresh.changed) return null;
    live.refreshed = true;
    return live.session.access;
  };
  const rpc = (fn: Parameters<typeof llamarRpc>[3], args: Record<string, unknown>) =>
    conRenovacion(live.session.access, (token) => llamarRpc(ctx.env, ctx.fetcher, token, fn, args), renovar);
  let r;
  try {
    // El correo del banco (paridad 8/9) va por la entrada `WebMailSettings` del gateway, con el mismo token y su renovación.
    const correo = ctx.env.GATEWAY_WEB_MAIL ? clienteCorreo(ctx.env.GATEWAY_WEB_MAIL, () => live.session.access, renovar) : undefined;
    const conexiones = ctx.env.MCP_CONNECTIONS ? clienteConexiones(ctx.env.MCP_CONNECTIONS, () => live.session.access, renovar) : undefined;
    const lectorDeGrupos = ctx.env.GATEWAY_GROUPS;
    const grupo = lectorDeGrupos ? (id: string) => unGrupo(lectorDeGrupos, live.session.access, id) : undefined;
    const escritorDeGrupos = ctx.env.GATEWAY_GROUPS_WRITER;
    const gastoDeGrupo = escritorDeGrupos
      ? async (gasto: WebExactExpenseInput) => {
          const una = () => escribirGastoExacto((t, i) => escritorDeGrupos.addExpense(t, i), live.session.access, gasto, equalSplit);
          const primera = await una();
          return !primera.ok && primera.error === "role" && (await renovar()) ? una() : primera;
        }
      : undefined;
    const subirFoto: PeticionDeEscritura["subirFoto"] = (ref, bytes) =>
      conRenovacion(live.session.access, (token) => subirFotoA(ctx.env, ctx.fetcher, token, live.session.sub, ref, bytes), renovar);
    r = await ruta.escribir({ cuerpo, sub: live.session.sub, nowMs: ctx.now * 1000, env: ctx.env, reloj, rpc, lector: readCtx(ctx, live), correo, conexiones, grupo, gastoDeGrupo, subirFoto, ...extra });
  } catch (err) {
    // Un throw se saltaría el guardado de los tokens renovados en `withLive`: se devuelve un 503.
    if (err instanceof InvalidInputError) return json({ error: "entrada" }, 400);
    log("web_escritura_error", { ruta: new URL(request.url).pathname, motivo: err instanceof Error ? err.name : "desconocido" });
    return json({ error: "no_disponible" }, 503, { "Retry-After": "30" });
  }
  if (!r.ok) {
    log("web_escritura_rechazada", { ruta: new URL(request.url).pathname, motivo: r.error });
    const { status, body, retryAfter } = respuestaDeError(r);
    return json(body, status, retryAfter ? { "Retry-After": String(retryAfter) } : {});
  }
  log("web_escritura", { ruta: new URL(request.url).pathname });
  return json(r.body, r.status ?? 200);
}

/**
 * El alta desde la web (paridad 9/9): `RUTAS_DE_ALTA` con la maquinaria de la escritura directa, solo con la marca de
 * alta en la sesión (sin ella, 409 `sin_alta`). Al completar, la marca se quita y `withLive` guarda la sesión: la
 * siguiente `/api/me` ya entra al Panel.
 */
async function altaWrite(request: Request, ctx: Ctx, live: Live, ruta: RutaDeEscritura, path: string): Promise<Response> {
  const proveedor = live.session.alta;
  if (!proveedor || !live.session.pid) return json({ error: "sin_alta" }, 409);
  const res = await personalWrite(request, ctx, live, ruta, { alta: { proveedor, dispositivo: `web:${live.session.pid}` } });
  if (!res.ok) return res;
  if (path === "/api/onboarding/activar") {
    // Quien venía de solo Grupos ya tiene la cuenta completa: desde aquí no se vuelve atrás.
    live.session.soloGrupos = false;
    live.refreshed = true;
    // Activada y aún vacía: si cierra el navegador ahora, la próxima entrada la devuelve al alta y no a un Panel vacío.
    await ctx.env.WEB_KV.put(altaKey(live.session.sub), proveedor, { expirationTtl: ALTA_TTL_SECONDS });
  } else if (path === "/api/onboarding/completar") {
    await ctx.env.WEB_KV.delete(altaKey(live.session.sub));
    live.session.alta = null;
    live.refreshed = true;
    log("web_alta_completada");
  }
  return res;
}

// ─── La cuenta (YAL-859): activar Yala completo y eliminarla ─────────────────────────────────────────────────────

/** El estado de la cuenta en la base, con el rol que escribe: un token de antes de web3_02 se renueva una vez. */
function estadoDeLaCuenta(ctx: Ctx, live: Live) {
  return estadoDelAlta((fn, args) =>
    conRenovacion(live.session.access, (token) => llamarRpc(ctx.env, ctx.fetcher, token, fn, args), async () => {
      const fresh = await ensureFresh(ctx, live.session, true);
      if (!fresh.ok || !fresh.changed) return null;
      live.refreshed = true;
      return live.session.access;
    }),
  );
}

/**
 * `POST /api/cuenta/activar-completo`: una sesión «solo Grupos» pasa al alta que ya existe. Aquí no se escribe nada en la cuenta:
 * eso lo hace el primer paso del alta, y hasta entonces se puede volver (`seguir-en-grupos`). Si la cuenta ya se completó en
 * otro sitio, la sesión entra directa.
 */
async function activarCompleto(ctx: Ctx, live: Live): Promise<Response> {
  if (!live.session.soloGrupos) return json({ estado: "completa" });
  const estado = await estadoDeLaCuenta(ctx, live);
  if (!estado.disponible) return json({ error: "escritura_apagada" }, 409);
  live.refreshed = true;
  if (estado.completa && !estado.pendiente) {
    live.session.soloGrupos = false;
    live.session.alta = null;
    log("web_activar_completo", { estado: "completa" });
    return json({ estado: "completa" });
  }
  if (!live.account.proveedor) return json({ error: "escritura_apagada" }, 409);
  live.session.alta = live.account.proveedor;
  log("web_activar_completo", { estado: "alta" });
  return json({ estado: "alta" });
}

/** `POST /api/cuenta/seguir-en-grupos`: «Ahora no» en el alta de quien venía de solo Grupos, mientras no haya activado nada. */
function seguirEnGrupos(live: Live): Response {
  if (!live.session.soloGrupos) return json({ error: "conflicto" }, 409);
  live.session.alta = null;
  live.refreshed = true;
  return json({ estado: "grupos" });
}

/**
 * `POST /api/cuenta/eliminar` `{confirmado: true}`: elimina la cuenta como «Eliminar mi cuenta» del iPhone. Lo hace el gateway
 * (`WebGroupsWriter.deleteAccount`): sale de los grupos y borra todo en una transacción, y limpia lo que vive en Cloudflare.
 * Un gateway anterior no conoce el método, y una base sin web9_18 contesta `disabled`: las dos, `escritura_apagada`.
 *
 * Si la respuesta no aclara qué pasó, se pregunta por la cuenta: una que ya no existe es que se eliminó. Al terminar se cierran
 * aquí todas sus sesiones web; las de Supabase se van con la cuenta.
 */
async function eliminarCuenta(request: Request, ctx: Ctx, live: Live): Promise<Response> {
  const { env, fetcher } = ctx;
  const body = (await readJson(request)) as { confirmado?: unknown } | null;
  if (body?.confirmado !== true) return json({ error: "entrada", campo: "confirmado" }, 400);
  const writer = env.GATEWAY_GROUPS_WRITER;
  if (!writer || typeof writer.deleteAccount !== "function") return json({ error: "escritura_apagada" }, 409);
  const pedir = async (): Promise<WebWriteResult> => {
    try {
      return await writer.deleteAccount!(live.session.access);
    } catch (err) {
      const motivo = String(err).slice(0, 120);
      log("web_eliminar_cuenta_error", { motivo });
      return { ok: false, error: /does not implement/i.test(motivo) ? "disabled" : "upstream" };
    }
  };
  let r = await pedir();
  if (!r.ok && r.error === "role") {
    const fresh = await ensureFresh(ctx, live.session, true);
    if (fresh.ok && fresh.changed) {
      live.refreshed = true;
      r = await pedir();
    }
  }
  if (!r.ok && (r.error === "upstream" || r.error === "token") && (await currentUser(env, fetcher, live.session.access)).status === "gone") {
    r = { ok: true, status: "already" };
  }
  if (!r.ok) {
    log("web_eliminar_cuenta_rechazada", { motivo: r.error });
    const { status, body: out } = writeErrorResponse(r);
    return json(out, status, status === 503 ? { "Retry-After": "30" } : {});
  }
  log("web_cuenta_eliminada");
  live.cerrada = true;
  const { sub } = live.session;
  try {
    const lista = sessionIndex(env, sub);
    for (const e of await lista.list(ctx.now)) {
      await deleteSessionByKey(env.WEB_KV, e.k);
      await lista.remove(e.pid);
    }
    await deleteSession(env.WEB_KV, live.token);
    await env.WEB_KV.delete(altaKey(sub));
  } catch (err) {
    // La cuenta ya no existe: una sesión que quede no lee nada (`GET /user` la da por muerta) y caduca sola.
    log("web_eliminar_cuenta_sesiones", { motivo: String(err).slice(0, 80) });
  }
  return json({ estado: "eliminada" }, 200, { "Set-Cookie": clearSessionCookie() });
}

/** 16 hex de SHA-256 del id: distinta por persona y estable, para que lo guardado en el navegador no pase de una a otra. */
async function claveDePersona(sub: string): Promise<string> {
  const h = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`yala-web-persona|${sub}`)));
  return [...h].slice(0, 8).map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** La marca de «activó la cuenta desde la web y no terminó el alta». Vale 30 días; la base además se niega a sembrar
 *  encima de una cuenta con datos (`web_onboarding_seed`), así que una marca vieja no puede hacer daño. */
const altaKey = (sub: string) => `alta:${sub}`;
const ALTA_TTL_SECONDS = 30 * 24 * 3600;

// ─── IA (partes 6 a 9) ──────────────────────────────────────────────────────────────────────────────────────────

/**
 * Corre una ruta de `ia.ts` con lo común ya resuelto: el cuerpo (JSON o audio, con el tope de la ruta), el lector de la
 * nube y el cliente de la entrada `WebAIGateway`. Si un token de antes de web3_02 responde `role`, se renueva UNA vez por
 * petición y se marca en `live` para que `withLive` lo guarde. Sin el binding, 503 `ia_no_disponible`.
 */
async function handleIA(request: Request, ctx: Ctx, live: Live, ruta: RutaDeIA): Promise<Response> {
  const binding = ctx.env.GATEWAY_WEB_AI;
  if (!binding) return json({ error: "ia_no_disponible" }, 503, { "Retry-After": "300" });
  const cuerpo = await leerCuerpoDeIA(request, ruta);
  if (cuerpo === "grande") return json({ error: "demasiado_grande" }, 413);
  if (cuerpo === null) return json({ error: "entrada" }, 400);
  let renovado = false;
  const renovar = async (): Promise<string | null> => {
    if (renovado) return null;
    renovado = true;
    const fresh = await ensureFresh(ctx, live.session, true);
    if (!fresh.ok || !fresh.changed) return null;
    live.refreshed = true;
    return live.session.access;
  };
  const cliente = clienteIA(binding, () => live.session.access, renovar);
  const nombre = new URL(request.url).pathname;
  const lector = readCtx(ctx, live);
  // El permiso de la persona, antes de mandar nada a la IA (YAL-861). Si no se puede leer, no se usa. Una cuenta «solo Grupos» no
  // tiene preferencias en la nube: lo da en su navegador.
  let permisos = SIN_PERMISOS;
  if (!live.session.soloGrupos) {
    try {
      permisos = await permisosDeIA(lector);
    } catch (err) {
      log("web_ia_permiso_no_leido", { ruta: nombre, motivo: err instanceof Error ? err.name : "desconocido" });
      return json({ error: "ia_no_disponible" }, 503, { "Retry-After": "30" });
    }
    if (!permisos[ruta.permiso]) {
      log("web_ia_sin_permiso", { ruta: nombre, permiso: ruta.permiso });
      return json({ error: "permiso", permiso: ruta.permiso }, 403);
    }
  }
  let r;
  try {
    r = await ruta.manejar({ cuerpo, sub: live.session.sub, nowMs: ctx.now * 1000, env: ctx.env, lector, permisos, ...cliente });
  } catch (err) {
    // Un throw se saltaría el guardado de los tokens renovados en `withLive`: se devuelve un 503.
    if (err instanceof InvalidInputError) return json({ error: "entrada" }, 400);
    log("web_ia_error", { ruta: nombre, motivo: err instanceof Error ? err.name : "desconocido" });
    return json({ error: "ia_no_disponible" }, 503, { "Retry-After": "30" });
  }
  if (!r.ok) {
    log("web_ia_rechazada", { ruta: nombre, motivo: r.error, detalle: r.detail ?? "" });
    const { status, body, retryAfter } = respuestaDeErrorIA(r);
    return json(body, status, retryAfter ? { "Retry-After": String(retryAfter) } : {});
  }
  log("web_ia", { ruta: nombre });
  return json(r.body, r.status ?? 200);
}

// ─── Apuntar ───────────────────────────────────────────────────────────────────────────────────────────────────

async function newDraft(request: Request, ctx: Ctx, live: Live): Promise<Response> {
  const body = await readJson(request);
  if (body === null) return json({ error: "entrada" }, 400);
  const nowMs = ctx.now * 1000;
  const parsed = parseWebDraft(body, nowMs);
  if (!parsed.ok) return json({ error: "entrada", campo: parsed.campo }, 400);
  const day = await cupoDeHoy(ctx, live, nowMs);
  if (!(await sessionIndex(ctx.env, live.session.sub).takeDraftSlot(day, WEB_DRAFTS_PER_DAY))) {
    log("web_borrador_tope");
    return json({ error: "tope_diario", tope: WEB_DRAFTS_PER_DAY }, 429);
  }
  const id = await insertWebDraft(ctx.env, live.session.sub, parsed.value, nowMs);
  log("web_borrador");
  return json({ id }, 201);
}

/**
 * El día del cupo, en la zona de la persona (la que subió su iPhone, como el resto de la web): con UTC, en Lima el cupo
 * se reiniciaba a las 7 p. m. Si la zona no se puede leer, la de por defecto del Worker; el cupo no se queda sin día.
 */
async function cupoDeHoy(ctx: Ctx, live: Live, nowMs: number): Promise<string> {
  const lector = readCtx(ctx, live);
  let tz = ctx.env.DEFAULT_TIMEZONE;
  try {
    const prefs = loadPrefs(lector);
    tz = (await zoneOf(lector, {}, prefs)).tz;
  } catch (err) {
    log("web_borrador_zona_no_leida", { motivo: String(err).slice(0, 80) });
  }
  return diaDelCupo(nowMs, tz);
}

/** Cambia un borrador que la web dejó y el iPhone aún no recogió. Mismas reglas que al apuntarlo. */
async function changeDraft(request: Request, ctx: Ctx, live: Live): Promise<Response> {
  const body = (await readJson(request)) as Record<string, unknown> | null;
  if (body === null) return json({ error: "entrada" }, 400);
  const nowMs = ctx.now * 1000;
  const id = typeof body.id === "string" ? body.id : "";
  const parsed = parseWebDraft(body, nowMs);
  if (!parsed.ok) return json({ error: "entrada", campo: parsed.campo }, 400);
  const changed = await editWebDraft(ctx.env, live.session.sub, id, parsed.value, nowMs);
  if (changed === "entrada") return json({ error: "entrada", campo: "id" }, 400);
  if (!changed) return json({ error: "recogido" }, 409);
  log("web_borrador_editado");
  return json({ id });
}

/** Retira de la cola un borrador que la web dejó y el iPhone aún no recogió. */
async function dropDraft(request: Request, ctx: Ctx, live: Live): Promise<Response> {
  const body = (await readJson(request)) as { id?: unknown } | null;
  const id = typeof body?.id === "string" ? body.id : "";
  const done = await discardWebDraft(ctx.env, live.session.sub, id, ctx.now * 1000);
  if (done === "entrada") return json({ error: "entrada", campo: "id" }, 400);
  if (!done) return json({ error: "recogido" }, 409);
  log("web_borrador_descartado");
  return json({ id });
}

// ─── Sesiones ──────────────────────────────────────────────────────────────────────────────────────────────────

/** Las sesiones vivas de la cuenta (las caducadas las retira el propio índice al leer). */
async function liveEntries(ctx: Ctx, sub: string, currentPid: string | null) {
  return (await sessionIndex(ctx.env, sub).list(ctx.now)).map((e) => toPublic(e, currentPid));
}

/** Cierra una sesión de la lista: su sesión de Supabase (con el token de quien cierra), la del KV y la entrada. */
async function closeEntry(ctx: Ctx, sub: string, callerToken: string, e: SessionEntry): Promise<boolean> {
  const supabase = await closeWebSession(ctx.env, ctx.fetcher, callerToken, e.sid);
  await deleteSessionByKey(ctx.env.WEB_KV, e.k);
  await sessionIndex(ctx.env, sub).remove(e.pid);
  return supabase;
}

async function closeOne(request: Request, ctx: Ctx, sub: string, callerToken: string, currentPid: string | null): Promise<Response> {
  const body = (await readJson(request)) as { id?: unknown } | null;
  const id = body?.id;
  if (!isPid(id)) return json({ error: "entrada" }, 400);
  // Esta misma sesión se cierra con «Salir», que además borra la cookie.
  if (id === currentPid) return json({ error: "es_esta" }, 409);
  const e = (await sessionIndex(ctx.env, sub).list(ctx.now)).find((x) => x.pid === id);
  if (!e) return json({ cerradas: 0 });
  const supabase = await closeEntry(ctx, sub, callerToken, e);
  log("web_sesion_cerrada", { desde: currentPid ? "web" : "iphone", supabase_cerrada: supabase });
  return json({ cerradas: 1 });
}

async function closeAll(ctx: Ctx, sub: string, callerToken: string, currentPid: string | null): Promise<Response> {
  const entries = (await sessionIndex(ctx.env, sub).list(ctx.now)).filter((e) => e.pid !== currentPid);
  let supabase = 0;
  for (const e of entries) if (await closeEntry(ctx, sub, callerToken, e)) supabase++;
  log("web_sesiones_cerradas", { desde: currentPid ? "web" : "iphone", n: entries.length, supabase_cerradas: supabase });
  return json({ cerradas: entries.length });
}

// ─── El iPhone («Navegadores conectados») ──────────────────────────────────────────────────────────────────────

async function deviceRoute(request: Request, path: string, method: string, ctx: Ctx): Promise<Response> {
  const raw = bearer(request);
  if (!raw) return json({ error: "sin_sesion" }, 401);
  const check = await ctx.appVerify(raw);
  if (!check.ok) return check.reason === "unavailable" ? json({ error: "no_disponible" }, 503, { "Retry-After": "30" }) : json({ error: "sin_sesion" }, 401);
  if (!(await allow(ctx.env, "RL_API", `app:${check.sub}`))) return json({ error: "limite" }, 429, { "Retry-After": "60" });
  // La firma sola no basta: un token de una sesión de la app ya cerrada vale hasta su `exp`. `GET /user` sí lo sabe.
  const alive = await currentUser(ctx.env, ctx.fetcher, raw);
  if (alive.status === "unknown") return json({ error: "no_disponible" }, 503, { "Retry-After": "30" });
  if (alive.status !== "alive") return json({ error: "sin_sesion" }, 401);
  if (path === "/api/dispositivo/vincular" && method === "GET") return qrPeek(request, ctx, check.sub);
  if (path === "/api/dispositivo/vincular" && method === "POST") return qrApprove(request, ctx, check.sub, raw);
  if (path === "/api/dispositivo/sesiones" && method === "GET") return json({ sesiones: await liveEntries(ctx, check.sub, null) });
  if (path === "/api/dispositivo/sesiones/cerrar" && method === "POST") return closeOne(request, ctx, check.sub, raw, null);
  if (path === "/api/dispositivo/sesiones/cerrar-todas" && method === "POST") return closeAll(ctx, check.sub, raw, null);
  return json({ error: "no_existe" }, 404);
}

/**
 * Cierra la sesión web de esta cookie y la de Supabase que lleva dentro. Con el acceso caducado `logout` no la
 * encuentra: se refresca antes; si el refresh no responde, se intenta igual con el acceso guardado.
 */
async function closeSession(ctx: Ctx, token: string | null): Promise<boolean> {
  const { env, fetcher, now } = ctx;
  if (!token) return false;
  const session = await loadSession(env.WEB_KV, token, now);
  let closed = false;
  if (session) {
    const fresh = await ensureFresh(ctx, session).catch(() => ({ ok: false as const, gone: false }));
    await logout(env, fetcher, session.access);
    closed = fresh.ok;
    if (session.pid) await sessionIndex(env, session.sub).remove(session.pid);
  }
  await deleteSession(env.WEB_KV, token);
  return closed;
}

async function signOut(request: Request, ctx: Ctx): Promise<Response> {
  const token = readCookie(request, SESSION_COOKIE);
  if (token) log("web_salida", { supabase_cerrada: await closeSession(ctx, token) });
  return aviso("salida", [clearSessionCookie()]);
}

// ─── Entrar con el iPhone (QR, lote 2) ─────────────────────────────────────────────────────────────────────────

/** Crea el objeto de un código nuevo. Reintenta si el código ya existía (40 bits: prácticamente nunca). */
async function newCode(ctx: Ctx, base: Omit<PairingRecord, "creada" | "expira">): Promise<string> {
  for (let i = 0; i < 3; i++) {
    const code = newPairingCode();
    const created = await pairing(ctx.env, code).create({ ...base, creada: ctx.now, expira: ctx.now + QR_CODE_TTL_SECONDS });
    if (created) return code;
  }
  throw new Error("qr: sin código libre");
}

function codeResponse(env: Env, code: string, now: number, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return { codigo: displayCode(code), url: `${publicOrigin(env)}/v/${code}`, expira: now + QR_CODE_TTL_SECONDS, ...extra };
}

async function qrStart(request: Request, ctx: Ctx): Promise<Response> {
  const { env, fetcher, now } = ctx;
  const body = (await readJson(request)) as { turnstile?: unknown; compartido?: unknown } | null;
  const token = typeof body?.turnstile === "string" ? body.turnstile : null;
  if (!(await verifyTurnstile(env, fetcher, token, request.headers.get("CF-Connecting-IP")))) {
    log("web_qr_turnstile_rechazado");
    return json({ error: "verificacion" }, 403);
  }
  const secret = randomToken();
  const browser = describeBrowser(request.headers.get("User-Agent"));
  const code = await newCode(ctx, {
    bh: await browserHash(secret),
    challenge: await qrChallenge(secret),
    inicio: now,
    compartido: body?.compartido === true,
    ...browser,
    ciudad: approximateCity(request),
  });
  log("web_qr_codigo");
  return json(codeResponse(env, code, now), 200, { "Set-Cookie": qrCookie(secret, QR_CHAIN_SECONDS + 180) });
}

async function qrRenew(request: Request, ctx: Ctx): Promise<Response> {
  const { env, now } = ctx;
  const secret = readCookie(request, QR_COOKIE);
  const body = (await readJson(request)) as { codigo?: unknown } | null;
  const old = normalizeCode(body?.codigo);
  if (!secret || !old) return json({ error: "caducado" }, 410);
  const bh = await browserHash(secret);
  const prev = await pairing(env, old).retire(bh, now);
  // Leído por el iPhone, aprobado, de otro navegador o pasados 10 minutos: no se renueva.
  if (!prev || now - prev.inicio > QR_CHAIN_SECONDS) return json({ error: "caducado" }, 410);
  const code = await newCode(ctx, { bh, challenge: await qrChallenge(secret), ...prev });
  return json(codeResponse(env, code, now));
}

async function qrStatus(request: Request, ctx: Ctx): Promise<Response> {
  const { env, fetcher, now } = ctx;
  const secret = readCookie(request, QR_COOKIE);
  const body = (await readJson(request)) as { codigo?: unknown } | null;
  const code = normalizeCode(body?.codigo);
  if (!secret || !code) return json({ estado: "caducado" });
  const st = await pairing(env, code).status(await browserHash(secret), now);
  if (st.estado !== "aprobado") return json(st.estado === "caducado" ? { estado: "caducado" } : { estado: st.estado, expira: st.expira });

  // Aprobado: el código de autorización solo se canjea con el `verifier` que sale de ESTA cookie.
  const clearQr = qrCookie("", 0);
  const grant = await exchangeReadOnly(env, fetcher, st.auth, await qrVerifier(secret));
  if (!grant.ok) {
    log("web_qr_canje_fallido", { estado: grant.status ?? null });
    return json({ estado: "error" }, 200, { "Set-Cookie": clearQr });
  }
  const opened = await openReaderSession(ctx, request, grant.tokens, st.sub, st.compartido);
  if (!opened) return json({ estado: "error" }, 200, { "Set-Cookie": clearQr });
  log("web_entrada", { compartido: st.compartido, via: "qr" });
  const headers = new Headers();
  headers.append("Set-Cookie", clearQr);
  headers.append("Set-Cookie", opened.cookie);
  return json({ estado: "dentro" }, 200, headers);
}

/** El iPhone lee un código: queda suyo y recibe qué navegador lo pidió y desde dónde. */
async function qrPeek(request: Request, ctx: Ctx, sub: string): Promise<Response> {
  const code = normalizeCode(new URL(request.url).searchParams.get("codigo"));
  if (!code) return json({ error: "codigo" }, 400);
  const claimed = await pairing(ctx.env, code).claim(sub, ctx.now);
  if (!claimed) return json({ error: "caducado" }, 404);
  return json({ codigo: displayCode(code), ...claimed.info });
}

/**
 * El iPhone aprueba, tras Face ID. Con SU sesión (que no se guarda): comprueba que la cuenta usa la nube, pide el
 * permiso de solo lectura de la web con el `challenge` del código y deja en el objeto solo el código de autorización.
 */
async function qrApprove(request: Request, ctx: Ctx, sub: string, appToken: string): Promise<Response> {
  const { env, fetcher, now } = ctx;
  const body = (await readJson(request)) as { codigo?: unknown } | null;
  const code = normalizeCode(body?.codigo);
  if (!code) return json({ error: "codigo" }, 400);
  const obj = pairing(env, code);
  const claimed = await obj.claim(sub, now);
  if (!claimed) return json({ error: "caducado" }, 404);
  const kind = await cloudKind(env, fetcher, appToken);
  if (kind !== "complete") return json({ error: kind === "groups_only" ? "solo_grupos" : "sin_nube" }, 409);
  const auth = await authorizeReadOnly(env, fetcher, { access: appToken, userId: sub }, { challenge: claimed.challenge, state: randomToken(16) });
  if (!auth.ok) {
    log("web_qr_permiso_fallido", { paso: auth.step, estado: auth.status ?? null });
    return json({ error: "no_disponible" }, 503, { "Retry-After": "30" });
  }
  if (!(await obj.approve(sub, auth.code, now))) return json({ error: "caducado" }, 404);
  log("web_qr_aprobado");
  return json({ ok: true, navegador: claimed.info.navegador, sistema: claimed.info.sistema });
}
