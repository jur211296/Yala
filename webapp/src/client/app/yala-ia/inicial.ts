/** De lo que la persona dijo en el chat (`Dicho`) a lo que cada formulario trae escrito (YAL-861, BAN-41). Todo puro. */
import type { BorradorP } from "../PresupuestoDetalle";
import { diasPara, type BorradorPago } from "../PagoDetalle";
import type { Borrador } from "../cuentaBorrador";
import type { InicialFavorito } from "../Favoritos";
import type { GastoInicial } from "../Grupos";
import type { Dicho } from "./intencion";

const texto = (n: number | undefined): string => (n === undefined ? "" : Number.isInteger(n) ? String(n) : n.toFixed(2));

export function presupuestoInicial(d: Dicho): Partial<BorradorP> {
  return {
    ...(d.nombre ? { nombre: d.nombre } : {}),
    ...(d.monto !== undefined ? { limite: texto(d.monto) } : {}),
    ...(d.divisa ? { divisa: d.divisa } : {}),
    ...(d.periodo ? { periodo: d.periodo } : {}),
    ...(d.subcategorias ? { subcategorias: d.subcategorias } : {}),
  };
}

/** La próxima fecha, de hoy en adelante, que cae en ese día del mes. Un mes corto usa su último día. */
export function proximoDia(hoy: string, dia: number): string {
  const [a, m, d] = hoy.split("-").map(Number) as [number, number, number];
  const enMes = (anio: number, mes: number) => {
    const fin = new Date(Date.UTC(anio, mes, 0)).getUTCDate();
    return new Date(Date.UTC(anio, mes - 1, Math.min(dia, fin))).toISOString().slice(0, 10);
  };
  const este = enMes(a, m);
  return d <= Number(este.slice(8)) ? este : m === 12 ? enMes(a + 1, 1) : enMes(a, m + 1);
}

export function pagoInicial(d: Dicho, hoy: string): Partial<BorradorPago> {
  const fecha = d.dia ? proximoDia(hoy, d.dia) : hoy;
  return {
    ...(d.nombre ? { nombre: d.nombre } : {}),
    ...(d.monto !== undefined ? { monto: texto(d.monto) } : {}),
    ...(d.divisa ? { divisa: d.divisa } : {}),
    ...(d.subcategorias?.[0] ? { subcategoria: d.subcategorias[0] } : {}),
    ...(d.frecuencia === "once" ? { recurrente: false } : d.frecuencia ? { frecuencia: d.frecuencia, cada: d.cada ?? 1 } : {}),
    ...(d.dia ? { fecha, ...diasPara(fecha), dia_del_mes: d.dia, dias_elegidos: true } : {}),
  };
}

export function cuentaInicial(d: Dicho): Partial<Borrador> {
  return {
    ...(d.nombre ? { nombre: d.nombre } : {}),
    ...(d.tipoDeCuenta ? { tipo: d.tipoDeCuenta } : {}),
    ...(d.divisa ? { divisa: d.divisa } : {}),
    ...(d.monto !== undefined ? { saldo: texto(d.monto) } : {}),
  };
}

export function favoritoInicial(d: Dicho): InicialFavorito {
  return {
    ...(d.nombre ? { nombre: d.nombre } : {}),
    ...(d.tipoDeFavorito ? { tipo: d.tipoDeFavorito } : {}),
    ...(d.monto !== undefined ? { importe: d.monto } : {}),
    ...(d.subcategorias?.[0] ? { subcategoria: d.subcategorias[0] } : {}),
  };
}

export function gastoInicial(d: Dicho, hoy: string): GastoInicial {
  return { importe: texto(d.monto), divisa: d.divisa ?? null, descripcion: d.nombre ?? "", fecha: hoy };
}
