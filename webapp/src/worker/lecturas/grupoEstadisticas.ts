/**
 * Estadísticas, presupuesto y resumen de UN grupo (lote 20 de la auditoría del 16-dic-2026). Solo lectura: nada de aquí
 * escribe en la sincronización.
 *
 * Tres ports de la app, con sus mismos casos en `webapp/test/grupo-estadisticas.test.ts`:
 *
 * - `estadisticasDeGrupo`: `GroupStatsViewModel` (`GroupStatsViewModelTests`). Total, mi parte, «¿Quién puso más?»,
 *   categorías y tendencia mensual, por período y por divisa. Corre en el NAVEGADOR (el período depende del «hoy» de la
 *   persona), con los gastos del detalle y las tasas que manda el servidor.
 * - `presupuestoDeGrupo`: `GroupBudgetLogic.progress` (`GroupBudgetLogicTests`). Corre en el Worker.
 * - `resumenDeGrupo`: `GroupShareableSummaryLogic.build` (`GroupShareableSummaryLogicTests`). Corre en el Worker; el texto
 *   (`textoDelResumen`) y la imagen se arman en el navegador. Habla del grupo en tercera persona: ningún «Tú», «Yo» ni
 *   «Me deben», porque la imagen se manda al chat del grupo.
 *
 * Y `csvDeGrupos`, el CSV de grupos de la app (`GroupsExportBuilder`), con uno o con todos.
 *
 * En «Todas» las divisas, las categorías van convertidas a la divisa PRINCIPAL de la persona, como en la app (`destino`,
 * GRU-11). Una cuenta «solo Grupos» no la tiene: se usa la del grupo, el mismo respaldo de la app.
 */
import { consolidate, consolidatedDebts, rawDebts, round2, simplify, type Debt, type LatestConverter } from "../../../../shared-core/src/logic/groupBalances";

// ─── Comunes ───────────────────────────────────────────────────────────────────────────────────────────────────

/** Un id repetido cuenta una vez y se queda la PRIMERA copia, como `Dictionary(grouping:).values.compactMap(\.first)`. */
function unicos<T extends { id: string }>(filas: readonly T[]): T[] {
  const vistos = new Set<string>();
  const out: T[] = [];
  for (const f of filas) {
    if (vistos.has(f.id)) continue;
    vistos.add(f.id);
    out.push(f);
  }
  return out;
}

function agrupar<T>(lista: readonly T[], clave: (x: T) => string): Map<string, T[]> {
  const m = new Map<string, T[]>();
  for (const x of lista) {
    const k = clave(x);
    const l = m.get(k);
    if (l) l.push(x);
    else m.set(k, [x]);
  }
  return m;
}

/** La divisa principal del grupo primero y después alfabético (`orderedCurrencies`). */
export function ordenarDivisas(codigos: Iterable<string>, principal: string): string[] {
  return [...new Set(codigos)].sort((a, b) => (a === principal ? -1 : b === principal ? 1 : a < b ? -1 : a > b ? 1 : 0));
}

const finito = (v: number) => (Number.isFinite(v) ? v : 0);

// ─── Estadísticas (GroupStatsViewModel) ────────────────────────────────────────────────────────────────────────

export const PERIODOS_GRUPO = ["thisMonth", "last3Months", "last6Months", "thisYear", "allTime"] as const;
export type PeriodoGrupo = (typeof PERIODOS_GRUPO)[number];

/** «Todas» o una divisa. */
export type SeleccionDivisa = { todas: true } | { todas: false; divisa: string };

export interface GastoParaEstadisticas {
  id: string;
  importe: number;
  divisa: string;
  /** Día local `AAAA-MM-DD`. */
  dia: string | null;
  /** La clave de quien pagó. */
  pagadoPor: string;
  categoria: string | null;
  saldoInicial: boolean;
  /** La suma de MIS partes en el gasto; `null` si no tengo ninguna. */
  miParte: number | null;
}

/** El primer día del período (`GroupStatsPeriod.dateInterval`), `null` en «Todo». `hoy`: `AAAA-MM-DD`. */
export function desdeDelPeriodo(periodo: PeriodoGrupo, hoy: string): string | null {
  const [y = 1970, m = 1] = hoy.split("-").map(Number);
  const mes = (atras: number) => {
    const n = y * 12 + (m - 1) - atras;
    return `${Math.floor(n / 12)}-${String((n % 12) + 1).padStart(2, "0")}-01`;
  };
  switch (periodo) {
    case "thisMonth":
      return mes(0);
    case "last3Months":
      return mes(3);
    case "last6Months":
      return mes(6);
    case "thisYear":
      return `${y}-01-01`;
    case "allTime":
      return null;
  }
}

export interface QuienPuso {
  clave: string;
  total: number;
}
export interface CategoriaDeGrupo {
  /** `null`: sin categoría. */
  nombre: string | null;
  importe: number;
  porcentaje: number;
}
export interface MesDeGrupo {
  /** `AAAA-MM`. */
  mes: string;
  total: number;
}

export interface EstadisticasDeGrupo {
  /** Divisas con gastos de verdad (sin saldos iniciales), la del grupo primero. Con una o ninguna no hay selector. */
  divisas: string[];
  seleccion: SeleccionDivisa;
  /** Lo de UNA divisa; en «Todas», en cero (como la app, que no pinta esas secciones). */
  total: number;
  miParte: number;
  quienPuso: QuienPuso[];
  porMes: MesDeGrupo[];
  /** En «Todas», convertidas a `destino`. */
  categorias: CategoriaDeGrupo[];
  destino: string;
  /** Hubo conversión en las categorías (prefijo «≈»). */
  convertido: boolean;
  /** «Todas»: una página por divisa. */
  porDivisa: { divisa: string; quienPuso: QuienPuso[]; porMes: MesDeGrupo[] }[];
  /** Las tarjetas de arriba, en todas las divisas del período. */
  totales: { divisa: string; total: number }[];
  /** Vacío si no se sabe quién eres. */
  misPartes: { divisa: string; importe: number }[];
  /** Gastos de verdad en el período, en cualquier divisa. */
  hayGastos: boolean;
}

export function estadisticasDeGrupo(
  entrada: { gastos: readonly GastoParaEstadisticas[]; divisaGrupo: string; yo: string | null; destino?: string },
  opciones: { periodo: PeriodoGrupo; seleccion?: SeleccionDivisa | null; hoy: string; convertir: LatestConverter },
): EstadisticasDeGrupo {
  const principal = entrada.divisaGrupo;
  const destino = entrada.destino || principal;
  // Dedup en la única entrada: total, quién puso, categorías, tendencia y la lista de divisas salen de la misma lista.
  const reales = unicos(entrada.gastos).filter((g) => !g.saldoInicial);
  const divisas = ordenarDivisas(
    reales.map((g) => g.divisa),
    principal,
  );
  const seleccion = resolverSeleccion(opciones.seleccion ?? null, divisas, principal);

  const desde = desdeDelPeriodo(opciones.periodo, opciones.hoy);
  const periodo = desde === null ? reales : reales.filter((g) => g.dia !== null && g.dia >= desde && g.dia <= opciones.hoy);

  const quienPuso = (lista: readonly GastoParaEstadisticas[]): QuienPuso[] =>
    [...agrupar(lista, (g) => g.pagadoPor)].map(([clave, gs]) => ({ clave, total: gs.reduce((n, g) => n + g.importe, 0) })).sort((a, b) => b.total - a.total);
  const porMes = (lista: readonly GastoParaEstadisticas[]): MesDeGrupo[] =>
    [...agrupar(
      lista.filter((g) => g.dia),
      (g) => (g.dia ?? "").slice(0, 7),
    )]
      .map(([mes, gs]) => ({ mes, total: gs.reduce((n, g) => n + g.importe, 0) }))
      .sort((a, b) => (a.mes < b.mes ? -1 : 1));
  const categorias = (lista: readonly GastoParaEstadisticas[], a: string) => {
    const m = new Map<string | null, number>();
    let suma = 0;
    for (const g of lista) {
      const v = g.divisa === a ? g.importe : opciones.convertir(finito(g.importe), g.divisa, a);
      m.set(g.categoria, (m.get(g.categoria) ?? 0) + v);
      suma += v;
    }
    const base = Math.max(suma, 0.01);
    return {
      categorias: [...m].map(([nombre, importe]) => ({ nombre, importe, porcentaje: (importe / base) * 100 })).sort((x, y) => y.importe - x.importe),
      convertido: lista.some((g) => g.divisa !== a),
    };
  };

  const yo = entrada.yo;
  const porDiv = agrupar(periodo, (g) => g.divisa);
  const totales = ordenarDivisas(porDiv.keys(), principal).map((divisa) => ({ divisa, total: (porDiv.get(divisa) ?? []).reduce((n, g) => n + g.importe, 0) }));
  const misDiv = agrupar(
    yo === null ? [] : periodo.filter((g) => g.miParte !== null),
    (g) => g.divisa,
  );
  const misPartes = ordenarDivisas(misDiv.keys(), principal).map((divisa) => ({ divisa, importe: (misDiv.get(divisa) ?? []).reduce((n, g) => n + (g.miParte ?? 0), 0) }));
  const comunes = { divisas, seleccion, totales, misPartes, hayGastos: periodo.length > 0 };

  if (seleccion.todas) {
    const cat = categorias(periodo, destino);
    return {
      ...comunes,
      total: 0,
      miParte: 0,
      quienPuso: [],
      porMes: [],
      categorias: cat.categorias,
      destino,
      convertido: cat.convertido,
      porDivisa: ordenarDivisas(porDiv.keys(), principal).map((divisa) => ({ divisa, quienPuso: quienPuso(porDiv.get(divisa) ?? []), porMes: porMes(porDiv.get(divisa) ?? []) })),
    };
  }
  const una = periodo.filter((g) => g.divisa === seleccion.divisa);
  return {
    ...comunes,
    total: una.reduce((n, g) => n + g.importe, 0),
    miParte: yo === null ? 0 : una.reduce((n, g) => n + (g.miParte ?? 0), 0),
    quienPuso: quienPuso(una),
    porMes: porMes(una),
    // En una sola divisa todos comparten la de la selección: no se convierte nada.
    categorias: categorias(una, seleccion.divisa).categorias,
    destino: seleccion.divisa,
    convertido: false,
    porDivisa: [],
  };
}

/** Conserva la elegida si sigue valiendo; si no, «Todas» con varias divisas o la única (`resolvedSelection`). */
function resolverSeleccion(pedida: SeleccionDivisa | null, divisas: string[], principal: string): SeleccionDivisa {
  if (pedida?.todas && divisas.length > 1) return pedida;
  if (pedida && !pedida.todas && pedida.divisa && divisas.includes(pedida.divisa)) return pedida;
  return divisas.length > 1 ? { todas: true } : { todas: false, divisa: divisas[0] ?? principal };
}

/** Convierte con las tasas que manda el servidor: `tasas[X]` es lo que vale 1 X en la divisa del grupo. */
export function conversorDeTasas(tasas: Readonly<Record<string, number>>, divisaGrupo: string): LatestConverter {
  return (importe, de, a) => {
    if (de === a) return importe;
    const td = de === divisaGrupo ? 1 : tasas[de];
    const ta = a === divisaGrupo ? 1 : tasas[a];
    // Sin tasa, el importe tal cual: lo mismo que el conversor del servidor (`converterFor`).
    if (!td || !ta) return importe;
    return (importe * td) / ta;
  };
}

// ─── Presupuesto (GroupBudgetLogic) ────────────────────────────────────────────────────────────────────────────

export interface PresupuestoDeGrupo {
  limite: number;
  gastado: number;
  divisa: string;
  /** Hubo un gasto en otra divisa: el gastado va con «≈». */
  estimado: boolean;
  porcentaje: number;
  pasado: boolean;
  queda: number;
  exceso: number;
}

/** `null` sin tope, o con uno no finito o ≤ 0. Suma el total de cada gasto, sin saldos iniciales, convertido a la del grupo. */
export function presupuestoDeGrupo(
  limite: number | null,
  divisa: string,
  gastos: readonly { id: string; importe: number; divisa: string; saldoInicial: boolean }[],
  convertir: LatestConverter,
): PresupuestoDeGrupo | null {
  if (limite === null || !Number.isFinite(limite) || limite <= 0) return null;
  let gastado = 0;
  let estimado = false;
  for (const g of unicos(gastos).filter((x) => !x.saldoInicial)) {
    const v = finito(g.importe);
    if (g.divisa === divisa) gastado += v;
    else {
      gastado += finito(convertir(v, g.divisa, divisa));
      estimado = true;
    }
  }
  const seguro = Number.isFinite(gastado) ? round2(gastado) : 0;
  return {
    limite,
    gastado: seguro,
    divisa,
    estimado,
    porcentaje: (seguro / limite) * 100,
    // Medio céntimo de tolerancia: 915,69 + 53,48 + 30,83 no es pasarse de 1.000.
    pasado: seguro - limite > 0.005,
    queda: Math.max(limite - seguro, 0),
    exceso: Math.max(seguro - limite, 0),
  };
}

/** Los avisos de la app: 50, 75, 90 y 100 %. */
export const UMBRALES_PRESUPUESTO = [50, 75, 90, 100] as const;

/** Los umbrales cruzados y aún no avisados, de menor a mayor (`newlyCrossedThresholds`). El 100 se cruza al igualar. */
export function umbralesNuevos(porcentaje: number, avisados: readonly number[], umbrales: readonly number[] = UMBRALES_PRESUPUESTO): number[] {
  if (!Number.isFinite(porcentaje)) return [];
  const ya = new Set(avisados);
  return umbrales.filter((u) => porcentaje >= u && !ya.has(u)).sort((a, b) => a - b);
}

// ─── Resumen para compartir (GroupShareableSummaryLogic) ───────────────────────────────────────────────────────

export interface EntradaResumen {
  divisa: string;
  simplificar: boolean;
  /** El desempate de «Menos pagos» (`GroupSource.refDe`). */
  refDe?: (miembro: string) => string;
  /** «Una sola moneda» encendida. */
  unaSolaMoneda: boolean;
  gastos: readonly { id: string; importe: number; divisa: string; pagadoPor: string; saldoInicial: boolean; saldado: boolean }[];
  partes: readonly { id: string; gasto: string; miembro: string; importe: number }[];
  pagos: readonly { de: string; a: string; importe: number; divisa: string; confirmado: boolean }[];
  /** El nombre de un miembro; `null` si no está (lo pone la página: «Sin nombre»). */
  nombre: (clave: string) => string | null;
}

export interface FilaResumen {
  clave: string;
  nombre: string | null;
  pago: number;
  leTocaba: number;
}
export interface PagoResumen {
  de: string;
  a: string;
  deNombre: string | null;
  aNombre: string | null;
  importe: number;
}
export interface BloqueResumen {
  divisa: string;
  total: number;
  /** Sin un gasto real en esta divisa: no se pinta el total (un «0,00» encima de pagos reales se lee como error). */
  conGasto: boolean;
  miembros: FilaResumen[];
  pagos: PagoResumen[];
  /** `false`: las deudas de esta divisa se cuentan en la del grupo («una sola moneda»). */
  conPagos: boolean;
  /** Los pagos vienen de convertir otra divisa: van con «≈». */
  convertidos: boolean;
  /** Con pagos que contar y ninguno pendiente: «¡Todo saldado!». */
  saldado: boolean;
}
export interface ResumenDeGrupo {
  bloques: BloqueResumen[];
  vacio: boolean;
  todoSaldado: boolean;
}

/** Ordena textos como Swift (`<` sobre `String`), con `null` al final. */
const antes = (a: string | null, b: string | null) => (a === b ? 0 : a === null ? 1 : b === null ? -1 : a < b ? -1 : 1);

export function resumenDeGrupo(e: EntradaResumen, convertir: LatestConverter): ResumenDeGrupo {
  // Todo el historial, sin filtro de período. Dedup de gastos y de partes, cada uno por su id.
  const gastos = unicos(e.gastos);
  const reales = gastos.filter((g) => !g.saldoInicial);
  const partes = unicos(e.partes);

  // Las deudas, como las enseña Saldos: con la opción de simplificar del grupo.
  const crudas = rawDebts(
    gastos.map((g) => ({ id: g.id, amount: g.importe, currency: g.divisa, paidBy: g.pagadoPor, isSettled: g.saldado })),
    partes.map((p) => ({ expenseId: p.gasto, member: p.miembro, amount: p.importe })),
    e.pagos.map((p) => ({ from: p.de, to: p.a, amount: p.importe, currency: p.divisa, isConfirmed: p.confirmado })),
  );
  const base = e.simplificar ? simplify(crudas, e.refDe) : consolidate(crudas);
  // Con «una sola moneda», los pagos van a la del grupo: ahí se apuntan las liquidaciones.
  const consolida = e.unaSolaMoneda;
  const convertidos = consolida && base.some((d) => d.currency !== e.divisa);
  const deudas: Debt[] = convertidos ? consolidatedDebts(base, e.divisa, convertir) : base;

  const gastosPorDivisa = agrupar(reales, (g) => g.divisa);
  const deudasPorDivisa = agrupar(deudas, (d) => d.currency);
  const todas = new Set([...gastosPorDivisa.keys(), ...deudasPorDivisa.keys()]);
  // Consolidando, la del grupo es la única con pagos: tiene que tener bloque para poder decir «todo saldado».
  if (consolida && todas.size > 0) todas.add(e.divisa);
  const partesPorGasto = agrupar(partes, (p) => p.gasto);

  const bloques = ordenarDivisas(todas, e.divisa).map((divisa): BloqueResumen => {
    const lista = gastosPorDivisa.get(divisa) ?? [];
    const pago = new Map<string, number>();
    const toca = new Map<string, number>();
    for (const g of lista) {
      pago.set(g.pagadoPor, (pago.get(g.pagadoPor) ?? 0) + g.importe);
      for (const p of partesPorGasto.get(g.id) ?? []) toca.set(p.miembro, (toca.get(p.miembro) ?? 0) + p.importe);
    }
    const total = round2(lista.reduce((n, g) => n + g.importe, 0));
    const miembros = [...new Set([...pago.keys(), ...toca.keys()])]
      .map((clave) => ({ clave, nombre: e.nombre(clave), pago: round2(pago.get(clave) ?? 0), leTocaba: round2(toca.get(clave) ?? 0) }))
      .sort((a, b) => b.pago - a.pago || antes(a.nombre, b.nombre) || (a.clave < b.clave ? -1 : a.clave > b.clave ? 1 : 0));
    const conPagos = !consolida || divisa === e.divisa;
    const pagos = conPagos
      ? (deudasPorDivisa.get(divisa) ?? [])
          .map((d) => ({ de: d.from, a: d.to, deNombre: e.nombre(d.from), aNombre: e.nombre(d.to), importe: d.amount }))
          .sort((a, b) => b.importe - a.importe || antes(a.deNombre, b.deNombre) || (`${a.de}-${a.a}` < `${b.de}-${b.a}` ? -1 : 1))
      : [];
    return { divisa, total, conGasto: miembros.length > 0 || total !== 0, miembros, pagos, conPagos, convertidos, saldado: conPagos && pagos.length === 0 };
  });
  return { bloques, vacio: bloques.length === 0, todoSaldado: bloques.every((b) => !b.conPagos || b.pagos.length === 0) };
}

/** Lo que el texto del resumen necesita de la página: sus palabras y cómo escribe un importe. */
export interface TextosDelResumen {
  totalGastado: string;
  pago: string;
  leTocaba: string;
  paraQuedarAMano: string;
  todoSaldado: string;
  sinNombre: string;
  hechoCon: string;
  /** El nombre tal cual llega; la página traduce el de una cuenta borrada. */
  nombre: (n: string) => string;
  dinero: (importe: number, divisa: string, aproximado: boolean) => string;
}

/**
 * El resumen como texto, en el orden de la imagen y de lo que lee VoiceOver en la app (`accessibilitySummary`): nombre,
 * fecha, y por divisa el total, quién pagó qué y los pagos para quedar a mano. Los nombres van tal cual, sin «(Tú)».
 */
export function textoDelResumen(nombreGrupo: string, fecha: string, r: ResumenDeGrupo, t: TextosDelResumen): string {
  const n = (x: string | null) => (x === null ? t.sinNombre : t.nombre(x));
  const lineas: string[] = [nombreGrupo, fecha];
  for (const b of r.bloques) {
    lineas.push("");
    if (b.conGasto) lineas.push(`${t.totalGastado}: ${t.dinero(b.total, b.divisa, false)}`);
    for (const m of b.miembros) lineas.push(`${n(m.nombre)} — ${t.pago} ${t.dinero(m.pago, b.divisa, false)}, ${t.leTocaba} ${t.dinero(m.leTocaba, b.divisa, false)}`);
    if (!b.conPagos) continue;
    if (b.pagos.length === 0) lineas.push(t.todoSaldado);
    else {
      lineas.push(`${t.paraQuedarAMano}:`);
      for (const p of b.pagos) lineas.push(`${n(p.deNombre)} → ${n(p.aNombre)}: ${t.dinero(p.importe, b.divisa, b.convertidos)}`);
    }
  }
  lineas.push("", t.hechoCon);
  return lineas.join("\n");
}

// ─── Exportar a CSV (GroupsExportBuilder) ─────────────────────────────────────────────────────────────────────

export interface TextosDelCsv {
  cabeceras: readonly string[];
  gasto: string;
  pago: string;
  miBalance: string;
  nombre: (n: string) => string;
}

/** Del más antiguo al más reciente, como `GroupsExportBuilder` (GRU-44). */
export const antiguosPrimero = (a: { fecha: string | null; id: string }, b: { fecha: string | null; id: string }) =>
  (a.fecha ?? "") < (b.fecha ?? "") ? -1 : (a.fecha ?? "") > (b.fecha ?? "") ? 1 : a.id < b.id ? -1 : 1;

/** `TransactionsExportService.csvEscaped`. */
function celda(v: string): string {
  if (!v) return "";
  const x = v.replace(/"/g, '""');
  return /[",\n\r]/.test(v) ? `"${x}"` : x;
}
const dos = (v: number) => {
  const s = (Number.isFinite(v) ? v : 0).toFixed(2);
  return s === "-0.00" ? "0.00" : s;
};

/** Lo de un grupo para el CSV, ya ordenado. */
export interface GrupoDelCsv {
  grupo: string;
  gastos: readonly { dia: string | null; descripcion: string; pagadoPor: string; importe: number; miParte: number | null; divisa: string }[];
  pagos: readonly { dia: string | null; de: string; a: string; importe: number; divisa: string }[];
  miBalance: readonly { divisa: string; neto: number }[];
  esMiembro: boolean;
}

/**
 * Los gastos, los pagos y mi balance por divisa de cada grupo, uno detrás de otro y con una sola cabecera: las columnas, el orden y el
 * formato del CSV de grupos de la app (fechas `AAAA-MM-DD`, importes con punto y dos decimales). El BOM lo pone quien guarda el archivo.
 */
export function csvDeGrupos(grupos: readonly GrupoDelCsv[], t: TextosDelCsv): string {
  const fila = (v: string[]) => v.map(celda).join(",");
  const lineas = [fila([...t.cabeceras])];
  for (const { grupo, gastos, pagos, miBalance, esMiembro } of grupos) {
    for (const g of gastos) {
      lineas.push(fila([grupo, t.gasto, g.dia ?? "", g.descripcion, "", "", t.nombre(g.pagadoPor), dos(g.importe), esMiembro ? dos(g.miParte ?? 0) : "", g.divisa]));
    }
    for (const p of pagos) lineas.push(fila([grupo, t.pago, p.dia ?? "", "", t.nombre(p.de), t.nombre(p.a), "", dos(p.importe), "", p.divisa]));
    if (esMiembro) {
      for (const b of [...miBalance].sort((x, y) => (x.divisa < y.divisa ? -1 : 1))) lineas.push(fila([grupo, t.miBalance, "", "", "", "", "", dos(b.neto), "", b.divisa]));
    }
  }
  return lineas.join("\n");
}
