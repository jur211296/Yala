/**
 * Lo que deciden las tarjetas de Estadísticas antes de dibujar, sin JSX para probarlo: la rejilla de una gráfica que no
 * siempre parte de cero, el calendario de «Día a día» y las columnas de «A dónde va tu dinero».
 */
import { escala } from "../panel/gasto";
import type { Estadisticas, Trozo } from "./tipos";

// ─── La rejilla ────────────────────────────────────────────────────────────────────────────────────────────────

/** Desde qué parte del máximo se deja de partir de cero: por encima, la línea saldría plana arriba del todo. */
const PLANA = 0.6;

/** Las líneas de la rejilla entre dos valores: desde cero, salvo que haya negativos o que todo quede muy arriba. */
export function escalaEntre(minimo: number, maximo: number): number[] {
  if (minimo >= 0 && minimo <= maximo * PLANA) return escala(maximo);
  const [a, b] = [Math.min(minimo, maximo), Math.max(minimo, maximo)];
  const tramo = b - a || Math.abs(b) || 1;
  const base = 10 ** Math.floor(Math.log10(tramo / 4));
  const paso = [1, 2, 2.5, 5, 10].map((k) => k * base).find((p) => tramo / p <= 4)!;
  const [de, hasta] = [Math.floor(a / paso + 1e-9), Math.max(Math.ceil(b / paso - 1e-9), Math.floor(a / paso + 1e-9) + 1)];
  return Array.from({ length: hasta - de + 1 }, (_, i) => (de + i) * paso);
}

// ─── El calendario ─────────────────────────────────────────────────────────────────────────────────────────────

export interface Celda {
  dia: string;
  gasto: number;
  /** De 0 (sin gastos) a 4. */
  nivel: 0 | 1 | 2 | 3 | 4;
  /** Todavía no llega: se ve apagado. */
  futuro: boolean;
}

const mas = (dia: string, n: number) => new Date(Date.UTC(Number(dia.slice(0, 4)), Number(dia.slice(5, 7)) - 1, Number(dia.slice(8, 10)) + n)).toISOString().slice(0, 10);
/** 1 = domingo, como `Calendar`. */
export const semanaDe = (dia: string): number => new Date(`${dia}T00:00:00Z`).getUTCDay() + 1;

/**
 * Los días del período con lo gastado en cada uno. `huecos`: las casillas vacías hasta el primero. Un mes en curso enseña
 * también los días que faltan. El nivel es el puesto del día entre los que tienen gasto (en cuartos), no su importe: con un
 * alquiler de por medio, por importe todos los demás días saldrían iguales.
 */
export function calendarioDeGasto(tramos: readonly { desde: string; gastos: number }[], { hoy, primerDia }: { hoy: string; primerDia: number }, mesEntero: boolean): { huecos: number; celdas: Celda[] } {
  if (tramos.length === 0) return { huecos: 0, celdas: [] };
  const orden = tramos.map((x) => x.gastos).filter((v) => v > 0).sort((a, b) => a - b);
  const nivel = (v: number): Celda["nivel"] => {
    if (v <= 0) return 0;
    const hasta = orden.filter((x) => x <= v).length;
    return Math.ceil((hasta / orden.length) * 4) as Celda["nivel"];
  };
  const celdas: Celda[] = tramos.map((x) => ({ dia: x.desde, gasto: x.gastos, nivel: nivel(x.gastos), futuro: x.desde > hoy }));
  const ultimo = celdas.at(-1)!.dia;
  if (mesEntero) for (let d = mas(ultimo, 1); d.slice(0, 7) === ultimo.slice(0, 7); d = mas(d, 1)) celdas.push({ dia: d, gasto: 0, nivel: 0, futuro: true });
  return { huecos: (semanaDe(celdas[0]!.dia) - primerDia + 7) % 7, celdas };
}

// ─── El recorrido del dinero ───────────────────────────────────────────────────────────────────────────────────

export type TipoPunta = "trozo" | "otros" | "planificados" | "queda" | "fondos";

/** Lo planificado que todavía falta pagar en el período, de los nodos de `/api/estadisticas/flujo`. */
export function pendienteDe(nodos: readonly { tipo: string; importe: number }[]): number {
  return nodos.filter((n) => n.tipo === "recurrentes" || n.tipo === "suscripciones").reduce((s, n) => s + n.importe, 0);
}

export interface Punta {
  id: string;
  tipo: TipoPunta;
  trozo: Trozo | null;
  importe: number;
}

export interface Recorrido {
  /** De dónde viene: los ingresos por subcategoría y, si no alcanzan, «Otros fondos». Vacío en «Solo gastos» o sin ingresos. */
  origen: Punta[];
  destino: Punta[];
  entro: number;
  /** Lo que mide el nodo del centro: lo mayor entre lo que entró y lo que salió. */
  total: number;
}

/** Cuántas salen con su nombre; el resto va junto en «Otros». */
const MAXIMO = { origen: 5, destino: 11 };

function juntar(lista: readonly Trozo[], maximo: number): Punta[] {
  // Lo devuelto de más no es un recorrido: no se dibuja.
  const con = lista.filter((x) => x.importe > 0).sort((a, b) => b.importe - a.importe);
  const visibles = con.length > maximo ? con.slice(0, maximo - 1) : con;
  const resto = con.slice(visibles.length).reduce((s, x) => s + x.importe, 0);
  return [
    ...visibles.map((x): Punta => ({ id: `${x.categoria_id}|${x.id}`, tipo: "trozo", trozo: x, importe: x.importe })),
    ...(resto > 0 ? [{ id: "otros", tipo: "otros" as const, trozo: null, importe: resto }] : []),
  ];
}

const suma = (l: readonly Punta[]) => l.reduce((s, x) => s + x.importe, 0);

export function recorrido(d: Pick<Estadisticas, "distribucion" | "distribucion_ingreso">, { soloGastos, subcategorias, pendiente = 0 }: { soloGastos: boolean; subcategorias: boolean; pendiente?: number }): Recorrido {
  const origen = soloGastos ? [] : juntar(d.distribucion_ingreso.subcategorias, MAXIMO.origen);
  const destino = juntar(subcategorias ? d.distribucion.subcategorias : d.distribucion.categorias, MAXIMO.destino);
  // Lo que falta pagar también sale de lo que entró: va antes de lo que queda. Sin nada en el período no hay recorrido.
  if (pendiente >= 0.01 && origen.length + destino.length > 0) destino.push({ id: "planificados", tipo: "planificados", trozo: null, importe: pendiente });
  const [entro, salio] = [suma(origen), suma(destino)];
  if (entro > 0) {
    // Céntimos de redondeo no son dinero que quede ni que falte.
    if (entro - salio >= 0.01) destino.push({ id: "queda", tipo: "queda", trozo: null, importe: entro - salio });
    else if (salio - entro >= 0.01) origen.push({ id: "fondos", tipo: "fondos", trozo: null, importe: salio - entro });
  }
  return { origen, destino, entro, total: Math.max(entro, salio) };
}

export interface Caja {
  y: number;
  alto: number;
}

/** Lo que miden las cintas, y el sitio de cada nombre aunque su cinta sea un hilo. */
const [CINTAS, NOMBRE, AIRE, ENTRE_ORIGENES] = [330, 24, 6, 28];

/** Dónde va cada punta. Los nombres no se pisan: cada uno tiene al menos su renglón. */
export function colocar(r: Recorrido): { alto: number; centro: Caja; origen: Caja[]; destino: Caja[] } {
  const k = r.total > 0 ? CINTAS / r.total : 0;
  const apila = (l: readonly Punta[], minimo: number, aire: number): { cajas: Caja[]; alto: number } => {
    let y = 0;
    const cajas = l.map((x) => {
      const alto = Math.max(2, x.importe * k);
      const sitio = Math.max(alto, minimo);
      const caja = { y: y + (sitio - alto) / 2, alto };
      y += sitio + aire;
      return caja;
    });
    return { cajas, alto: Math.max(0, y - aire) };
  };
  const der = apila(r.destino, NOMBRE, AIRE);
  // A la izquierda el nombre y el monto van en dos renglones.
  const izq = apila(r.origen, NOMBRE * 1.6, ENTRE_ORIGENES / 2);
  const deCentro = r.total * k;
  // Encima del centro va su rótulo, en dos renglones.
  const cabeza = r.origen.length > 0 ? 44 : 0;
  const dentro = Math.max(der.alto, izq.alto, deCentro + cabeza * 2);
  const baja = (cajas: Caja[], alto: number) => cajas.map((c) => ({ ...c, y: c.y + 4 + (dentro - alto) / 2 }));
  return { alto: dentro + 8, centro: { y: 4 + (dentro - deCentro) / 2, alto: deCentro }, origen: baja(izq.cajas, izq.alto), destino: baja(der.cajas, der.alto) };
}

// ─── «Ver proyectado» ──────────────────────────────────────────────────────────────────────────────────────────

type Dias = { desde: string; hasta: string };

export interface Prolongacion {
  /** La línea de ahora, hasta hoy: lo fechado por delante pasa a la punteada. */
  ahora: (number | null)[];
  /** Un valor por tramo, desde el de hoy; `null` antes. */
  puntos: (number | null)[];
  /** Los tramos de la curva y los que añade la proyección. */
  tramos: Dias[];
  /** En qué cierra el último día proyectado. */
  cierre: number;
}

/**
 * La línea punteada (`ProjectedFlowCalculator.accumulate` y `bucketed`): sigue desde donde está hoy la de ahora, sumando lo de cada
 * día. Con la curva por meses, un punto por mes con lo que habrá al cerrarlo; el de hoy conserva su valor.
 */
export function prolongar({ agrupacion, tramos }: { agrupacion: "dia" | "mes"; tramos: readonly Dias[] }, ahora: readonly (number | null)[], ancla: number | null, dias: readonly string[], mas: readonly number[], hoy: string): Prolongacion | null {
  const i = tramos.findIndex((t) => t.desde <= hoy && hoy <= t.hasta);
  if (i < 0 || dias.length === 0) return null;
  const base = ancla ?? ahora[i] ?? 0;
  const deHoy = tramos.slice(0, i + 1).map(({ desde, hasta }) => ({ desde, hasta }));
  const nuevos = new Map<string, { t: Dias; valor: number }>();
  dias.forEach((dia, k) => {
    const clave = agrupacion === "dia" ? dia : dia.slice(0, 7);
    if (agrupacion === "mes" && clave === hoy.slice(0, 7)) return;
    const desde = nuevos.get(clave)?.t.desde ?? dia;
    nuevos.set(clave, { t: { desde, hasta: dia }, valor: base + mas[k]! });
  });
  const lista = [...nuevos.values()];
  return {
    ahora: ahora.slice(0, i + 1),
    puntos: [...Array.from({ length: i }, () => null), base, ...lista.map((x) => x.valor)],
    tramos: [...deHoy, ...lista.map((x) => x.t)],
    cierre: base + mas[mas.length - 1]!,
  };
}
