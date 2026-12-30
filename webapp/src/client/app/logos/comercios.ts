/**
 * Qué logo lleva un pago, con las reglas de la app (`MerchantCatalog.swift`): el banco de comercios es el mismo archivo del iPhone
 * (`Yala/App/Logic/MerchantLogos/MerchantCatalog.json`) y sus imágenes también; `vite.config.ts` las publica en `/assets/logos-…/`.
 *
 * Lo guardado (`brand_logo_id`): vacío es automático por el nombre, `none` es sin logo y un id es el elegido a mano (si ese comercio ya
 * no existe, el automático). La foto propia (`custom_logo_ref`) gana a todo.
 */

/** Un comercio del banco. `logo` es el nombre de su imagen; sin ella se pintan sus iniciales. */
export interface Comercio {
  id: string;
  name: string;
  category: string;
  aliases?: string[];
  logo?: string | null;
  countries?: string[];
}

/** Lo que se pinta: la imagen o, sin ella, las iniciales sobre un color. */
export interface Logo {
  id: string;
  nombre: string;
  imagen: string | null;
  iniciales: string;
  color: string;
}

export interface Banco {
  porId: ReadonlyMap<string, Comercio>;
  indice: readonly (readonly [string, Comercio])[];
  /** Alfabético, para elegir a mano. */
  lista: readonly Comercio[];
}

/** Lo que se guarda cuando la persona quita el logo. */
export const SIN_LOGO = "none";

/** Las iniciales y el color de las suscripciones conocidas (`SubscriptionBrandCatalog.swift`; lo compara una prueba). */
export const MARCAS: Readonly<Record<string, readonly [string, string]>> = {
  netflix: ["N", "#E50914"],
  spotify: ["S", "#1DB954"],
  disneyplus: ["D+", "#113CCF"],
  max: ["M", "#002BE7"],
  primevideo: ["P", "#00A8E1"],
  youtube: ["YT", "#FF0000"],
  applemusic: ["♪", "#FA243C"],
  icloud: ["iC", "#3693F3"],
  appletv: ["tv", "#1C1C1E"],
  appleone: ["1", "#1C1C1E"],
  chatgpt: ["AI", "#10A37F"],
  claude: ["C", "#D97757"],
  googleone: ["G", "#4285F4"],
  microsoft365: ["M", "#D83B01"],
  xbox: ["X", "#107C10"],
  playstation: ["PS", "#003791"],
  nintendo: ["N", "#E60012"],
  crunchyroll: ["C", "#F47521"],
  paramountplus: ["P+", "#0064FF"],
  vix: ["V", "#FF5A00"],
  deezer: ["D", "#A238FF"],
  twitch: ["T", "#9146FF"],
  canva: ["C", "#00C4CC"],
  notion: ["N", "#1C1C1E"],
  dropbox: ["D", "#0061FF"],
  adobe: ["A", "#FA0F00"],
  duolingo: ["D", "#58CC02"],
  linkedin: ["in", "#0A66C2"],
  uberone: ["U", "#1C1C1E"],
  rappi: ["R", "#FF441F"],
  pedidosya: ["PY", "#FA0050"],
  audible: ["A", "#F8991C"],
  kindle: ["K", "#232F3E"],
  patreon: ["P", "#FF424D"],
  github: ["GH", "#24292F"],
  zoom: ["Z", "#0B5CFF"],
  strava: ["S", "#FC4C02"],
  headspace: ["H", "#F47D31"],
  tinder: ["T", "#FE3C72"],
  smartfit: ["SF", "#FFB800"],
};

const PALETA = ["#3D36B3", "#0F7A80", "#C2185B", "#E65100", "#2E7D32", "#1565C0", "#6A1B9A", "#AD1457", "#00838F", "#4E342E"] as const;

const palabras = (s: string) => new Set(s.split(" "));
const RUIDO_DELANTE = palabras(
  "pago pagos recibo recibos tarjeta tarj tc credito debito cuota cuotas plan suscripcion subscripcion subscription mensualidad membresia servicio factura deuda prestamo seguro poliza renovacion abono cargo cobro compra de del la el los las mi a al en cuenta",
);
const RUIDO_DETRAS = palabras("pe peru sac saa sa srl eirl ltda inc llc corp mx co cl ar ec credito debito visa mastercard mensual anual pago cuota online web");
const RAZON_SOCIAL = [["s", "a", "c"], ["s", "a", "a"], ["s", "r", "l"], ["e", "i", "r", "l"], ["s", "a"]] as const;
const SIN_INICIAL = palabras("de del la el y the of and");

/** Minúsculas, sin tildes ni signos (menos «+») y con un solo espacio. */
export function normalizarNombre(s: string): string {
  return s
    .normalize("NFD")
    .replace(/\p{Mn}/gu, "")
    .toLowerCase()
    .replace(/[^\p{L}\p{N}+ ]/gu, " ")
    .split(/\s+/)
    .filter(Boolean)
    .join(" ");
}

/** Quita lo que se escribe alrededor del comercio: «Pago Claro», «Recibo Luz del Sur», «Smart Fit J1», «Netflix S.A.C.». */
export function limpiarNombre(normalizado: string): string {
  const t = normalizado.split(" ").filter((x) => x && !/^([a-z]{1,2}[0-9]{1,3}|[0-9]+)$/.test(x));
  while (t.length && RUIDO_DELANTE.has(t[0]!)) t.shift();
  for (let sigue = true; sigue; ) {
    sigue = false;
    if (t.length && RUIDO_DETRAS.has(t[t.length - 1]!)) {
      t.pop();
      sigue = true;
      continue;
    }
    const cola = RAZON_SOCIAL.find((s) => t.length > s.length && s.every((x, i) => t[t.length - s.length + i] === x));
    if (cola) {
      t.splice(-cola.length);
      sigue = true;
    }
  }
  return t.join(" ");
}

export function armarBanco(todos: readonly Comercio[]): Banco {
  const porId = new Map<string, Comercio>();
  const formas = new Map<string, Comercio>();
  for (const c of todos) {
    if (!porId.has(c.id)) porId.set(c.id, c);
    for (const forma of [c.name, ...(c.aliases ?? [])]) {
      const k = normalizarNombre(forma);
      if (k && !formas.has(k)) formas.set(k, c);
    }
  }
  const orden = new Intl.Collator(undefined, { sensitivity: "base" });
  return {
    porId,
    // De la forma más larga a la más corta («uber eats» antes que «uber»); a igual largo, el orden del banco.
    indice: [...formas].sort((a, b) => [...b[0]].length - [...a[0]].length),
    lista: [...todos].sort((a, b) => orden.compare(a.name, b.name)),
  };
}

/** El comercio que casa con el nombre de un pago: es su nombre o empieza por él. */
export function comercioPorNombre(banco: Banco, nombre: string): Comercio | null {
  const casa = (n: string) => banco.indice.find(([k]) => n === k || n.startsWith(`${k} `))?.[1] ?? null;
  const n = normalizarNombre(nombre);
  if (!n) return null;
  const directo = casa(n);
  if (directo) return directo;
  const limpio = limpiarNombre(n);
  return limpio && limpio !== n ? casa(limpio) : null;
}

/** Las iniciales de las dos primeras palabras: «Luz del Sur» es LS. */
export function inicialesDe(nombre: string): string {
  const letras = nombre
    .split(/[^\p{L}\p{N}]+/u)
    .filter((x) => x && !SIN_INICIAL.has(x.toLowerCase()))
    .slice(0, 2)
    .map((x) => [...x][0]!.toUpperCase());
  return letras.join("") || "?";
}

const colorDe = (id: string) => PALETA[[...id].reduce((s, x) => s + x.codePointAt(0)!, 0) % PALETA.length]!;

export function logoDeComercio(c: Comercio): Logo {
  const marca = Object.hasOwn(MARCAS, c.id) ? MARCAS[c.id]! : null;
  return { id: c.id, nombre: c.name, imagen: c.logo ?? null, iniciales: marca?.[0] ?? inicialesDe(c.name), color: marca?.[1] ?? colorDe(c.id) };
}

/** El logo de un pago, o `null` si va con el ícono de su subcategoría. */
export function logoDePago(banco: Banco, guardado: string | null | undefined, nombre: string): Logo | null {
  if (guardado === SIN_LOGO) return null;
  const c = (guardado ? banco.porId.get(guardado) : undefined) ?? comercioPorNombre(banco, nombre);
  return c ? logoDeComercio(c) : null;
}

/** Los que contienen lo escrito en el nombre o en un alias; sin nada escrito, todos. */
export function buscarComercios(banco: Banco, texto: string): readonly Comercio[] {
  const q = normalizarNombre(texto);
  return q ? banco.lista.filter((c) => [c.name, ...(c.aliases ?? [])].some((f) => normalizarNombre(f).includes(q))) : banco.lista;
}
