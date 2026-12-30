/**
 * Lo que lleva la hoja de una cuenta y cómo pasa a lo que se manda, sin pantalla, para probarlo. Lo usan `CuentaDetalle.tsx` y «Nueva
 * cuenta» paso a paso (`tarjeta/pasosDeCuenta.ts`).
 */
import { lang, locale } from "../i18n";
import { conTexto } from "../i18n/areas/flujo-linea";
import { tTarjetas as tj } from "../i18n/areas/tarjetas";
import { leerSaldo } from "./alta";
import type { DatosCuenta, DatosTarjeta } from "./api";
import { leerDeuda, leerLimite, proximoAviso } from "./cuentaLogica";

export const AVISOS = [0, 1, 3, 5] as const;

/** Lo que el formulario lleva: lo de la cuenta tal cual, en texto donde se escribe. */
export interface Borrador {
  nombre: string;
  tipo: string;
  divisa: string;
  color: string;
  icono: string;
  excluida: boolean;
  corte: number | null;
  pago: number;
  aviso: boolean;
  diasAntes: (typeof AVISOS)[number];
  limite: string;
  /** El número de la cuenta, libre. */
  numero: string;
  /** Solo al crear: el saldo inicial, tal como se escribe. */
  saldo: string;
}

/** Del formulario a lo que se manda: al editar, solo lo que cambió respecto a lo que se leyó. */
export function datosDeCuenta(b: Borrador, antes: Borrador | null, esLinea: boolean): DatosCuenta | "limite" | "saldo" | "monto" {
  // Fuera de una tarjeta el límite no se ve ni se manda: lo que quedara escrito no frena el guardado.
  const limite = b.tipo === "Tarjeta de crédito" && !esLinea ? leerLimite(b.limite) : null;
  if (limite === "malo") return "monto";
  if (limite === 0) return "limite";
  const todo: DatosCuenta = { nombre: b.nombre.trim(), tipo: b.tipo, color: b.color, icono: b.icono, excluida: b.excluida };
  const numero = b.numero.trim();
  // Sin día de corte no hay «días antes»: se avisa el mismo día del pago.
  const diasAntes = b.corte === null ? 0 : b.diasAntes;
  if (!antes) {
    todo.divisa = b.divisa;
    if (numero) todo.numero = numero;
    // El saldo inicial, solo al crear (YAL-596).
    // En una tarjeta se pregunta cuánto se debe y se guarda en negativo.
    const saldo = b.tipo === "Tarjeta de crédito" ? leerDeuda(b.saldo) : leerSaldo(b.saldo);
    if (saldo === null) return "saldo";
    if (saldo !== 0) {
      todo.saldo = saldo;
      todo.idioma = lang();
    }
  }
  if (b.tipo === "Tarjeta de crédito" && !esLinea) todo.tarjeta = { corte: b.corte, pago: b.pago, aviso: b.aviso, dias_antes: diasAntes, limite };
  if (!antes) return todo;
  const out: DatosCuenta = {};
  if (todo.nombre !== antes.nombre) out.nombre = todo.nombre;
  if (b.tipo !== antes.tipo) out.tipo = b.tipo;
  if (b.color !== antes.color) out.color = b.color;
  if (b.icono !== antes.icono) out.icono = b.icono;
  if (b.excluida !== antes.excluida) out.excluida = b.excluida;
  if (numero !== antes.numero.trim()) out.numero = numero;
  if (todo.tarjeta) {
    const t: DatosTarjeta = {};
    const limiteAntes = leerLimite(antes.limite);
    if (b.corte !== antes.corte || b.tipo !== antes.tipo) t.corte = b.corte;
    if (b.pago !== antes.pago || b.tipo !== antes.tipo) t.pago = b.pago;
    if (b.aviso !== antes.aviso) t.aviso = b.aviso;
    if (diasAntes !== antes.diasAntes) t.dias_antes = diasAntes;
    if (limite !== limiteAntes) t.limite = limite;
    if (Object.keys(t).length > 0) out.tarjeta = t;
  }
  return out;
}

/** «Lo que gastes hasta el 10 lo pagas el 25 del mismo mes» (`AccountFormView.cycleFooter`). */
export const textoDelCiclo = (corte: number | null, pago: number): string => (corte === null ? tj.form.sinCorteNota : conTexto(pago > corte ? tj.form.cicloMismo : tj.form.cicloSiguiente, corte, pago));

const conSemanaYMes = new Intl.DateTimeFormat(locale(), { weekday: "long", day: "numeric", month: "long" });

/** «Te avisamos el lunes 2 de noviembre con lo que tienes que pagar»; sin día de corte, el mismo día y sin el importe. */
export function textoDelAviso(corte: number | null, pago: number, diasAntes: number, hoy: string): string | null {
  if (corte === null) return tj.form.avisoSinCorte;
  const dia = proximoAviso(corte, pago, diasAntes, hoy);
  return dia && conTexto(tj.form.teAvisamos, conSemanaYMes.format(new Date(Number(dia.slice(0, 4)), Number(dia.slice(5, 7)) - 1, Number(dia.slice(8, 10)))));
}
