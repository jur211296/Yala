/** «Para guardar, falta el monto y la categoría» (NUEVO-28), como `missingFieldsForSave` de la app. */
import { lang } from "../../i18n";
import { tNuevo } from "../../i18n/areas/nuevo-registro";

/** «el monto, la cuenta y la categoría», con la conjunción del idioma. */
export function enLista(cosas: readonly string[], idioma: string = lang()): string {
  try {
    return new Intl.ListFormat(idioma, { type: "conjunction" }).format(cosas);
  } catch {
    // Un navegador sin `ListFormat`: separadas por comas.
    return cosas.join(", ");
  }
}

/** Lo que falta, todo junto, o `null` si se puede guardar. */
export function faltaParaGuardar({ monto, cuentas, categoria }: {
  /** ¿Hay un monto que se entienda? */
  monto: boolean;
  /** Las cuentas que pide (vacías si faltan). `null`: no pide ninguna. */
  cuentas: { cuenta: string } | { origen: string; destino: string } | null;
  /** ¿Hay categoría, o no hace falta? */
  categoria: boolean;
}): string | null {
  const falta: string[] = [];
  if (!monto) falta.push(tNuevo.faltaMonto);
  if (cuentas && "cuenta" in cuentas && !cuentas.cuenta) falta.push(tNuevo.faltaCuenta);
  if (cuentas && "origen" in cuentas) {
    if (!cuentas.origen) falta.push(tNuevo.faltaOrigen);
    if (!cuentas.destino) falta.push(tNuevo.faltaDestino);
  }
  if (!categoria) falta.push(tNuevo.faltaCategoria);
  if (falta.length > 0) return tNuevo.paraGuardarFalta(enLista(falta));
  return cuentas && "origen" in cuentas && cuentas.origen === cuentas.destino ? tNuevo.dosDistintas : null;
}
