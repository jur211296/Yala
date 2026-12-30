/**
 * Los servicios que Yala reconoce como suscripción: `SubscriptionBrandCatalog` de la app, con sus mismos nombres, alias y orden (el
 * orden desempata). Una prueba lo compara con el Swift. No es el banco de logos (`MerchantCatalog.json`), que trae cientos de
 * comercios: con ese, un supermercado pasaría por suscripción.
 */
import { normalizarNombre } from "../../client/app/logos/comercios";

export interface Servicio {
  id: string;
  nombre: string;
  alias: readonly string[];
}

const S = (id: string, nombre: string, ...alias: string[]): Servicio => ({ id, nombre, alias });

export const SERVICIOS: readonly Servicio[] = [
  S("netflix", "Netflix"),
  S("spotify", "Spotify", "spotify premium"),
  S("disneyplus", "Disney+", "disney plus", "disney", "star plus", "star+"),
  S("max", "Max", "hbo", "hbo max"),
  S("primevideo", "Prime Video", "amazon prime", "prime", "amazon prime video"),
  S("youtube", "YouTube Premium", "youtube", "youtube music"),
  S("applemusic", "Apple Music"),
  S("icloud", "iCloud+", "icloud", "icloud plus"),
  S("appletv", "Apple TV+", "apple tv", "apple tv plus"),
  S("appleone", "Apple One"),
  S("chatgpt", "ChatGPT", "chatgpt plus", "openai"),
  S("claude", "Claude", "claude pro", "anthropic"),
  S("googleone", "Google One", "google drive", "google storage"),
  S("microsoft365", "Microsoft 365", "office 365", "office", "microsoft"),
  S("xbox", "Xbox Game Pass", "xbox", "game pass"),
  S("playstation", "PlayStation Plus", "ps plus", "playstation"),
  S("nintendo", "Nintendo Switch Online", "nintendo"),
  S("crunchyroll", "Crunchyroll"),
  S("paramountplus", "Paramount+", "paramount", "paramount plus"),
  S("vix", "ViX", "vix premium"),
  S("deezer", "Deezer"),
  S("twitch", "Twitch"),
  S("canva", "Canva", "canva pro"),
  S("notion", "Notion"),
  S("dropbox", "Dropbox"),
  S("adobe", "Adobe", "adobe creative cloud", "creative cloud", "photoshop", "lightroom"),
  S("duolingo", "Duolingo", "duolingo super", "duolingo plus"),
  S("linkedin", "LinkedIn Premium", "linkedin"),
  S("uberone", "Uber One", "uber"),
  S("rappi", "Rappi Turbo", "rappi", "rappi prime", "rappi pro"),
  S("pedidosya", "PedidosYa Plus", "pedidosya", "pedidos ya"),
  S("audible", "Audible"),
  S("kindle", "Kindle Unlimited", "kindle"),
  S("patreon", "Patreon"),
  S("github", "GitHub", "github copilot", "copilot"),
  S("zoom", "Zoom"),
  S("strava", "Strava"),
  S("headspace", "Headspace"),
  S("tinder", "Tinder"),
  S("smartfit", "Smart Fit", "smartfit"),
];

const FORMAS = SERVICIOS.flatMap((s) => [s.nombre, ...s.alias].map((f) => [normalizarNombre(f), s] as const));

/** El servicio que casa con un nombre: es él, un alias, o empieza por él y sigue otra palabra. Gana la forma más larga (`match`). */
export function servicioDe(nombre: string): Servicio | null {
  const n = normalizarNombre(nombre);
  let mejor: readonly [string, Servicio] | null = null;
  for (const f of FORMAS) if ((n === f[0] || n.startsWith(`${f[0]} `)) && f[0].length > (mejor?.[0].length ?? 0)) mejor = f;
  return mejor?.[1] ?? null;
}

/** El de un pago: el elegido a mano, ninguno si lo quitó, o el que casa con su nombre (`resolve`). */
export function servicioDePago(guardado: string | null | undefined, nombre: string): Servicio | null {
  if (guardado === "none") return null;
  return SERVICIOS.find((s) => s.id === guardado) ?? servicioDe(nombre);
}
