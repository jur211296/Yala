/**
 * Las compras en cuotas del conciliador (YAL-868, CTA-03): la compra completa detrás de una cuota que Yala no tiene, el gasto que ya
 * está en Yala y puede pasar a cuotas, y el interés que el banco lista en otra fila. Lógica pura, port de `ConciliadorMotor` y
 * `ConciliadorTarjeta` (YAL-715, YAL-748 y YAL-767 en la app), con los mismos criterios. El orden de las pasadas vive en
 * `conciliadorMotor.ts`; aquí, las piezas.
 *
 * Los registros de interés de cada cuota los apunta el iPhone al bajar la compra (`InteresCuotasService`): aquí se reconocen los que
 * ya están y se cuenta con los que vendrán, para que el saldo que se enseña sea el que va a quedar.
 */
import { addDays, addMonths, type Day } from "../../../../shared-core/src/logic/dates";
import { centimos, meses, numeroDeCuota as cuotaDelPago, plan, sumarMeses, teaDesdeCuota } from "../../worker/lecturas/cuotasCalculo";
import { casaConFila, DIAS_LIQUIDACION, marcaDeCuota, marcaDeFila, mismoMonto, nombresCasan, TOLERANCIA_MONTO, type FilaBanco, type MarcaDeCuota, type Periodo, type RegistroYala, type Resultado } from "./conciliadorMotor";

/** La TEA más alta con la que una cuota más cara que la de Yala se explica por el interés. */
export const TEA_CREIBLE = 1.5;
/** Una tasa de más de 1000 % no es de una tarjeta: es un monto mal leído. No se propone ni se guarda. */
const TEA_TOPE = 10;

/** Lo que el banco dice de una cuota en su tabla aparte. Lo que la tabla no trae, falta. */
export interface CuotaDelBanco {
  /** La cuota `numero` de `de`, o los dos `null` si la tabla no lo dice o no tiene sentido. */
  numero: number | null;
  de: number | null;
  fechaCompra?: Day | null;
  /** La compra entera. */
  montoOriginal?: number | null;
  capital?: number | null;
  interes?: number | null;
  /** Lo que se cobra este mes: capital más interés. */
  delMes: number;
}

/** Por qué conviene registrar solo la cuota: la compra completa contaría algo dos veces. */
export type AvisoDeCompra = { tipo: "sueltas"; cuantas: number } | { tipo: "antes_del_saldo" } | { tipo: "parecido" };

/** La compra en cuotas completa detrás de una cuota. */
export interface CompraPropuesta {
  /** El total, positivo. */
  monto: number;
  /** El banco no dice el total: sale de la cuota. */
  montoAproximado: boolean;
  fecha: Day;
  fechaAproximada: boolean;
  numero: number;
  cuotas: number;
  /** Fracción; 0 sin intereses. */
  tea: number;
  primerPago: Day;
  cuotaDelMes: number;
  interesDelMes: number | null;
  aviso?: AvisoDeCompra;
}

/** Una compra que Yala tiene como un solo gasto y el banco cobra en cuotas. */
export interface Convertible {
  banco: FilaBanco;
  yala: RegistroYala;
  compra: CompraPropuesta;
  /** El banco dice el total y es el de Yala. Si no, sale de la cuota y se pregunta. */
  segura: boolean;
  /** El gasto ya cuenta en el saldo del banco: es de antes del período, o el banco también lo listó entero. */
  yaContada: boolean;
}

/** Lo que hace falta saber de antes del período. Sin `propone`, no se propone nada. */
export interface ContextoDeCuotas {
  /** Los gastos de antes del período que no son compras en cuotas. */
  historial: readonly RegistroYala[];
  /** El primer día con registros de la cuenta. */
  cuentaDesde: Day | null;
  /** El último saldo inicial o ajuste hasta el final del período: puede incluir lo comprado antes. */
  ultimoAjuste: Day | null;
  propone: boolean;
}

export const SIN_CONTEXTO: ContextoDeCuotas = { historial: [], cuentaDesde: null, ultimoAjuste: null, propone: false };

const enDias = (d: Day) => Date.UTC(Number(d.slice(0, 4)), Number(d.slice(5, 7)) - 1, Number(d.slice(8, 10))) / 86_400_000;
const diasEntre = (a: Day, b: Day) => Math.round(enDias(b) - enDias(a));
const redondear = (v: number) => Math.round(v * 10_000) / 10_000;
const cmp = (a: string, b: string) => (a < b ? -1 : a > b ? 1 : 0);
const porFecha = (x: FilaBanco, y: FilaBanco) => cmp(x.dia, y.dia) || x.id - y.id;

// ─── Intereses ─────────────────────────────────────────────────────────────────────────────────────────────────

/** Si el banco dice que esa fila es un interés. Sin eso no se quita nada: un café del mismo monto no lo es. */
export function esFilaDeIntereses(b: FilaBanco): boolean {
  const t = `${b.crudo} ${b.nombre}`.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();
  return ["interes", "interet", "juros", "financ", "zins", "rente", "odsetk", "利息", "手数料"].some((x) => t.includes(x));
}

/** El interés que la tabla dice de una cuota que entró solo por su capital; `null` si la fila ya lo trae. */
export function interesFueraDeLaFila(b: FilaBanco): number | null {
  const c = b.cuota;
  if (!c?.interes || !c.capital || !mismoMonto(-b.monto, c.capital) || mismoMonto(-b.monto, c.delMes)) return null;
  return c.interes;
}

/** Si la fila es solo el capital de la cuota `numero` de esta compra: su interés es otra fila del banco. */
export function esSoloCapital(b: FilaBanco, compra: RegistroYala, numero: number | null): boolean {
  if (interesFueraDeLaFila(b) !== null) return true;
  const t = compra.cuotas;
  return !!t && !!plan(t.monto, t.tea, t.cuotas)?.filas.some((f) => f.numero === numero && f.interes > 0 && mismoMonto(-b.monto, f.capital));
}

// ─── La cuota de una compra que ya está en cuotas ──────────────────────────────────────────────────────────────

/**
 * La cuota que dice el banco cuando el monto no es el del plan de Yala porque cobra un interés que Yala no sabe o calcula distinto.
 * Exige el número escrito, las mismas cuotas y, o bien el mismo monto original, o bien un nombre parecido y una tasa creíble.
 */
export function numeroConInteres(b: FilaBanco, compra: RegistroYala, marca: MarcaDeCuota): number | undefined {
  const t = compra.cuotas;
  if (b.monto >= 0 || !t || marca.numero === null || marca.de !== t.cuotas) return undefined;
  const parecido = casaConFila(compra.nombre, b);
  const original = b.cuota?.montoOriginal;
  if (original) {
    // El banco redondea o suma un cargo: con el mismo nombre, hasta medio punto o 1 de diferencia es la misma compra.
    const margen = parecido ? Math.max(1, t.monto * 0.005) : TOLERANCIA_MONTO;
    return Math.abs(original - t.monto) <= margen + 1e-9 ? marca.numero : undefined;
  }
  return parecido && teaCreible(t.monto, b.cuota?.delMes ?? -b.monto, t.cuotas) !== null ? marca.numero : undefined;
}

/** La tasa que explica la cuota (0 sin intereses), o `null` si ninguna creíble lo hace. */
function teaCreible(monto: number, cuota: number, cuotas: number): number | null {
  const d = teaDesdeCuota(monto, cuota, cuotas);
  if (d.tipo === "sin_intereses") return 0;
  return d.tipo === "tea" && d.tea <= TEA_CREIBLE ? d.tea : null;
}

// ─── La compra que se propone ──────────────────────────────────────────────────────────────────────────────────

/**
 * Reconstruye la compra de una fila «cuota k de n». Con el total del banco, la TEA sale de su cuota. Sin él: del capital y el interés
 * si los dice (la cuota francesa los fija), o de multiplicar la cuota por `n`. `null` si no se sabe k o n, o si es una sola cuota.
 */
export function propuestaDe(b: FilaBanco, pago: Day | null, fin: Day): CompraPropuesta | null {
  // «INTERES CUOTA 03/12» es el interés de otra fila, no una compra.
  if (b.monto >= 0 || (!b.cuota && esFilaDeIntereses(b))) return null;
  const marca = marcaDeFila(b);
  const k = marca?.numero ?? null;
  const n = marca?.de ?? null;
  if (k === null || n === null || n < 2) return null;
  const banco = b.cuota;
  const cuota = banco?.delMes ?? -b.monto;
  let monto = cuota * n;
  let tea = 0;
  if (banco?.montoOriginal) {
    monto = banco.montoOriginal;
    const d = teaDesdeCuota(monto, cuota, n);
    if (d.tipo === "tea") tea = d.tea;
  } else if (banco?.capital && banco.interes) {
    // En la cuota francesa, capital(k) = cuota / (1 + i)^(n − k + 1).
    const total = banco.capital + banco.interes;
    const i = Math.pow(total / banco.capital, 1 / (n - k + 1)) - 1;
    monto = (total * (1 - Math.pow(1 + i, -n))) / i;
    tea = Math.pow(1 + i, 12) - 1;
  }
  if (!Number.isFinite(monto) || !(tea <= TEA_TOPE) || monto <= 0) return null;
  const antes = (d: Day) => sumarMeses(d, 1 - k);
  const fecha = banco?.fechaCompra ?? antes(b.dia);
  return {
    monto: centimos(monto) / 100,
    montoAproximado: !banco?.montoOriginal,
    fecha: fecha < fin ? fecha : fin,
    fechaAproximada: !banco?.fechaCompra,
    numero: k,
    cuotas: n,
    tea,
    primerPago: antes(pago ?? b.dia),
    cuotaDelMes: cuota,
    interesDelMes: banco?.interes ?? null,
  };
}

/** Con el total y la fecha que escribe la persona; la tasa, la que da la cuota del banco con ese total. */
export function corregirCompra(c: CompraPropuesta, monto: number, fecha: Day): CompraPropuesta {
  const nueva: CompraPropuesta = { ...c, fecha, fechaAproximada: false };
  if (monto === c.monto) return nueva;
  const d = teaDesdeCuota(monto, c.cuotaDelMes, c.cuotas);
  return { ...nueva, monto, montoAproximado: false, tea: d.tipo === "tea" && d.tea <= TEA_TOPE ? d.tea : 0 };
}

/** El interés de las cuotas que ya se cobraron, positivo. */
export const interesCobrado = (c: CompraPropuesta): number => (plan(c.monto, c.tea, c.cuotas)?.filas ?? []).slice(0, c.numero).reduce((s, f) => s + centimos(f.interes), 0) / 100;

/** Lo que Yala tendrá al final del período: la compra entera y el interés de las cuotas ya cobradas. Negativo. */
export const montoEnYala = (c: CompraPropuesta): number => -redondear(c.monto + interesCobrado(c));

// ─── El gasto que ya está en Yala ──────────────────────────────────────────────────────────────────────────────

interface GastoQueEncaja {
  yala: RegistroYala;
  tea: number;
  dias: number;
  /** Con un nombre parecido al del banco. */
  nombre: boolean;
}

/** Los gastos enteros que pueden ser la compra de la cuota `b`, el mejor primero: nombre, tasa y días. */
function gastosQueEncajan(b: FilaBanco, compra: CompraPropuesta, gastos: readonly RegistroYala[]): GastoQueEncaja[] {
  const original = b.cuota?.montoOriginal;
  const out: GastoQueEncaja[] = [];
  for (const y of gastos) {
    if (y.cuotas || y.interes || y.ajuste || y.monto >= 0) continue;
    const nombre = casaConFila(y.nombre, b);
    const dias = diasEntre(y.dia, compra.fecha);
    // Sin la fecha de la compra, la estimada puede ir hasta un ciclo por detrás.
    if (compra.fechaAproximada ? dias < -DIAS_LIQUIDACION || dias > 45 : Math.abs(dias) > DIAS_LIQUIDACION) continue;
    if (original) {
      if (mismoMonto(-y.monto, original) && (nombre || !compra.fechaAproximada)) out.push({ yala: y, tea: compra.tea, dias: Math.abs(dias), nombre });
      continue;
    }
    const tea = nombre ? teaCreible(-y.monto, compra.cuotaDelMes, compra.cuotas) : null;
    if (tea !== null) out.push({ yala: y, tea, dias: Math.abs(dias), nombre });
  }
  return out.sort((a, z) => Number(z.nombre) - Number(a.nombre) || a.tea - z.tea || a.dias - z.dias || cmp(a.yala.id, z.yala.id));
}

/**
 * El gasto de Yala, sin cuotas, que es la compra entera de la cuota `b`. Si el banco dice el total, ese mismo monto y como mucho 5 días
 * de diferencia: es segura con un nombre parecido y sin otro que encaje igual. Si solo dice «k/n», un nombre parecido, un monto que la
 * cuota explique y una fecha del mes de la compra: se pregunta siempre. Una transferencia o un gasto de grupo no pasa a cuotas.
 */
export function convertibleDe(b: FilaBanco, gastos: readonly RegistroYala[], pago: Day | null, fin: Day): Pick<Convertible, "yala" | "compra" | "segura"> | null {
  const compra = propuestaDe(b, pago, fin);
  if (!compra) return null;
  const opciones = gastosQueEncajan(b, compra, gastos.filter((y) => !y.fijo));
  const mejor = opciones[0];
  if (!mejor) return null;
  return {
    yala: mejor.yala,
    compra: { ...compra, monto: -mejor.yala.monto, montoAproximado: false, fecha: mejor.yala.dia, fechaAproximada: false, tea: mejor.tea },
    segura: !!b.cuota?.montoOriginal && mejor.nombre && opciones.filter((o) => o.nombre === mejor.nombre).length === 1,
  };
}

/** Si registrar la compra completa contaría algo dos veces. */
export function avisoDe(c: CompraPropuesta, b: FilaBanco, contexto: ContextoDeCuotas, registros: readonly RegistroYala[], pago: Day | null): AvisoDeCompra | null {
  const original = b.cuota?.montoOriginal;
  // Una compra en cuotas que ya está y se le parece, aunque su cuota no cuadre: puede ser la misma.
  const enCuotas = registros.some((y) => {
    const t = y.cuotas;
    if (!t) return false;
    if (original && !c.fechaAproximada && Math.abs(original - t.monto) <= Math.max(1, t.monto * 0.005) && Math.abs(diasEntre(y.dia, c.fecha)) <= DIAS_LIQUIDACION) return true;
    if (t.cuotas !== c.cuotas || !casaConFila(y.nombre, b)) return false;
    if (original) return Math.abs(original - t.monto) <= t.monto * 0.05;
    const suya = pago ? cuotaDelPago(t, pago) : null;
    return suya === null || Math.abs(suya - c.numero) <= 1;
  });
  // O un gasto que es esa compra y no puede pasar a cuotas (de grupo).
  if (enCuotas || gastosQueEncajan(b, c, registros.filter((y) => y.fijo)).length > 0) return { tipo: "parecido" };
  const desde = addDays(c.fecha, -DIAS_LIQUIDACION);
  const sueltas = contexto.historial.filter((y) => y.dia >= desde && !y.ajuste && mismoMonto(y.monto, b.monto) && casaConFila(y.nombre, b)).length;
  if (sueltas > 0) return { tipo: "sueltas", cuantas: sueltas };
  if ((contexto.cuentaDesde && c.fecha < contexto.cuentaDesde) || (contexto.ultimoAjuste && c.fecha <= contexto.ultimoAjuste)) return { tipo: "antes_del_saldo" };
  return null;
}

/** «No es esta»: la cuota vuelve a faltar, con su propuesta, y el gasto a «solo en Yala» si es del período. */
export function separar(filas: ReadonlySet<number>, original: Resultado): Resultado {
  const suyos = original.convertibles.filter((c) => filas.has(c.banco.id));
  if (suyos.length === 0) return original;
  const libres = suyos.filter((c) => !c.yaContada);
  return {
    ...original,
    convertibles: original.convertibles.filter((c) => !filas.has(c.banco.id)),
    faltan: [...original.faltan, ...suyos.map((c) => c.banco)].sort(porFecha),
    soloEnYala: [...original.soloEnYala, ...libres.map((c) => c.yala)].sort((a, b) => cmp(a.dia, b.dia)),
    saldoBanco: redondear(original.saldoBanco + suyos.reduce((s, c) => s + c.banco.monto, 0) - libres.reduce((s, c) => s + c.yala.monto, 0)),
  };
}

// ─── El interés que va con su compra ───────────────────────────────────────────────────────────────────────────

/** Una cuota que entró por su capital: el banco lista su interés en otra fila. */
interface InteresAparte {
  banco: number;
  interes: number;
  /** El interés que Yala ya apuntó de esa cuota y que ninguna fila del banco usó. */
  enYala?: RegistroYala;
}

const esInteresSuelto = (b: FilaBanco) => !b.cuota && b.monto < 0 && esFilaDeIntereses(b);

const porGuardarDe = (r: Resultado): InteresAparte[] =>
  [...r.faltan, ...r.convertibles.map((c) => c.banco)].flatMap((b) => {
    const interes = interesFueraDeLaFila(b);
    return interes === null ? [] : [{ banco: b.id, interes }];
  });

/** Las cuotas de compras que ya están en cuotas y entraron por su capital. El interés, el de la tabla del banco o el del plan de Yala. */
function deLasRegistradas(r: Resultado): InteresAparte[] {
  const cuotas = [
    ...r.cuotasRegistradas.filter((c) => !c.interes).map((c) => ({ banco: c.banco, compra: c.compra, numero: c.numero })),
    ...r.coinciden.filter((p) => p.enCuotas).map((p) => ({ banco: p.banco, compra: p.yala, numero: marcaDeFila(p.banco)?.numero ?? null })),
  ];
  return cuotas.flatMap((c): InteresAparte[] => {
    const t = c.compra.cuotas;
    const delPlan = t ? plan(t.monto, t.tea, t.cuotas)?.filas.find((f) => (c.numero === null || f.numero === c.numero) && f.interes > 0 && mismoMonto(-c.banco.monto, f.capital)) : undefined;
    const interes = interesFueraDeLaFila(c.banco) ?? delPlan?.interes;
    if (interes === undefined) return [];
    const suyos = r.soloEnYala.filter((y) => y.interes?.compra === c.compra.id);
    const numero = c.numero ?? delPlan?.numero;
    const enYala = suyos.find((y) => y.interes!.numero === numero) ?? suyos[0];
    return [{ banco: c.banco.id, interes, ...(enYala ? { enYala } : {}) }];
  });
}

/** Le quita `resta` a la fila de intereses y da por cobrado el interés que Yala ya había apuntado. */
function quitar(intereses: readonly InteresAparte[], b: FilaBanco, resta: number, r: Resultado): void {
  const queda = redondear(b.monto + resta);
  if (Math.abs(queda) <= TOLERANCIA_MONTO) {
    r.faltan = r.faltan.filter((f) => f.id !== b.id);
    r.saldoBanco -= b.monto;
  } else {
    r.faltan = r.faltan.map((f) => (f.id === b.id ? { ...f, monto: queda } : f));
    r.saldoBanco += resta;
  }
  for (const { enYala } of intereses) {
    if (!enYala) continue;
    r.soloEnYala = r.soloEnYala.filter((y) => y.id !== enYala.id);
    r.saldoBanco += enYala.monto;
  }
  r.saldoBanco = redondear(r.saldoBanco);
}

/**
 * El resultado sin el interés que ya va con su compra. El banco cobró la cuota en dos filas, capital e interés, y Yala lleva ese interés
 * con la compra que se guarda completa, o ya lo apuntó si la compra estaba en cuotas. Una fila por cuota sale entera; una sola con el
 * interés de varias se queda con el de las que Yala no apunta.
 */
export function sinInteresesIncluidos(original: Resultado, completas: ReadonlySet<number>): Resultado {
  const van = (x: InteresAparte) => completas.has(x.banco) || !!x.enYala;
  const junto = sinInteresJunto(original, van);
  if (junto) return junto;
  const r = { ...original };
  const libres = r.faltan.filter(esInteresSuelto);
  for (const x of [...porGuardarDe(r), ...deLasRegistradas(r)]) {
    const i = libres.findIndex((f) => mismoMonto(-f.monto, x.interes));
    if (i < 0) continue;
    const [f] = libres.splice(i, 1);
    if (van(x)) quitar([x], f!, -f!.monto, r);
  }
  return r;
}

/** Una sola fila del banco con el interés de varias cuotas, o `null` si no la hay. */
function sinInteresJunto(original: Resultado, van: (x: InteresAparte) => boolean): Resultado | null {
  const r = { ...original };
  // La fila junta y el interés que apuntó Yala se llaman parecido, y sale «monto distinto»: no son el mismo cobro.
  const confundidos = r.montoDistinto.filter((m) => m.yala.interes && esInteresSuelto(m.banco));
  r.montoDistinto = r.montoDistinto.filter((m) => !confundidos.includes(m));
  r.faltan = [...r.faltan, ...confundidos.map((m) => m.banco)];
  r.soloEnYala = [...r.soloEnYala, ...confundidos.map((m) => m.yala)];
  const porGuardar = porGuardarDe(r);
  const registradas = deLasRegistradas(r);
  for (const juntas of [[...porGuardar, ...registradas], [...porGuardar, ...registradas.filter((x) => x.enYala)], porGuardar]) {
    if (juntas.length < 2) continue;
    const suma = juntas.reduce((s, x) => s + x.interes, 0);
    const junta = r.faltan.find((f) => esInteresSuelto(f) && mismoMonto(-f.monto, suma));
    if (!junta) continue;
    const suyos = juntas.filter(van);
    if (suyos.length === 0) return original;
    quitar(suyos, junta, redondear(suyos.reduce((s, x) => s + x.interes, 0)), r);
    // Los demás «monto distinto» se quedan como estaban.
    for (const par of confundidos) {
      if (par.banco.id === junta.id || !r.soloEnYala.some((y) => y.id === par.yala.id)) continue;
      r.faltan = r.faltan.filter((f) => f.id !== par.banco.id);
      r.soloEnYala = r.soloEnYala.filter((y) => y.id !== par.yala.id);
      r.montoDistinto = [...r.montoDistinto, par];
    }
    r.montoDistinto = [...r.montoDistinto].sort((x, y) => porFecha(x.banco, y.banco));
    r.faltan = [...r.faltan].sort(porFecha);
    r.soloEnYala = [...r.soloEnYala].sort((x, y) => cmp(x.dia, y.dia));
    return r;
  }
  return null;
}

// ─── La tabla de compras en cuotas que lee la IA ───────────────────────────────────────────────────────────────

/** Una fila de la tabla de cuotas del estado de cuenta, como la da la lectura (`VisionInstallment`). */
export interface CuotaTabla {
  fechaCompra: Day | null;
  comercio: string | null;
  original: number | null;
  numero: number | null;
  de: number | null;
  capital: number | null;
  interes: number | null;
  delMes: number | null;
  moneda: string | null;
}

/** Un movimiento leído, antes de ser una fila del banco. */
export interface MovimientoLeido {
  dia: Day | null;
  monto: number;
  nombre: string;
  crudo: string;
  moneda: string | null;
}

/** Lo que se cobra este mes, positivo. Si la columna «cuota» es solo el capital y el interés va al lado, se suman. */
export function importeDelMes(c: CuotaTabla): number | null {
  const capital = c.capital === null ? null : Math.abs(c.capital);
  const interes = Math.abs(c.interes ?? 0);
  const suma = capital === null ? null : redondear(capital + interes);
  const mes = c.delMes === null ? suma : Math.abs(c.delMes);
  if (mes === null || !Number.isFinite(mes) || mes <= 0) return null;
  return capital !== null && suma !== null && interes > 0 && mismoMonto(mes, capital) ? suma : mes;
}

const textosDe = (m: MovimientoLeido) => [m.crudo, m.nombre].filter(Boolean);
const mismoNumero = (c: CuotaTabla, x: MarcaDeCuota | null | undefined) => !!x && x.numero === c.numero && x.de === c.de;

/** Si un movimiento es esta misma cuota: la cuota o su capital, con el mismo «k/n» o, si no lo dice, un nombre parecido. */
function esLaMisma(c: CuotaTabla, m: MovimientoLeido): boolean {
  const mes = importeDelMes(c);
  if (m.monto >= 0 || mes === null) return false;
  if (!mismoMonto(-m.monto, mes) && !(c.capital !== null && mismoMonto(-m.monto, Math.abs(c.capital)))) return false;
  const marca = textosDe(m).map(marcaDeCuota).find((x) => x?.numero != null);
  if (marca && c.numero !== null && c.de !== null) return mismoNumero(c, marca);
  return textosDe(m).some((t) => nombresCasan(c.comercio ?? "", t));
}

/** La misma cuota con un monto algo distinto (un seguro, un redondeo): el mismo «k/n», un nombre parecido y como mucho un 5 %. */
function esLaMismaConCargo(c: CuotaTabla, m: MovimientoLeido): boolean {
  const mes = importeDelMes(c);
  if (m.monto >= 0 || mes === null || Math.abs(-m.monto - mes) > mes * 0.05 || c.numero === null || c.de === null) return false;
  return textosDe(m).some((t) => mismoNumero(c, marcaDeCuota(t))) && textosDe(m).some((t) => nombresCasan(c.comercio ?? "", t));
}

const positivo = (v: number | null) => (v !== null && Number.isFinite(v) && Math.abs(v) > 0 ? Math.abs(v) : null);

/**
 * Las filas del banco de una lectura con IA: los movimientos y las cuotas de su tabla, cada una una vez. El banco suele listar la misma
 * cuota en los dos sitios: manda la tabla, que dice más; si entre los movimientos va solo el capital, entra por el capital. Una fila de la
 * tabla no trae el día del cobro: entra el último del período, o el último del documento si es el estado de otro mes.
 */
export function filasDeLaLectura(movimientos: readonly MovimientoLeido[], cuotas: readonly CuotaTabla[], periodo: Periodo, tarjeta: boolean): FilaBanco[] {
  const repetidos = new Set<number>();
  const leidas = cuotas.flatMap((c) => {
    const delMes = importeDelMes(c);
    if (delMes === null) return [];
    const libres = movimientos.map((_, i) => i).filter((i) => !repetidos.has(i));
    const i = libres.find((x) => esLaMisma(c, movimientos[x]!)) ?? libres.find((x) => esLaMismaConCargo(c, movimientos[x]!));
    if (i !== undefined) repetidos.add(i);
    return [{ c, delMes, importe: i === undefined ? delMes : Math.abs(movimientos[i]!.monto) }];
  });
  const dias = movimientos.map((m) => m.dia).filter((d): d is Day => !!d);
  const ultimo = [...dias].sort().at(-1);
  const dia = ultimo && !dias.some((d) => d >= periodo.desde && d <= periodo.hasta) ? ultimo : periodo.hasta;
  const filas: Omit<FilaBanco, "id">[] = [];
  movimientos.forEach((m, i) => {
    if (repetidos.has(i) || !Number.isFinite(m.monto) || m.monto === 0) return;
    const base = { monto: m.monto, nombre: m.nombre || m.crudo, crudo: m.crudo || m.nombre, moneda: m.moneda };
    const cuota = tarjeta ? cuotaConFechaDeCompra(m, periodo, dia) : null;
    // Sin fecha no se sabe de qué período es: queda fuera de la comparación, que lo cuenta.
    filas.push(cuota ? { ...base, dia, cuota } : { ...base, dia: m.dia ?? "1900-01-01" });
  });
  for (const { c, delMes, importe } of leidas) {
    const { numero: k, de: n } = c;
    const valido = k !== null && n !== null && k >= 1 && k <= n && n <= 360;
    filas.push({
      dia,
      monto: -importe,
      nombre: c.comercio ?? "",
      crudo: c.comercio ?? "",
      moneda: c.moneda,
      cuota: { numero: valido ? k : null, de: valido ? n : null, fechaCompra: c.fechaCompra, montoOriginal: positivo(c.original), capital: positivo(c.capital), interes: positivo(c.interes), delMes },
    });
  }
  return filas.map((f, id) => ({ id, ...f }));
}

/**
 * Algunos bancos fechan «CUOTA 03/12» el día de la COMPRA, meses antes: por su fecha quedaría fuera del período. Es una cuota de este
 * período si los meses desde esa fecha dan ese número.
 */
export function cuotaConFechaDeCompra(m: Pick<MovimientoLeido, "dia" | "monto" | "nombre" | "crudo">, periodo: Periodo, dia: Day = periodo.hasta): CuotaDelBanco | null {
  if (m.monto >= 0 || !m.dia || m.dia >= periodo.desde || dia < periodo.desde || dia > periodo.hasta) return null;
  const marca = [m.crudo, m.nombre].map(marcaDeCuota).find((x) => x?.numero != null);
  const k = marca?.numero;
  if (!marca || !k || k < 2 || Math.abs(meses(m.dia, periodo.hasta) - k) > 1) return null;
  return { numero: k, de: marca.de, fechaCompra: m.dia, delMes: -m.monto };
}

/** El primer día de la ventana en la que un gasto de antes puede ser la compra de una cuota: 36 meses. */
export const desdeDelHistorial = (desde: Day): Day => addMonths(desde, -36);
