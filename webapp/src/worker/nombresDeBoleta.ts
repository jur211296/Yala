/**
 * Quién es quién en una boleta: de los nombres que dijo la frase a las personas de la lista. Port de `ReceiptPeopleMatcher` y
 * `ReceiptNameTolerance` (`Yala/App/Logic/ReceiptSplitLogic.swift`): sin IA, y sin que la lista salga del navegador.
 */

/** Una persona de la boleta. `clave`: la de miembro en un grupo; desde Personas, una propia de la hoja. */
export interface PersonaDeBoleta {
  clave: string;
  nombre: string;
  esTu: boolean;
}

export const plegarNombre = (s: string): string =>
  s
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/\s+/g, " ")
    .trim();

/** Artículos que pueden ir delante de un nombre («el negro», «la Carla») en los idiomas de la app. */
const ARTICULOS = new Set(["el", "la", "los", "las", "o", "a", "os", "as", "il", "lo", "le", "les", "der", "die", "das", "the", "de", "het"]);

/** Nombre → apodos y diminutivos comunes, plegados (`ReceiptNameTolerance.nicknames`). */
export const APODOS: Record<string, readonly string[]> = {
  jose: ["pepe", "pepito", "chepe"],
  francisco: ["paco", "pancho", "curro", "fran"],
  francisca: ["paca", "pancha", "fran"],
  ignacio: ["nacho"],
  luis: ["lucho", "luchito"],
  antonio: ["tono", "tonio", "toni", "tony"],
  guillermo: ["memo", "guille"],
  eduardo: ["lalo", "edu"],
  rosario: ["charo", "chayo"],
  guadalupe: ["lupe", "lupita"],
  concepcion: ["concha", "conchi", "conchita"],
  alejandro: ["alex", "ale"],
  alejandra: ["alex", "ale"],
  sofia: ["sofi"],
  carolina: ["caro"],
  daniel: ["dani"],
  daniela: ["dani"],
  gabriel: ["gabi"],
  gabriela: ["gabi"],
  valeria: ["vale"],
  valentina: ["vale", "valen"],
  matias: ["mati"],
  nicolas: ["nico"],
  rafael: ["rafa"],
  santiago: ["santi"],
  sebastian: ["seba", "sebas"],
  tomas: ["tomi"],
  manuel: ["manolo", "manu"],
  enrique: ["quique", "kike"],
  jesus: ["chucho", "chuy"],
  federico: ["fede"],
  javier: ["javi"],
  gonzalo: ["gonza"],
  micaela: ["mica"],
  florencia: ["flor"],
  agustin: ["agus"],
  agustina: ["agus"],
  rodrigo: ["rodri"],
  miguel: ["migue"],
  fernando: ["fer", "nando"],
  fernanda: ["fer"],
  roberto: ["beto", "rober"],
  alberto: ["beto"],
  humberto: ["beto"],
  patricia: ["paty", "pati"],
  mercedes: ["meche"],
  isabel: ["isa", "chabela"],
  margarita: ["marga"],
  victoria: ["vicky", "vicki"],
  cristina: ["cris"],
  cristian: ["cris"],
  christopher: ["chris"],
  michael: ["mike"],
  william: ["will", "bill"],
  robert: ["rob", "bob"],
  james: ["jim", "jimmy"],
  elizabeth: ["liz", "beth"],
  katherine: ["kate", "katie"],
  jennifer: ["jen", "jenny"],
};

const NOMBRES_DE: ReadonlyMap<string, ReadonlySet<string>> = (() => {
  const m = new Map<string, Set<string>>();
  const pon = (palabra: string, nombre: string) => m.set(palabra, (m.get(palabra) ?? new Set()).add(nombre));
  for (const [nombre, apodos] of Object.entries(APODOS)) {
    pon(nombre, nombre);
    for (const a of apodos) pon(a, nombre);
  }
  return m;
})();

function compartenApodo(a: string, b: string): boolean {
  const x = NOMBRES_DE.get(a);
  const y = NOMBRES_DE.get(b);
  return !!x && !!y && [...x].some((n) => y.has(n));
}

const SUFIJOS: [string[], string[]][] = [
  [["citos", "cito", "itos", "ito"], ["a"]],
  [["citas", "cita", "itas", "ita"], ["o", "os"]],
];

function raiz(nombre: string): string {
  if ((nombre.endsWith("os") || nombre.endsWith("as")) && nombre.length > 3) return nombre.slice(0, -2);
  return /[aeiou]$/.test(nombre) && nombre.length > 2 ? nombre.slice(0, -1) : nombre;
}

/** «Anita» de «Ana», «Carlitos» de «Carlos»; sin cruzar el género («Danielito» no es Daniela). */
function esDiminutivo(palabra: string, nombre: string): boolean {
  for (const [sufijos, prohibidos] of SUFIJOS) {
    const sufijo = sufijos.find((s) => palabra.endsWith(s));
    if (!sufijo) continue;
    const base = palabra.slice(0, -sufijo.length);
    return base.length >= 2 && !prohibidos.some((p) => nombre.endsWith(p)) && base === raiz(nombre);
  }
  return false;
}

/** «Mario» y «María», «Luis» y «Luisa»: son personas distintas. */
function soloCambiaElGenero(a: string, b: string): boolean {
  if (`${a}a` === b || `${b}a` === a) return true;
  if (a.length !== b.length || a.length < 2 || a.slice(0, -1) !== b.slice(0, -1)) return false;
  return new Set(["ao", "oa"]).has(a.slice(-1) + b.slice(-1));
}

/** Iguala lo que en español suena igual y quita letras dobles. */
function sonido(palabra: string): string {
  const cambios: [string, string][] = [
    ["ch", "x"],
    ["ll", "y"],
    ["j", "y"],
    ["qu", "k"],
    ["ce", "se"],
    ["ci", "si"],
    ["h", ""],
    ["v", "b"],
    ["z", "s"],
    ["c", "k"],
    ["w", "gu"],
  ];
  return cambios.reduce((s, [de, a]) => s.replaceAll(de, a), palabra).replace(/(.)\1+/gu, "$1");
}

/** Distancia de edición (poner, quitar o cambiar una letra). */
export function distancia(a: string, b: string): number {
  const x = [...a];
  const y = [...b];
  let previa = y.map((_, j) => j).concat(y.length);
  x.forEach((cx, i) => {
    const fila = [i + 1];
    y.forEach((cy, j) => fila.push(Math.min(previa[j + 1]! + 1, fila[j]! + 1, previa[j]! + (cx === cy ? 0 : 1))));
    previa = fila;
  });
  return previa[y.length]!;
}

function esErrata(a: string, b: string): boolean {
  const x = sonido(a);
  const y = sonido(b);
  if (x === y) return true;
  if (Math.min(a.length, b.length) < 4 || x[0] !== y[0]) return false;
  return distancia(x, y) <= (Math.max(x.length, y.length) >= 8 ? 2 : 1);
}

/** ¿Es la misma persona aunque no se escriba igual? Recibe una palabra plegada por lado (`isSamePerson`). */
export function mismaPersona(dicho: string, nombre: string): boolean {
  if (!dicho || !nombre) return false;
  if (dicho === nombre) return true;
  if (soloCambiaElGenero(dicho, nombre)) return false;
  return compartenApodo(dicho, nombre) || esDiminutivo(dicho, nombre) || esDiminutivo(nombre, dicho) || esErrata(dicho, nombre);
}

/** Una sola persona o ninguna: nombre entero, primera palabra y, si nada casa, un parecido con una sola candidata. */
function casar(plegado: string, personas: readonly PersonaDeBoleta[]): PersonaDeBoleta | undefined {
  const enteras = personas.filter((p) => plegarNombre(p.nombre) === plegado);
  if (enteras.length) return enteras.length === 1 ? enteras[0] : undefined;
  const primera = plegado.split(" ")[0]!;
  const primeraDe = (p: PersonaDeBoleta) => plegarNombre(p.nombre).split(" ")[0]!;
  const porPrimera = personas.filter((p) => primeraDe(p) === primera);
  if (porPrimera.length) return porPrimera.length === 1 ? porPrimera[0] : undefined;
  const parecidas = personas.filter((p) => mismaPersona(primera, primeraDe(p)));
  return parecidas.length === 1 ? parecidas[0] : undefined;
}

/**
 * De los nombres de la frase a las personas de la boleta: `@me` es quien usa la web, `@all` todos. Un nombre gana a «todos»
 * en la misma línea. Lo que no casa con nadie, o casa con más de una, va a `sinCasar`: quien llama deja esa línea «entre
 * todos» y lo dice (no se le carga entera a los que sí casaron). Quien usa la web solo casa por `@me`: en la lista se llama
 * «Yo» o «Tú».
 */
export function personasDeLinea(nombres: readonly string[], personas: readonly PersonaDeBoleta[]): { claves: string[]; todos: boolean; sinCasar: string[] } {
  const claves: string[] = [];
  const sinCasar: string[] = [];
  let todos = false;
  const yo = personas.find((p) => p.esTu);
  const demas = personas.filter((p) => !p.esTu);
  const pon = (clave: string) => (claves.includes(clave) ? null : claves.push(clave));
  for (const n of nombres) {
    const f = plegarNombre(n);
    if (!f) continue;
    if (n === "@all") todos = true;
    else if (n === "@me") {
      if (yo) pon(yo.clave);
    } else {
      const palabras = f.split(" ");
      const p = casar(f, demas) ?? (palabras.length > 1 && ARTICULOS.has(palabras[0]!) ? casar(palabras.slice(1).join(" "), demas) : undefined);
      if (p) pon(p.clave);
      else if (!sinCasar.includes(n)) sinCasar.push(n);
    }
  }
  return { claves, todos: todos && claves.length === 0, sinCasar };
}
