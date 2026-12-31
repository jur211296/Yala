/**
 * La moneda del presupuesto en el formulario y en el asistente, con las reglas de la app (`MonedaDelPresupuesto`): cuál se propone según
 * las cuentas, y el límite convertido al cambio de hoy cada vez que cambia.
 */
import { useRef, useState } from "react";
import { getJson } from "../api";
import { todayKey } from "../format";
import { numeroDe } from "../formulario";

/**
 * La moneda al cambiar de cuentas: la elegida a mano se queda; sin elegirla, la de la cuenta si es una sola, y si no la propuesta (la
 * principal de la persona).
 */
export const divisaConCuentas = (b: { actual: string; elegida: boolean; propuesta: string; deLasCuentas: readonly (string | null | undefined)[] }): string =>
  b.elegida ? b.actual : ((b.deLasCuentas.length === 1 ? b.deLasCuentas[0] : null) ?? b.propuesta);

/** El límite en otra moneda. `tasa`: lo que vale una unidad de la suya en la nueva. */
export const limiteConvertido = (monto: number, tasa: number): string => String(Math.max(0.01, Math.round(monto * tasa * 100) / 100));

export interface LimiteEscrito {
  texto: string;
  divisa: string;
}

/** El límite escrito, en `nueva`. Vacío o a medias no hay nada que convertir. Sin tasa falla: 500 soles no pueden pasar a ser 500 dólares. */
export async function limiteEn(nueva: string, escrito: LimiteEscrito, tasaDe: (de: string, a: string) => Promise<number | null>): Promise<string> {
  const monto = numeroDe(escrito.texto);
  if (monto === null || monto <= 0 || nueva === escrito.divisa) return escrito.texto;
  const tasa = await tasaDe(escrito.divisa, nueva);
  if (!tasa || tasa <= 0) throw new Error("sin tasa");
  return limiteConvertido(monto, tasa);
}

/** La tasa de hoy, la misma con la que se guarda un registro de hoy. */
const tasaDeHoy = async (de: string, a: string): Promise<number | null> => (await getJson<{ tasa: number | null }>(`/api/tasa?${new URLSearchParams({ de, a, dia: todayKey() }).toString()}`)).tasa;

/**
 * Siempre se convierte desde lo que se escribió (o se cargó), no desde lo ya convertido: ida y vuelta por tres monedas da el mismo
 * número. `escribio` se llama al teclear otro límite. `convertir` da `null` si mientras tanto se pidió otra moneda.
 */
export function useLimiteEnMoneda() {
  const escrito = useRef<LimiteEscrito | null>(null);
  const turno = useRef(0);
  const [convirtiendo, setConvirtiendo] = useState(false);
  return {
    convirtiendo,
    escribio: () => {
      escrito.current = null;
    },
    convertir: async (texto: string, de: string, a: string): Promise<string | null> => {
      const mio = (turno.current += 1);
      escrito.current ??= { texto, divisa: de };
      setConvirtiendo(true);
      try {
        const limite = await limiteEn(a, escrito.current, tasaDeHoy);
        return mio === turno.current ? limite : null;
      } finally {
        if (mio === turno.current) setConvirtiendo(false);
      }
    },
  };
}
