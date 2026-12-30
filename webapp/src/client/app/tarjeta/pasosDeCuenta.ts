/**
 * Las reglas de «Nueva cuenta» paso a paso (CTA-32), sin pantalla: qué preguntas tocan, el nombre que se propone y lo que se guarda.
 * Port de `AsistenteCuentaLogica` y `FirstAccountFlowLogic` de la app.
 */
import { lang } from "../../i18n";
import { tCuentas as tc } from "../../i18n/areas/cuentas";
import { tTarjetas } from "../../i18n/areas/tarjetas";
import { leerSaldo } from "../alta";
import type { DatosCuenta } from "../api";
import type { Borrador } from "../cuentaBorrador";
import { leerDeuda } from "../cuentaLogica";

export const TARJETA = "Tarjeta de crédito";
export type Paso = "tipo" | "moneda" | "nombre" | "saldo" | "corte" | "pago" | "aviso" | "resumen";

/** Los tipos en el orden de la app, con el color y el ícono con que nace cada uno. */
export const TIPOS_DEL_ASISTENTE = [
  { valor: "Efectivo", nombre: tc.efectivo, nota: null, color: "#F59E0B", icono: "banknote.fill" },
  { valor: "Cuenta corriente", nombre: tc.corriente, nota: null, color: "#00C2CB", icono: "building.columns.fill" },
  { valor: "Cuenta de ahorros", nombre: tc.ahorros, nota: null, color: "#8B5CF6", icono: "banknote" },
  { valor: TARJETA, nombre: tc.tarjeta, nota: null, color: "#FF4DA6", icono: "creditcard.fill" },
  { valor: "General", nombre: tTarjetas.pasos.todoJunto, nota: tTarjetas.pasos.todoJuntoNota, color: "#6063F1", icono: "creditcard" },
] as const;
export type TipoDeCuenta = (typeof TIPOS_DEL_ASISTENTE)[number]["valor"];

export interface Respuestas {
  tipo: TipoDeCuenta;
  divisa: string;
  /** `null`: el que se propone. */
  nombre: string | null;
  saldo: string;
  /** `null`: «No lo sé». */
  corte: number | null;
  pago: number | null;
  /** Días antes del pago; `null`: sin aviso. */
  aviso: 0 | 1 | 3 | 5 | null;
}

export const respuestasIniciales = (divisa: string): Respuestas => ({ tipo: "Cuenta corriente", divisa, nombre: null, saldo: "", corte: null, pago: null, aviso: null });

/** Con «Solo gastos» no se pregunta el saldo; el corte, el pago y el aviso, solo en una tarjeta, y el aviso si se sabe cuándo se paga. */
export function pasosDe(r: Pick<Respuestas, "tipo" | "pago">, soloGastos: boolean): Paso[] {
  const tarjeta: Paso[] = r.tipo === TARJETA ? ["corte", "pago", ...(r.pago === null ? [] : (["aviso"] as const))] : [];
  return ["tipo", "moneda", "nombre", ...(soloGastos ? [] : (["saldo"] as const)), ...tarjeta, "resumen"];
}

/** Los días antes que se ofrecen: sin día de corte, solo el mismo día. */
export const avisosDe = (corte: number | null): readonly (0 | 1 | 3 | 5)[] => (corte === null ? [0] : [0, 1, 3, 5]);
/** El que sale elegido: un día antes, o el mismo día. */
export const avisoSugerido = (corte: number | null): 0 | 1 => (corte === null ? 0 : 1);

const igual = (a: string, b: string) => a.trim().toLowerCase() === b.trim().toLowerCase();
export const estaUsado = (nombre: string, usados: readonly string[]): boolean => nombre.trim() !== "" && usados.some((u) => igual(u, nombre));

/** «Efectivo», «Mi dinero» o, en las de banco, lo que son; con un número detrás si ya hay una. */
export function nombrePropuesto(tipo: TipoDeCuenta, usados: readonly string[]): string {
  const base = tipo === "General" ? tTarjetas.pasos.miDinero : TIPOS_DEL_ASISTENTE.find((t) => t.valor === tipo)!.nombre;
  if (!estaUsado(base, usados)) return base;
  let n = 2;
  while (estaUsado(`${base} ${n}`, usados)) n += 1;
  return `${base} ${n}`;
}

export const nombreDe = (r: Respuestas, usados: readonly string[]): string => r.nombre ?? nombrePropuesto(r.tipo, usados);
export const saldoDe = (r: Pick<Respuestas, "tipo" | "saldo">): number | null => (r.tipo === TARJETA ? leerDeuda : leerSaldo)(r.saldo);
const avisoVigente = (r: Respuestas) => (r.aviso !== null && !avisosDe(r.corte).includes(r.aviso) ? 0 : r.aviso);

export function datosDe(r: Respuestas, usados: readonly string[], soloGastos: boolean): DatosCuenta {
  const t = TIPOS_DEL_ASISTENTE.find((x) => x.valor === r.tipo)!;
  const saldo = soloGastos ? 0 : (saldoDe(r) ?? 0);
  const aviso = r.pago === null ? null : avisoVigente(r);
  return {
    nombre: nombreDe(r, usados).trim(), tipo: r.tipo, divisa: r.divisa, color: t.color, icono: t.icono, excluida: false,
    ...(saldo !== 0 ? { saldo, idioma: lang() } : {}),
    ...(r.tipo === TARJETA ? { tarjeta: { corte: r.corte, pago: r.pago ?? 1, aviso: aviso !== null, dias_antes: aviso ?? 0, limite: null } } : {}),
  };
}

/** «Usar formulario», con lo respondido. */
export function alFormulario(r: Respuestas, usados: readonly string[], conNombre: boolean): Partial<Borrador> {
  const t = TIPOS_DEL_ASISTENTE.find((x) => x.valor === r.tipo)!;
  return {
    tipo: r.tipo, divisa: r.divisa, color: t.color, icono: t.icono, saldo: r.saldo, nombre: r.nombre ?? (conNombre ? nombrePropuesto(r.tipo, usados) : ""),
    ...(r.tipo === TARJETA ? { corte: r.corte, pago: r.pago ?? 1, aviso: r.pago !== null && r.aviso !== null, diasAntes: avisoVigente(r) ?? 0 } : {}),
  };
}
