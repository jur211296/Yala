import { invitarPorCorreoEncendido } from "./groups/invitarPorCorreo/envio";
import { MANIFEST_VERSION } from "./sync/manifest";
import { GROUP_MANIFEST_VERSION } from "./groups/manifest";
import type { Context } from "hono";
import type { Env } from "./env";
import { ROUTES } from "./ai/routes";
import { campanasPublicadas } from "./ofertasPro/campanas";

type Ctx = Context<{ Bindings: Env }>;

/**
 * GET /config — remote-config PÚBLICA del cliente (DIFERIDOS #34, §j.1/§j.2).
 *
 * Kill-switch sin release del CLIENTE: los valores viven en wrangler.toml [vars] (patrón ENFORCE
 * de §j.2 — flip = editar la var + `wrangler deploy`, versionado en git). Sin auth/attest y sin
 * bindings (ni D1 ni KV): es config pre-sesión que las superficies de ENTRADA leen antes de que
 * exista usuario, y un kill-switch no puede caerse por una dependencia.
 *
 * Percent 0-100 por flag (decisión owner 2026-07-17): 0 = OFF, 100 = ON; el cliente computa un
 * bucket estable por instalación y queda dentro si bucket < percent (escalón gradual §j.2 desde
 * el día 1). Ausente/inválido → 0 (fail-closed server-side). Cache pública corta: gobierna el
 * cache CLIENT-side (URLCache del device — Cloudflare NO cachea en el edge respuestas generadas
 * por Workers sin Cache API, y a ≤1 req/instalación/6h el costo de invocación es trivial).
 *
 * ⚠️ **Un flip NO tarda `CONFIG_CACHE_MAX_AGE` en propagar a los devices, y las «6 h» son un PISO, no un
 * techo.** La frase original decía que un flip tardaba ≤ 300 s: engañoso — los 300 s son el techo del cache
 * HTTP, pero el cliente no vuelve a PEDIR este endpoint hasta que su propia ventana vence
 * (`RemoteFlagDecisionLogic.refreshMinInterval = 6 * 60 * 60`). Y ese intervalo es solo el MÍNIMO entre dos
 * fetches: los únicos disparadores son el boot (`AppBootstrapper`), el `onAppear` de Ajustes →
 * Almacenamiento y el del onboarding — **no hay refresh en foreground ni por timer**. ⇒ para un device que
 * no relance la app ni entre en esas pantallas, un flip puede tardar **indefinidamente**. Medido en device
 * en las dos direcciones el 2026-07-31 (6 h fue lo observado, no el límite).
 *
 * Bajar `refreshMinInterval` NO es el arreglo (habría ventana igual, y más tráfico): el arreglo es que el
 * SERVIDOR corte, y eso solo existe hoy para el canal de Grupos (`groups/killSwitch.ts`). Los otros dos
 * percents siguen con esta latencia sin techo.
 */
const CONFIG_CACHE_MAX_AGE = 300;

/** Parse fail-closed de un percent de rollout: entero clampeado a [0,100]; ausente/inválido → 0. */
export function parseRolloutPercent(raw: string | undefined): number {
  if (raw === undefined) return 0;
  const n = Number.parseInt(raw, 10);
  if (Number.isNaN(n)) return 0;
  return Math.min(100, Math.max(0, n));
}

/**
 * Parse fail-closed del umbral de forzado (min-version): número de BUILD (CFBundleVersion) por
 * debajo del cual el cliente muestra la pantalla bloqueante. Piso 0 = desactivado (ningún build < 0).
 * Ausente/inválido → 0. SIN clamp superior: los builds crecen sin techo (≠ percents).
 */
export function parseMinBuild(raw: string | undefined): number {
  if (raw === undefined) return 0;
  const n = Number.parseInt(raw, 10);
  if (Number.isNaN(n)) return 0;
  return Math.max(0, n);
}

/**
 * Lado mayor, en px, al que la app reduce una foto antes de leerla (sesión 2, paso 6). Sale de la fila `photo.read`
 * de la tabla: si la fila cambia de modelo, el tamaño viaja con ella sin release. `null` = la fila no fija uno.
 */
export function photoMaxEdge(): number | null {
  const r = ROUTES["photo.read"];
  return r.mode === "managed" ? (r.params.image?.maxEdge ?? null) : null;
}

/**
 * ¿Está encendida la capa de IA liviana de la Bandeja (`inbox.enrich`)? Solo con "on" exacto: fail-closed, porque
 * encendida manda a la IA datos que la política tiene que nombrar antes (lote Legal de 2.3.1).
 */
export function bandejaIAEnabled(raw: string | undefined): boolean {
  return raw === "on";
}

export function handleConfig(c: Ctx): Response {
  const body = {
    v: 1,
    flags: {
      cloudModeRolloutPercent: parseRolloutPercent(c.env.CLOUD_MODE_ROLLOUT_PERCENT),
      cloudOnboardingChoiceRolloutPercent: parseRolloutPercent(c.env.CLOUD_ONBOARDING_CHOICE_ROLLOUT_PERCENT),
      groupsBackendRolloutPercent: parseRolloutPercent(c.env.GROUPS_BACKEND_ROLLOUT_PERCENT),
      // Yala IA en modo nube con herramientas. La app lo trata como fail-closed en TODOS sus builds (no hereda el
      // «ausente = encendido» de DEV), y el gateway corta por su lado con el mismo valor (`ai/explore/index.ts`).
      aiCloudExploreRolloutPercent: parseRolloutPercent(c.env.AI_CLOUD_EXPLORE_ROLLOUT_PERCENT),
      // «Otra cuenta de Apple» en la app (inicio de sesión web de Apple). Pide el proveedor web de Apple en el Supabase
      // del entorno: staging lo tiene, producción no (2026-11-06). Ausente, la app lo trata como su `absentDefault`.
      appleWebSignInRolloutPercent: parseRolloutPercent(c.env.APPLE_WEB_SIGN_IN_ROLLOUT_PERCENT),
    },
    // Forzado de actualización (min-version). YA NO es DARK: desde D-R1 paso 1 el cliente de producción
    // fetchea /config (CloudBackendConfig.isConfigured pasó a true), así que lo único que separa al
    // usuario de una pantalla bloqueante es este valor. 0 = desactivado; lo vigila
    // test/wrangler.forceupdate.test.ts.
    forceUpdate: {
      minSupportedBuild: parseMinBuild(c.env.MIN_SUPPORTED_BUILD),
    },
    // IA: lo que la app necesita saber de la tabla tarea → modelo para preparar la petición (sesión 2).
    ai: {
      photoMaxEdge: photoMaxEdge(),
      // La capa de IA liviana de la Bandeja: apagada, la app ni siquiera manda la petición (siguen las reglas).
      bandejaIA: bandejaIAEnabled(c.env.BANDEJA_IA),
    },
    // Invitar por correo a un grupo (YAL-40): apagado, la app no enseña la entrada.
    groups: {
      inviteByEmail: invitarPorCorreoEncendido(c.env),
    },
    // Campañas de ofertas de Yala Pro (YAL-786): vigentes y programadas. Lista vacía = la app no enseña ninguna.
    pro: {
      campaigns: campanasPublicadas(c.env.PRO_OFFER_CAMPAIGNS, Date.now()),
    },
    // Versión del capability_manifest de ESTE Worker. La app la lee del pull y del Merkle, no de aquí; aquí la lee
    // el guard de despliegue (`scripts/check-manifest-not-older.mjs`), que no deja desplegar un Worker con un
    // manifest más viejo que el que ya está: los teléfonos que hablan la versión nueva verían rechazadas sus filas.
    // Y la del manifest de GRUPOS (card u8cl), por lo mismo: un Worker con el de Grupos más viejo poda o rechaza
    // columnas que los teléfonos nuevos ya mandan.
    sync: {
      manifestVersion: MANIFEST_VERSION,
      groupsManifestVersion: GROUP_MANIFEST_VERSION,
    },
  };
  return new Response(JSON.stringify(body), {
    status: 200,
    headers: {
      "content-type": "application/json",
      "cache-control": `public, max-age=${CONFIG_CACHE_MAX_AGE}`,
    },
  });
}
