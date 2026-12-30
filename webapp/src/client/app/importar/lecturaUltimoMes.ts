/**
 * «Empieza con tu último mes» (YAL-865): lo que la guía decide sin pintar nada. De un estado de cuenta a filas para importar, y el
 * saldo que tiene que quedar (`Importar24Logica`).
 */
import { addDays, type Day } from "../../../../../shared-core/src/logic/dates";
import { leerMovimientos, type Linea } from "../estadoDeCuentaPdf";
import { aTabla, NUEVA, notaLimpia, ordenDeFechas, prepararArchivo, sugerirColumnas, type CategoriaImportable, type FilaConId, type OrdenDeFecha, type SubcategoriaQueFalta } from "../importarArchivo";

/** El id de la cuenta que se crea al guardar. */
export const CUENTA_NUEVA = `${NUEVA}ultimo-mes`;
/** Lo que la cola de la Bandeja admite al día desde la web (`WEB_DRAFTS_PER_DAY`). */
export const BANDEJA_MAX = 30;

export interface Leido {
  /** La moneda del documento; la principal si no la dice. */
  divisa: string;
  filas: FilaConId[];
  /** Los que están en otra moneda y no entran en la cuenta. */
  otraMoneda: number;
  /** Las subcategorías que el archivo trae y no existen. */
  subcategorias: SubcategoriaQueFalta[];
}

/** La moneda que más se repite; `principal` si ninguna. */
function masUsada(monedas: readonly (string | null)[], principal: string): string {
  const n = new Map<string, number>();
  for (const m of monedas) if (m) n.set(m, (n.get(m) ?? 0) + 1);
  return [...n].sort((a, b) => b[1] - a[1])[0]?.[0] ?? principal;
}

/** Del texto de un PDF. `tarjeta`: lo escrito en positivo es un consumo. */
export function leerDelPdf(paginas: readonly Linea[][], o: { hoy: string; principal: string; tarjeta: boolean; mdy: boolean; id: (n: number) => string }): Leido {
  // El año que el banco no escribe es el que deja la fecha más cerca de hoy.
  const { filas } = leerMovimientos(paginas, { periodo: { desde: addDays(o.hoy as Day, -45), hasta: o.hoy as Day }, tarjeta: o.tarjeta, mdy: o.mdy });
  const valen = filas.filter((f) => f.dia <= o.hoy);
  const divisa = masUsada(valen.map((f) => f.moneda), o.principal);
  const suyas = valen.filter((f) => !f.moneda || f.moneda === divisa);
  return {
    divisa,
    filas: suyas.map((f) => ({ n: f.id + 1, id: o.id(f.id), fecha: f.dia, importe: f.monto, divisa, cuenta: CUENTA_NUEVA, subcategoria: null, nota: notaLimpia(f.nombre) })),
    otraMoneda: valen.length - suyas.length,
    subcategorias: [],
  };
}

/** De un Excel o CSV: todo va a una cuenta y las categorías que faltan se crean, como en la app (`Importar24Guardado.leerTabla`). */
export function leerDeTabla(crudas: string[][], o: { hoy: string; principal: string; orden: OrdenDeFecha; categorias: readonly CategoriaImportable[]; id: (n: number) => string }): Leido | null {
  const tabla = aTabla(crudas);
  const { cuenta: _cuenta, ...mapeo } = sugerirColumnas(tabla.cabeceras, tabla.filas.slice(0, 5));
  if (mapeo.fecha === undefined || mapeo.importe === undefined) return null;
  const codigo = (s: string | undefined) => (/^[A-Za-z]{3}$/.test((s ?? "").trim()) ? s!.trim().toUpperCase() : null);
  const divisa = masUsada(mapeo.divisa === undefined ? [] : tabla.filas.map((f) => codigo(f[mapeo.divisa!])), o.principal);
  const { filas, faltan } = prepararArchivo(tabla, mapeo, {
    orden: ordenDeFechas(tabla.filas.map((f) => f[mapeo.fecha!] ?? ""), o.orden),
    cuentaPorDefecto: CUENTA_NUEVA,
    cuentas: [{ id: CUENTA_NUEVA, nombre: "", divisa, archivada: false }],
    categorias: o.categorias,
    divisaPorDefecto: divisa,
    hoy: o.hoy,
    crearCategorias: true,
  });
  return {
    divisa,
    // El saldo inicial no: con cuánto queda la cuenta lo dice la persona.
    filas: filas.filter((f) => !f.error && f.clase !== "saldo").map((f) => ({ ...f, id: o.id(f.n) })),
    otraMoneda: filas.filter((f) => f.error?.motivo === "moneda").length,
    subcategorias: faltan.subcategorias,
  };
}

/**
 * El saldo de hoy con el que la cuenta tiene que quedar. En una nueva, el que dice el banco; en una que ya existe, el que tenía.
 * Lo que va a la Bandeja aún no suma: se descuenta para que cuadre al aprobarlo. `null`: no hay nada que corregir.
 */
export function saldoObjetivo(o: { nueva: boolean; delBanco: number | null; antes: number | null; enBandeja: number }): number | null {
  const base = o.nueva ? o.delBanco : o.antes;
  return base === null ? null : Math.round((base - o.enBandeja) * 100) / 100;
}
