/**
 * Las descripciones sugeridas de «Nuevo registro»: el port de `DescriptionSuggestionLogic.swift` de la app, para que la
 * persona escriba siempre igual la misma cosa («Uber», no «uber» un día y «Uber viaje» otro).
 *
 * Igual que la app:
 * - Se compara sin mayúsculas, tildes ni espacios de más. La grafía que se propone es la más usada de cada texto.
 * - Primero lo que EMPIEZA por lo escrito (el texto o una de sus palabras), después lo que lo contiene; dentro de cada
 *   grupo, lo más usado y, a igualdad, lo más reciente.
 * - Solo del mismo lado (gasto o ingreso) que el formulario, y nada si lo escrito tiene menos de 2 letras o ya es igual.
 * - Sin ajustes de saldo, que tienen su propio texto.
 *
 * Al elegirla se rellenan la cuenta, la subcategoría y las etiquetas en las que coinciden TODOS los registros con ese texto, dato
 * por dato, y nunca lo que la persona ya eligió (`DescriptionAutofillLogic`). La app arma el índice con todo lo guardado en el teléfono; la web, con los registros cuya nota casa
 * con lo escrito (`/api/registros?nota=`, los 200 más recientes). Sin transferencias: un borrador no puede serlo.
 */

export const MAX_SUGERENCIAS = 5;
export const MIN_LETRAS = 2;

/** Una fila de registro, lo que hace falta de ella. */
export interface FilaParaSugerir {
  nota: string | null;
  fecha: string | null;
  tipo: string;
  subcategoria_id: string | null;
  cuenta_id: string | null;
  /** Los nombres de sus etiquetas. */
  etiquetas?: readonly string[];
}

/** Lo que tienen en común los registros con una descripción; `null`: no coinciden, o no hay. */
export interface Consenso {
  cuenta: string | null;
  subcategoria: string | null;
  etiquetas: string[] | null;
}
export const SIN_CONSENSO: Consenso = { cuenta: null, subcategoria: null, etiquetas: null };

export interface Sugerencia {
  texto: string;
  normalizado: string;
  usos: number;
  /** La fecha del registro más reciente: ordena los empates. */
  ultimo: string;
  ingreso: boolean;
  /** Lo que comparten todos sus registros. Las etiquetas, por su nombre. */
  subcategoria: string | null;
  cuenta: string | null;
  etiquetas: string[] | null;
}

const mismas = (a: readonly string[], b: readonly string[]) => a.length === b.length && a.every((x) => b.includes(x));

/** Dato por dato, el valor común a todas las filas. Una fila sin cuenta o sin categoría rompe el acuerdo de ese dato. */
function consenso(filas: readonly FilaParaSugerir[]): Consenso {
  const [una] = filas;
  if (!una) return SIN_CONSENSO;
  const etiquetas = una.etiquetas ?? [];
  return {
    cuenta: filas.every((f) => f.cuenta_id === una.cuenta_id) ? una.cuenta_id : null,
    subcategoria: filas.every((f) => f.subcategoria_id === una.subcategoria_id) ? una.subcategoria_id : null,
    etiquetas: etiquetas.length > 0 && filas.every((f) => mismas(f.etiquetas ?? [], etiquetas)) ? [...etiquetas] : null,
  };
}

/** Lo que hay en el formulario: qué eligió la persona y qué puso la sugerencia anterior (`antes`), que sí se puede cambiar. */
export interface EnElFormulario {
  cuentaAMano: boolean;
  subcategoria: string;
  etiquetas: readonly string[];
  antes: Consenso;
}

/** Qué se pone: lo que coincide y la persona no eligió. `null`: ese dato no se toca. */
export function loQueRellena(c: Consenso, hay: EnElFormulario): Consenso {
  return {
    cuenta: hay.cuentaAMano ? null : c.cuenta,
    subcategoria: hay.subcategoria && hay.subcategoria !== hay.antes.subcategoria ? null : c.subcategoria,
    etiquetas: hay.etiquetas.length > 0 && !mismas(hay.etiquetas, hay.antes.etiquetas ?? []) ? null : c.etiquetas,
  };
}

/** Sin mayúsculas, tildes ni espacios de más (`folding(.caseInsensitive, .diacriticInsensitive)` de la app). */
export function normalizar(texto: string): string {
  return texto
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .toLowerCase()
    .split(/\s+/)
    .filter(Boolean)
    .join(" ");
}

/** El índice, a partir de los registros. */
export function indice(filas: readonly FilaParaSugerir[]): Sugerencia[] {
  interface Acc {
    grafias: Map<string, number>;
    usos: number;
    ultimo: string;
    filas: FilaParaSugerir[];
  }
  const porClave = new Map<string, Acc>();
  for (const f of filas) {
    if (f.tipo !== "gasto" && f.tipo !== "ingreso") continue;
    const limpio = (f.nota ?? "").trim();
    const norm = normalizar(limpio);
    if (!norm) continue;
    // Gasto e ingreso con el mismo texto son dos entradas: se proponen cada una en su lado.
    const clave = (f.tipo === "ingreso" ? "i:" : "e:") + norm;
    const fecha = f.fecha ?? "";
    let acc = porClave.get(clave);
    if (!acc) {
      acc = { grafias: new Map(), usos: 0, ultimo: "", filas: [] };
      porClave.set(clave, acc);
    }
    acc.grafias.set(limpio, (acc.grafias.get(limpio) ?? 0) + 1);
    acc.usos += 1;
    if (fecha > acc.ultimo) acc.ultimo = fecha;
    acc.filas.push(f);
  }
  return [...porClave].map(([clave, acc]) => {
    // La grafía más usada; a igualdad, la primera en orden alfabético (como la app).
    let texto = "";
    let mas = -1;
    for (const [g, n] of acc.grafias) if (n > mas || (n === mas && g < texto)) [texto, mas] = [g, n];
    return {
      texto,
      normalizado: clave.slice(2),
      usos: acc.usos,
      ultimo: acc.ultimo,
      ingreso: clave.startsWith("i:"),
      ...consenso(acc.filas),
    };
  });
}

/** Hasta `limite` sugerencias para lo escrito. */
export function sugerir(consulta: string, ingreso: boolean, en: readonly Sugerencia[], limite = MAX_SUGERENCIAS): Sugerencia[] {
  const q = normalizar(consulta);
  if ([...q].length < MIN_LETRAS) return [];
  const empiezan: Sugerencia[] = [];
  const contienen: Sugerencia[] = [];
  for (const s of en) {
    if (s.ingreso !== ingreso || s.normalizado === q) continue;
    if (s.normalizado.startsWith(q) || s.normalizado.split(" ").some((p) => p.startsWith(q))) empiezan.push(s);
    else if (s.normalizado.includes(q)) contienen.push(s);
  }
  const orden = (a: Sugerencia, b: Sugerencia) => {
    if (a.usos !== b.usos) return b.usos - a.usos;
    if (a.ultimo !== b.ultimo) return a.ultimo < b.ultimo ? 1 : -1;
    return a.normalizado < b.normalizado ? -1 : a.normalizado > b.normalizado ? 1 : 0;
  };
  return [...empiezan.sort(orden), ...contienen.sort(orden)].slice(0, limite);
}
