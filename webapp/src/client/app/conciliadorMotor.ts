/**
 * El conciliador de estados de cuenta (paridad web 2/9): compara los movimientos de un estado de cuenta con los registros
 * de esa cuenta en ese período y dice qué coincide, qué falta en Yala, qué tiene otro monto, qué está solo en Yala y, en
 * una tarjeta, qué cuotas ya están registradas. Lógica pura, sin red ni DOM: la usan la página (`Conciliador.tsx`) y el
 * Worker (`worker/conciliador.ts`, el período), y la prueba `test/paridad/conciliador.test.ts`.
 *
 * Port de `ConciliadorMotor`, `ConciliadorTarjeta` y `ConciliadorLogica.esAjuste` (`Yala/App/Logic/Conciliador`), con los
 * mismos criterios:
 *
 * 1. Mismo monto (±0,01) y fecha cercana: Yala hasta 2 días antes que el banco o 1 después. Cada registro se usa una vez;
 *    gana el más cercano en días y, a igual distancia, el que se llama igual. Si los nombres no se parecen, la pareja es
 *    «otro nombre».
 * 2. Con alguna compra en cuotas en juego, las filas con «CUOTA 02/06» esperan a la pasada 1 y se cruzan con las compras
 *    cuyo plan da ese monto en esa cuota: la de una compra de antes del período es una «cuota ya registrada» (desmarcada,
 *    fuera del saldo del banco y de «faltan»); la de una compra del período es su pareja «en cuotas».
 * 3. Entre lo que queda: mismo signo, fecha cercana, nombre parecido y monto distinto ⇒ «monto distinto».
 * 4. Lo que queda del banco falta en Yala; lo que queda de Yala está solo en Yala.
 *
 * Entre la 2 y la 3, la liquidación (YAL-712 en la app, YAL-822 aquí): el banco asienta el lunes lo del viernes. Mismo monto,
 * nombre parecido, 3 a 5 días después y un fin de semana en medio (como mucho 2 días hábiles) coincide solo si no hay otra
 * pareja posible para ninguno de los dos. Lo que se parece sin ser obvio sale en `posibles`, la pregunta «¿Son el mismo gasto?»,
 * y no cuenta como falta ni como «solo en Yala» hasta que la persona contesta (`responder`). La segunda pasada con IA de la app
 * no está aquí: lleva su propio permiso.
 *
 * En una tarjeta (`contexto.propone`), una «cuota k de n» que no es de ninguna compra en cuotas puede ser un gasto que ya está en Yala
 * entero (`convertibles`, se ofrece pasarlo a cuotas) o una compra que falta (`propuestas`, se ofrece registrarla completa). Las piezas
 * están en `conciliadorCuotas.ts`.
 *
 * Los ajustes de saldo de Yala (saldo inicial, ajustes, «te deben») no se emparejan pero cuentan en el saldo; una
 * transferencia SÍ se empareja: el pago a la tarjeta es su pata en la tarjeta.
 *
 * Dos monedas en un solo PDF: una tarjeta en S/ y US$ es una principal y su línea en la otra divisa. Las filas se reparten
 * por moneda (`repartir`) y cada línea se compara aparte, con sus registros y su saldo. Una fila sin moneda va a la
 * principal.
 *
 * Las fechas son días (`AAAA-MM-DD`) en la zona de la persona, así que el período incluye sus dos extremos sin el segundo
 * de menos que necesita el `DateInterval` de la app.
 */
import { addDays, addMonths, monthEnd, monthStart, type Day } from "../../../../shared-core/src/logic/dates";
import { cicloDe } from "../../worker/lecturas/tarjeta";
import { numeroDeCuota as cuotaDelPago, plan, type Terminos } from "../../worker/lecturas/cuotasCalculo";
import { avisoDe, convertibleDe, esSoloCapital, montoEnYala, numeroConInteres, propuestaDe, separar, SIN_CONTEXTO, sinInteresesIncluidos, type CompraPropuesta, type ContextoDeCuotas, type Convertible, type CuotaDelBanco } from "./conciliadorCuotas";

/** La tolerancia de monto: la de la Bandeja para decir «ya lo tienes» (`InboxDuplicateCheck`). */
export const TOLERANCIA_MONTO = 0.01;
/** Por debajo de medio céntimo, dos saldos son el mismo. */
export const TOLERANCIA_SALDO = 0.005;
/** Días que Yala puede ir por delante del banco (el banco asienta la compra uno o dos días después). */
export const DIAS_YALA_ANTES = 2;
/** Días que Yala puede ir por detrás del banco. */
export const DIAS_YALA_DESPUES = 1;
/** Lo más que tarda el banco en asentar una compra con un fin de semana o un feriado en medio. */
export const DIAS_LIQUIDACION = 5;
/** Con más días hábiles que estos entre la compra y el banco, el fin de semana ya no lo explica: se pregunta. */
export const DIAS_HABILES_LIQUIDACION = 2;
/** Cuánto puede variar el monto (propina, ajuste de delivery, tipo de cambio) para preguntar si es el mismo gasto. */
export const VARIACION_MAXIMA = 0.25;

// ─── Entradas ──────────────────────────────────────────────────────────────────────────────────────────────────

/** Un movimiento del estado de cuenta. */
export interface FilaBanco {
  id: number;
  dia: Day;
  /** Firmado: negativo es un cargo, positivo un abono. */
  monto: number;
  /** El nombre limpio que se sugiere («Rappi Prime»). */
  nombre: string;
  /** Lo que escribe el banco («RAPPI*RAPPIPRIME 02/06»). */
  crudo: string;
  /** La moneda que se leyó; `null` si el documento no la dice. */
  moneda: string | null;
  /** La subcategoría que la persona ya enlazó con este texto del banco («Sí, es el mismo» de otro mes). */
  aprendida?: string | null;
  /** Lo que dice la tabla de compras en cuotas del banco, si la fila viene de ahí. Su `dia` no es el del cobro. */
  cuota?: CuotaDelBanco;
}

/** Un registro de Yala en esa cuenta. */
export interface RegistroYala {
  id: string;
  dia: Day;
  monto: number;
  nombre: string;
  /** Un ajuste de saldo o un saldo inicial: cuenta en el saldo, no se empareja. */
  ajuste?: boolean;
  /** Una compra en cuotas de una tarjeta: el banco la cobra por partes. */
  cuotas?: Terminos | null;
  subcategoria?: string | null;
  /** Una transferencia o un gasto de grupo: su monto no se corrige desde aquí. */
  fijo?: boolean;
  /**
   * Un registro de antes del período que el banco aún no había asentado cuando se cerró con «Ajustar» en el iPhone: el id del
   * ajuste que lo compensó. Con un «Sí», esa parte del ajuste se deshace (`AjusteDelCierre`).
   */
  ajuste_cierre?: string;
  /** Es el interés de una cuota que apuntó el iPhone: de qué compra (su id) y de qué cuota. */
  interes?: { compra: string; numero: number };
}

export interface Periodo {
  desde: Day;
  hasta: Day;
}

// ─── Lo que trae `/api/conciliador/analizar` ─────────────────────────────────────────────────────────────────

/** Lo que la página recibe de cada línea. */
export interface LineaAnalizada {
  id: string;
  nombre: string;
  divisa: string;
  saldo_inicial: number;
  registros: RegistroYala[];
  /** Las compras en cuotas de antes del período: sus cuotas llegan en este estado de cuenta. */
  anteriores: RegistroYala[];
  /** Los registros de los últimos días de antes del período: el banco pudo asentarlos ya dentro. */
  previos?: RegistroYala[];
  /** Lo que hace falta saber de antes para proponer cuotas; solo en una tarjeta de crédito. */
  contexto?: ContextoDeCuotas;
  /** Las cuentas de la misma moneda a las que se puede mover un registro: `[id, nombre]`, efectivo primero. */
  destinos?: [string, string][];
}

export interface Analisis {
  cuenta: { id: string; nombre: string; tarjeta: boolean };
  periodo: { desde: Day; hasta: Day };
  /** El que va en curso y los doce anteriores, del más reciente al más viejo. */
  periodos: { desde: Day; hasta: Day }[];
  /** Si el período es el ciclo de la tarjeta (tiene día de corte). */
  ciclo: boolean;
  /** La fecha de pago del ciclo: dice qué cuota toca cuando el banco no escribe el número. */
  pago: Day | null;
  lineas: LineaAnalizada[];
  /** Hay más registros de los que la nube devuelve de una vez: la comparación puede quedar corta. */
  truncado: boolean;
  /** Los comercios que la persona ya registró, del más reciente al más viejo, con su subcategoría: de ahí sale la sugerencia. */
  comercios?: [string, string][];
  /** Lo que ya aprendió de cómo escribe el banco (`MerchantMemory`): nombre canónico y subcategoría. */
  memoria?: [string, string][];
  /** La nube puede aprender nombres (web9_03 aplicada). */
  aprende?: boolean;
  /** La nube puede guardar en la Bandeja lo que se deja para revisar (web9_21 aplicada). */
  bandeja?: boolean;
}


// ─── Salida ────────────────────────────────────────────────────────────────────────────────────────────────────

export interface Pareja {
  banco: FilaBanco;
  yala: RegistroYala;
  /** El mismo pago con otro nombre (el banco usa la razón social). */
  otroNombre: boolean;
  /** Una compra en cuotas de Yala con su cuota del banco: el monto no es el mismo y no hay nada que corregir. */
  enCuotas: boolean;
  /** La persona dijo «Sí, es el mismo» con otro monto: al guardar, el registro toma el del banco. */
  tomaMontoDelBanco?: boolean;
  /** El registro que se confirma lo había compensado el ajuste del período anterior: al guardar, esa parte se deshace. */
  deshaceAjuste?: string;
}

/** Por qué se pregunta. */
export interface Motivo {
  /** Días de calendario que el banco va por detrás de Yala (negativo si va por delante). */
  dias: number;
  otroNombre: boolean;
  /** El banco escribe a quien procesa el cobro (`RAPPI*`, `NIUBIZ*`), no al comercio. */
  intermediario: boolean;
  /** Lo que el banco cobró de más respecto a Yala (negativo si cobró menos); 0 si es el mismo monto. */
  deMas: number;
}

/** Un cobro del banco y un registro de Yala que pueden ser el mismo gasto: se pregunta antes de darlo por nuevo. */
export interface ParPosible {
  banco: FilaBanco;
  yala: RegistroYala;
  motivo: Motivo;
  /** El registro es de los últimos días del período anterior: ya cuenta en el saldo inicial. */
  previo: boolean;
}

export type Respuesta = "mismo" | "aparte";
/** Qué se preguntó: un «No» vale para ese registro, no para todos los que encajan con el cobro. */
export const claveDePar = (banco: number, yala: string) => `${banco}|${yala}`;
/** Las respuestas por `claveDePar`, en el orden en que se dieron: deshacer quita la última. */
export type Respuestas = ReadonlyMap<string, Respuesta>;

/** Una cuota del banco de una compra en cuotas que Yala ya tiene entera: registrarla la contaría dos veces. */
export interface CuotaRegistrada {
  banco: FilaBanco;
  compra: RegistroYala;
  /** Qué cuota es (1…n), si se supo. */
  numero: number | null;
  de: number;
  /** El interés de esa cuota que Yala ya apuntó y que el banco cobró dentro de ella. */
  interes?: RegistroYala;
}

export interface MontoDistinto {
  banco: FilaBanco;
  yala: RegistroYala;
}

export interface Resultado {
  coinciden: Pareja[];
  montoDistinto: MontoDistinto[];
  faltan: FilaBanco[];
  soloEnYala: RegistroYala[];
  /** En otra moneda que la de la cuenta: no se comparan. */
  otraMoneda: FilaBanco[];
  /** Fechados fuera del período: no se comparan. */
  fueraDelPeriodo: FilaBanco[];
  cuotasRegistradas: CuotaRegistrada[];
  /** Compras en cuotas del período sin ninguna fila del banco (su primera cuota llega después). */
  comprasEnCuotasSinFila: RegistroYala[];
  /** «¿Son el mismo gasto?»: ni faltan ni están solo en Yala hasta que la persona contesta. */
  posibles: ParPosible[];
  /** Los registros de antes del período que ningún par usa: también pueden ser un cobro de este. */
  previosLibres: RegistroYala[];
  /** Compras que Yala tiene como un solo gasto y el banco cobra en cuotas. */
  convertibles: Convertible[];
  /** La compra completa detrás de cada cuota que Yala no tiene, por el id de la fila. */
  propuestas: Record<number, CompraPropuesta>;
  /** El saldo de Yala al empezar el período. */
  saldoInicial: number;
  /** El inicial más todo lo del banco en el período, en el modelo de Yala. */
  saldoBanco: number;
  /** El inicial más todo lo de Yala en el período. */
  saldoYala: number;
}

/** Cuatro decimales: los que guarda la nube. Evita que 0,1 + 0,2 deje de cuadrar. */
const redondear = (v: number) => Math.round(v * 10_000) / 10_000;

export const diferencia = (m: MontoDistinto) => redondear(m.banco.monto - m.yala.monto);
export const comparados = (r: Resultado) => r.coinciden.length + r.montoDistinto.length + r.faltan.length + r.cuotasRegistradas.length + r.posibles.length + r.convertibles.length;
export const cuadra = (a: number, b: number) => Math.abs(a - b) < TOLERANCIA_SALDO;
export const cuadraSinCambios = (r: Resultado) => r.faltan.length === 0 && r.montoDistinto.length === 0 && r.soloEnYala.length === 0 && r.posibles.length === 0 && r.convertibles.length === 0 && cuadra(r.saldoYala, r.saldoBanco);

// ─── Piezas ────────────────────────────────────────────────────────────────────────────────────────────────────

export const mismoMonto = (a: number, b: number) => Math.abs(a - b) <= TOLERANCIA_MONTO + 1e-9;

const enDias = (d: Day) => Date.UTC(Number(d.slice(0, 4)), Number(d.slice(5, 7)) - 1, Number(d.slice(8, 10))) / 86_400_000;

/** Días de Yala menos el banco, si están dentro de la ventana; `null` si no. */
export function distanciaEnDias(banco: Day, yala: Day): number | null {
  const dias = Math.round(enDias(yala) - enDias(banco));
  return dias >= -DIAS_YALA_ANTES && dias <= DIAS_YALA_DESPUES ? dias : null;
}

/** Días de calendario que el banco va por detrás de Yala. */
export const diasDespues = (b: FilaBanco, y: RegistroYala) => Math.round(enDias(b.dia) - enDias(y.dia));

/** Días de semana entre dos fechas, sin contar el primero: de viernes a lunes hay 1. Los feriados no se saben por país. */
export function diasHabiles(a: Day, b: Day): number {
  let [dia, ultimo] = enDias(a) <= enDias(b) ? [enDias(a), enDias(b)] : [enDias(b), enDias(a)];
  let cuenta = 0;
  while (dia < ultimo) {
    dia += 1;
    const semana = new Date(dia * 86_400_000).getUTCDay();
    if (semana !== 0 && semana !== 6) cuenta += 1;
  }
  return cuenta;
}

export function palabras(texto: string): string[] {
  return texto
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .toLowerCase()
    .split(/[^\p{L}\p{N}]+/u)
    .filter(Boolean);
}

const largo = (s: string) => [...s].length;

/** Iguales, uno dentro del otro, o con una palabra de cuatro letras o más en común; sin tildes ni mayúsculas. */
export function nombresCasan(a: string, b: string): boolean {
  const pa = palabras(a);
  const pb = palabras(b);
  if (pa.length === 0 || pb.length === 0) return false;
  const ja = pa.join("");
  const jb = pb.join("");
  if (ja === jb) return true;
  if (largo(ja) >= 4 && jb.includes(ja)) return true;
  if (largo(jb) >= 4 && ja.includes(jb)) return true;
  const largas = new Set(pa.filter((p) => largo(p) >= 4));
  return pb.some((p) => largo(p) >= 4 && largas.has(p));
}

/** Si el nombre de Yala se parece al de la fila (el sugerido o el crudo). */
export const casaConFila = (yala: string, b: FilaBanco) => nombresCasan(yala, b.nombre) || nombresCasan(yala, b.crudo);

/** Quien procesa el cobro y firma con su nombre en el estado de cuenta, en vez del comercio. La lista de la app. */
export const INTERMEDIARIOS = [
  "rappi", "niubiz", "izipay", "mercadopago", "mercpago", "culqi", "pedidosya", "ubereats", "didifood", "paypal", "payu", "sumup", "ifood", "glovo", "openpay", "kushki", "dlocal",
];
export const esIntermediario = (b: FilaBanco) =>
  [b.crudo, b.nombre].some((t) => {
    const junto = palabras(t).join("");
    return INTERMEDIARIOS.some((i) => junto.startsWith(i));
  });

/** Si la persona ya dijo que este texto del banco es de esa subcategoría. Vale como nombre parecido solo con el mismo monto. */
const yaEnlazados = (b: FilaBanco, y: RegistroYala) => !!b.aprendida && b.aprendida === y.subcategoria;

/**
 * Lo mínimo para preguntar por un par: mismo signo, el banco entre 1 día antes y 5 después y un monto que no varíe más de
 * `VARIACION_MAXIMA`.
 */
export function sePuedePreguntar(b: FilaBanco, y: RegistroYala): boolean {
  if (y.ajuste || y.cuotas || b.monto < 0 !== y.monto < 0 || y.monto === 0) return false;
  const dias = diasDespues(b, y);
  if (dias < -DIAS_YALA_DESPUES || dias > DIAS_LIQUIDACION) return false;
  return Math.abs(b.monto - y.monto) <= Math.abs(y.monto) * VARIACION_MAXIMA + TOLERANCIA_MONTO;
}

export function motivoDe(b: FilaBanco, y: RegistroYala): Motivo {
  const otroNombre = !casaConFila(y.nombre, b);
  return {
    dias: diasDespues(b, y),
    otroNombre,
    intermediario: otroNombre && esIntermediario(b),
    deMas: mismoMonto(b.monto, y.monto) ? 0 : redondear(Math.abs(b.monto) - Math.abs(y.monto)),
  };
}

/**
 * Si un registro es un ajuste que el banco no tiene (saldo inicial, ajuste de saldo, lo que te deben en un grupo). Una
 * TRANSFERENCIA no lo es aunque lleve tipo: es un movimiento real que el banco lista.
 */
export const esAjuste = (tipo: string | null | undefined) => !!tipo && tipo !== "transfer";

// ─── El texto de una cuota ─────────────────────────────────────────────────────────────────────────────────────

export interface MarcaDeCuota {
  numero: number | null;
  de: number | null;
}

const MAX_CUOTAS = 360;
const plano = (t: string) => t.normalize("NFD").replace(/\p{M}/gu, "").toUpperCase();
const CON_NUMEROS = /\b(?:CUOTAS?|CUO|CTAS?)\.?\s*(?:N[O°º]\.?)?\s*(\d{1,3})\s*(?:\/|-|DE|OF)\s*(\d{1,3})\b/;

/**
 * Reconoce «CUOTA 02/06», «CUOTA 2 DE 6», «CUOTAS 2-6», «CTA 02/06», «CUO 2 OF 6» o «CUOTA» suelta. Exige la palabra:
 * un «12/05» suelto puede ser una fecha; y sin números solo «CUOTA» o «CUOTAS» («CTA» suelto es también «cuenta»).
 */
export function marcaDeCuota(texto: string): MarcaDeCuota | null {
  const t = plano(texto);
  const m = CON_NUMEROS.exec(t);
  if (m) {
    const k = Number(m[1]);
    const n = Number(m[2]);
    if (k >= 1 && k <= n && n <= MAX_CUOTAS) return { numero: k, de: n };
  }
  return /\bCUOTAS?\b/.test(t) ? { numero: null, de: null } : null;
}

/** La marca de una fila: en el crudo o en el nombre (la que trae números gana). */
export function marcaDeFila(b: FilaBanco): MarcaDeCuota | null {
  if (b.cuota) return { numero: b.cuota.numero, de: b.cuota.de };
  const crudo = marcaDeCuota(b.crudo);
  if (crudo && crudo.numero !== null) return crudo;
  return marcaDeCuota(b.nombre) ?? crudo;
}

/**
 * Qué cuota de `compra` es la fila (el monto de la cuota, o solo su capital si el banco pone el interés aparte), o `undefined` si no lo es: un cargo, del número de cuotas que dice el banco, con el
 * monto de esa cuota en el plan de Yala. El número es el del texto; sin él, el que toca en el pago del ciclo; sin pago,
 * cualquiera cuyo monto case (`null`).
 */
export function numeroDeCuota(b: FilaBanco, compra: RegistroYala, marca: MarcaDeCuota, pago: Day | null): number | null | undefined {
  const t = compra.cuotas;
  if (b.monto >= 0 || !t) return undefined;
  const p = plan(t.monto, t.tea, t.cuotas);
  if (!p) return undefined;
  if (marca.de !== null && marca.de !== t.cuotas) return undefined;
  const esElMonto = (f: { cuota: number; capital: number; interes: number }) => mismoMonto(-b.monto, f.cuota) || (f.interes > 0 && mismoMonto(-b.monto, f.capital));
  const numero = marca.numero ?? (pago ? cuotaDelPago(t, pago) : null);
  if (numero !== null) {
    const fila = p.filas[numero - 1];
    return fila && esElMonto(fila) ? numero : undefined;
  }
  return p.filas.some(esElMonto) ? null : undefined;
}

const cmp = (a: string, b: string) => (a < b ? -1 : a > b ? 1 : 0);

/** Entre las compras posibles: la de nombre parecido (la primera por id) o la única. Con varias y ninguna, no se adivina. */
function elegir(opciones: [RegistroYala, number | null][], b: FilaBanco): [RegistroYala, number | null] | undefined {
  const ordenadas = [...opciones].sort((x, y) => cmp(x[0].id, y[0].id));
  return ordenadas.find(([c]) => casaConFila(c.nombre, b)) ?? (ordenadas.length === 1 ? ordenadas[0] : undefined);
}

// ─── Conciliar ─────────────────────────────────────────────────────────────────────────────────────────────────

const porFecha = (x: FilaBanco, y: FilaBanco) => (x.dia !== y.dia ? cmp(x.dia, y.dia) : x.id - y.id);
const dentro = (d: Day, p: Periodo) => d >= p.desde && d <= p.hasta;
const suma = (xs: number[]) => xs.reduce((s, v) => s + v, 0);

/**
 * Compara el banco con Yala dentro del período. `monedaCuenta` deja fuera lo que el documento escribe en otra moneda; una
 * fila sin moneda se toma como de la cuenta. `cuotasAnteriores`: las compras en cuotas de antes del período; `pago`, la
 * fecha de pago del ciclo, dice qué cuota toca cuando el banco no escribe el número.
 */
export function conciliar(e: {
  banco: readonly FilaBanco[];
  yala: readonly RegistroYala[];
  periodo: Periodo;
  monedaCuenta: string;
  saldoInicial: number;
  cuotasAnteriores?: readonly RegistroYala[];
  pago?: Day | null;
  /** Los registros de los últimos días de antes del período: solo se preguntan, nunca se emparejan solos. */
  previos?: readonly RegistroYala[];
  contexto?: ContextoDeCuotas;
}): Resultado {
  const r: Resultado = {
    coinciden: [],
    montoDistinto: [],
    faltan: [],
    soloEnYala: [],
    otraMoneda: [],
    fueraDelPeriodo: [],
    cuotasRegistradas: [],
    comprasEnCuotasSinFila: [],
    posibles: [],
    previosLibres: [],
    convertibles: [],
    propuestas: {},
    saldoInicial: e.saldoInicial,
    saldoBanco: 0,
    saldoYala: 0,
  };
  const pago = e.pago ?? null;
  const contexto = e.contexto ?? SIN_CONTEXTO;
  const delBanco: FilaBanco[] = [];
  for (const f of e.banco) {
    const moneda = f.moneda?.trim().toUpperCase() ?? "";
    if (moneda && moneda !== e.monedaCuenta.toUpperCase()) r.otraMoneda.push(f);
    else if (!dentro(f.dia, e.periodo)) r.fueraDelPeriodo.push(f);
    else delBanco.push(f);
  }
  const deYala = e.yala.filter((y) => dentro(y.dia, e.periodo));
  const emparejables = deYala.filter((y) => !y.ajuste);

  // Con alguna compra en cuotas en juego, las filas con «CUOTA» esperan a la pasada de cuotas. Sin ninguna, nada cambia.
  const comprasDelPeriodo = emparejables.filter((y) => !!y.cuotas);
  const anteriores = (e.cuotasAnteriores ?? []).filter((y) => !!y.cuotas && !dentro(y.dia, e.periodo));
  const hayCuotas = comprasDelPeriodo.length > 0 || anteriores.length > 0 || delBanco.some((f) => !!f.cuota);
  const marcas = new Map<number, MarcaDeCuota>();
  if (hayCuotas) {
    for (const f of delBanco) {
      const m = marcaDeFila(f);
      if (m) marcas.set(f.id, m);
    }
  }

  const bancoUsado = new Set<number>();
  const yalaUsado = new Set<string>();
  /** Las parejas en cuotas: en el saldo del banco cuentan por lo que Yala tiene (la compra entera). */
  const enCuotas = new Map<number, number>();
  /** Los intereses de Yala que el banco cobró dentro de una cuota ya registrada: cuentan en los dos lados. */
  let interesesDelBanco = 0;

  // Pasada 1: mismo monto, fecha cercana.
  const mismoMontoYFecha = (filas: FilaBanco[]) => {
    const candidatas: { b: FilaBanco; y: RegistroYala; dias: number; nombre: boolean }[] = [];
    for (const b of filas) {
      if (bancoUsado.has(b.id)) continue;
      for (const y of emparejables) {
        if (yalaUsado.has(y.id) || !mismoMonto(b.monto, y.monto)) continue;
        const dias = distanciaEnDias(b.dia, y.dia);
        if (dias === null) continue;
        candidatas.push({ b, y, dias: Math.abs(dias), nombre: casaConFila(y.nombre, b) });
      }
    }
    candidatas.sort((x, y) => x.dias - y.dias || Number(y.nombre) - Number(x.nombre) || x.b.id - y.b.id || cmp(x.y.id, y.y.id));
    for (const c of candidatas) {
      if (bancoUsado.has(c.b.id) || yalaUsado.has(c.y.id)) continue;
      bancoUsado.add(c.b.id);
      yalaUsado.add(c.y.id);
      r.coinciden.push({ banco: c.b, yala: c.y, otroNombre: !c.nombre, enCuotas: false });
    }
  };
  mismoMontoYFecha(delBanco.filter((b) => !marcas.has(b.id)));

  if (hayCuotas) {
    // Pasada de cuotas: cada fila con «CUOTA» o de la tabla de cuotas, con la compra cuyo plan da ese monto en esa cuota. Primero las
    // que cuadran al céntimo: una que solo se parece no le quita la compra a otra.
    const compraUsada = new Set<string>();
    const candidatas = [...comprasDelPeriodo, ...anteriores];
    const conMarca = delBanco.filter((b) => marcas.has(b.id)).sort(porFecha);
    /** La fila `b` es la cuota `numero` de `compra`: se lleva también su interés, salvo que el banco lo liste aparte. */
    const anotar = (b: FilaBanco, compra: RegistroYala, numero: number | null) => {
      compraUsada.add(compra.id);
      bancoUsado.add(b.id);
      const suyos = emparejables.filter((y) => y.interes?.compra === compra.id && !yalaUsado.has(y.id));
      const interes = esSoloCapital(b, compra, numero) ? undefined : (suyos.find((y) => y.interes!.numero === numero) ?? suyos[0]);
      if (interes) yalaUsado.add(interes.id);
      if (comprasDelPeriodo.some((c) => c.id === compra.id) && !yalaUsado.has(compra.id)) {
        yalaUsado.add(compra.id);
        enCuotas.set(b.id, compra.monto + (interes?.monto ?? 0));
        r.coinciden.push({ banco: b, yala: compra, otroNombre: !casaConFila(compra.nombre, b), enCuotas: true });
      } else {
        interesesDelBanco += interes?.monto ?? 0;
        r.cuotasRegistradas.push({ banco: b, compra, numero, de: compra.cuotas!.cuotas, ...(interes ? { interes } : {}) });
      }
    };
    for (const exacta of [true, false]) {
      for (const b of conMarca) {
        if (bancoUsado.has(b.id)) continue;
        const marca = marcas.get(b.id)!;
        const opciones: [RegistroYala, number | null][] = [];
        for (const compra of candidatas) {
          if (compraUsada.has(compra.id)) continue;
          const n = exacta ? numeroDeCuota(b, compra, marca, pago) : numeroConInteres(b, compra, marca);
          if (n !== undefined) opciones.push([compra, n]);
        }
        const elegida = elegir(opciones, b);
        if (elegida) anotar(b, elegida[0], elegida[1]);
      }
    }

    // La cuota de este mes ya se registró como un gasto suelto. La fecha de una fila de la tabla no es la del cobro, así que la ventana
    // de días no sirve.
    for (const b of conMarca) {
      if (!b.cuota || bancoUsado.has(b.id)) continue;
      const suelta = emparejables.find((y) => !yalaUsado.has(y.id) && !y.cuotas && mismoMonto(y.monto, b.monto) && casaConFila(y.nombre, b));
      if (!suelta) continue;
      bancoUsado.add(b.id);
      yalaUsado.add(suelta.id);
      r.coinciden.push({ banco: b, yala: suelta, otroNombre: false, enCuotas: false });
    }

    // Una compra del período cuya cuota el banco lista sin la palabra: nombre parecido y el monto de una de sus cuotas.
    for (const b of delBanco) {
      if (bancoUsado.has(b.id) || marcas.has(b.id) || b.monto >= 0) continue;
      const compra = comprasDelPeriodo.find((c) => {
        if (yalaUsado.has(c.id) || !c.cuotas || !casaConFila(c.nombre, b)) return false;
        const p = plan(c.cuotas.monto, c.cuotas.tea, c.cuotas.cuotas);
        return !!p && p.filas.some((f) => mismoMonto(-b.monto, f.cuota));
      });
      if (!compra) continue;
      bancoUsado.add(b.id);
      yalaUsado.add(compra.id);
      const interes = emparejables.find((y) => y.interes?.compra === compra.id && !yalaUsado.has(y.id));
      if (interes) yalaUsado.add(interes.id);
      enCuotas.set(b.id, compra.monto + (interes?.monto ?? 0));
      r.coinciden.push({ banco: b, yala: compra, otroNombre: false, enCuotas: true });
    }

    // Las filas con «CUOTA» que no son de ninguna compra en cuotas se comparan como cualquier otra.
    mismoMontoYFecha(delBanco.filter((b) => marcas.has(b.id)));
  }

  // La compra que Yala tiene como un solo gasto. Va antes de «monto distinto», que ofrecería cambiar el total por la cuota.
  if (contexto.propone) {
    const tomadas = new Set<string>();
    // Primero las que casan por nombre: una con otro nombre no le quita el gasto a la suya.
    for (const soloPorNombre of [true, false]) {
      for (const b of delBanco) {
        if (bancoUsado.has(b.id)) continue;
        const gastos = [...emparejables, ...contexto.historial].filter((y) => !tomadas.has(y.id) && (!soloPorNombre || casaConFila(y.nombre, b)));
        const par = convertibleDe(b, gastos, pago, e.periodo.hasta);
        if (!par) continue;
        const yaContada = yalaUsado.has(par.yala.id) || par.yala.dia < e.periodo.desde;
        bancoUsado.add(b.id);
        yalaUsado.add(par.yala.id);
        tomadas.add(par.yala.id);
        enCuotas.set(b.id, yaContada ? 0 : par.yala.monto);
        r.convertibles.push({ banco: b, ...par, yaContada });
      }
    }
    r.convertibles.sort((x, y) => porFecha(x.banco, y.banco));
  }

  // La liquidación: mismo monto y nombre parecido, con un fin de semana en medio y sin otra pareja posible.
  const asentadas = delBanco
    .filter((b) => !bancoUsado.has(b.id))
    .flatMap((b) =>
      emparejables
        .filter((y) => !yalaUsado.has(y.id) && !y.cuotas && mismoMonto(b.monto, y.monto) && diasDespues(b, y) > DIAS_YALA_ANTES && diasDespues(b, y) <= DIAS_LIQUIDACION)
        .map((y) => ({ b, y })),
    );
  for (const { b, y } of asentadas) {
    if (!casaConFila(y.nombre, b) && !yaEnlazados(b, y)) continue;
    if (diasHabiles(y.dia, b.dia) > DIAS_HABILES_LIQUIDACION) continue;
    if (asentadas.filter((o) => o.b.id === b.id || o.y.id === y.id).length !== 1) continue;
    bancoUsado.add(b.id);
    yalaUsado.add(y.id);
    r.coinciden.push({ banco: b, yala: y, otroNombre: !casaConFila(y.nombre, b), enCuotas: false });
  }

  // Pasada 2: mismo signo, fecha cercana, nombre parecido, otro monto.
  const distintas: { b: FilaBanco; y: RegistroYala; dias: number; delta: number }[] = [];
  for (const b of delBanco) {
    if (bancoUsado.has(b.id)) continue;
    for (const y of emparejables) {
      if (yalaUsado.has(y.id) || b.monto < 0 !== y.monto < 0 || mismoMonto(b.monto, y.monto) || !casaConFila(y.nombre, b)) continue;
      const dias = distanciaEnDias(b.dia, y.dia);
      if (dias === null) continue;
      distintas.push({ b, y, dias: Math.abs(dias), delta: Math.abs(b.monto - y.monto) });
    }
  }
  distintas.sort((x, y) => x.dias - y.dias || x.delta - y.delta || x.b.id - y.b.id || cmp(x.y.id, y.y.id));
  for (const c of distintas) {
    if (bancoUsado.has(c.b.id) || yalaUsado.has(c.y.id)) continue;
    bancoUsado.add(c.b.id);
    yalaUsado.add(c.y.id);
    r.montoDistinto.push({ banco: c.b, yala: c.y });
  }

  // Lo que se parece sin ser obvio: se pregunta.
  const antes = (e.previos ?? []).filter((y) => !y.ajuste && !y.cuotas && y.dia < e.periodo.desde);
  for (const par of posiblesDe(
    delBanco.filter((b) => !bancoUsado.has(b.id)),
    emparejables.filter((y) => !yalaUsado.has(y.id) && !y.cuotas),
    antes,
  )) {
    bancoUsado.add(par.banco.id);
    yalaUsado.add(par.yala.id);
    r.posibles.push(par);
  }
  r.previosLibres = antes.filter((y) => !yalaUsado.has(y.id));

  r.faltan = delBanco.filter((b) => !bancoUsado.has(b.id)).sort(porFecha);
  const sobran = emparejables.filter((y) => !yalaUsado.has(y.id)).sort((x, y) => cmp(x.dia, y.dia));
  r.soloEnYala = sobran.filter((y) => !y.cuotas);
  r.comprasEnCuotasSinFila = sobran.filter((y) => !!y.cuotas);
  r.coinciden.sort((x, y) => porFecha(x.banco, y.banco));
  r.montoDistinto.sort((x, y) => porFecha(x.banco, y.banco));
  r.cuotasRegistradas.sort((x, y) => porFecha(x.banco, y.banco));

  // Los saldos, en el modelo de Yala: la cuota de una compra ya registrada no suma al banco; la pareja en cuotas suma lo
  // que Yala tiene; la compra en cuotas sin fila cuenta en los dos lados.
  const fuera = new Set(r.cuotasRegistradas.map((c) => c.banco.id));
  r.saldoBanco = redondear(
    e.saldoInicial + suma(delBanco.filter((b) => !fuera.has(b.id)).map((b) => enCuotas.get(b.id) ?? b.monto)) + suma(r.comprasEnCuotasSinFila.map((y) => y.monto)) -
      // Lo del período anterior ya está en el saldo inicial: mientras no se diga que va aparte, el banco no lo suma otra vez.
      suma(r.posibles.filter((p) => p.previo).map((p) => p.banco.monto)) +
      interesesDelBanco,
  );
  r.saldoYala = redondear(e.saldoInicial + suma(deYala.map((y) => y.monto)));

  if (contexto.propone) {
    const registros = [...emparejables, ...anteriores, ...contexto.historial];
    for (const fila of [...r.faltan, ...r.posibles.map((p) => p.banco), ...r.convertibles.map((c) => c.banco)]) {
      const propuesta = propuestaDe(fila, pago, e.periodo.hasta);
      if (!propuesta) continue;
      const aviso = avisoDe(propuesta, fila, contexto, registros, pago);
      r.propuestas[fila.id] = aviso ? { ...propuesta, aviso } : propuesta;
      // El banco listó además la compra entera: es la misma, y ya va en la propuesta.
      const { montoOriginal, fechaCompra } = fila.cuota ?? {};
      if (!montoOriginal || !fechaCompra) continue;
      const entera = r.faltan.find((o) => o.id !== fila.id && !o.cuota && mismoMonto(-o.monto, montoOriginal) && casaConFila(o.nombre, fila) && Math.abs(enDias(o.dia) - enDias(fechaCompra)) <= DIAS_LIQUIDACION);
      if (!entera) continue;
      r.faltan = r.faltan.filter((f) => f.id !== entera.id);
      r.saldoBanco = redondear(r.saldoBanco - entera.monto);
    }
  }
  return r;
}

/**
 * El resultado que se enseña, desde el que salió de comparar: primero los gastos que la persona dijo que no son la compra de su cuota,
 * luego lo que contestó en «¿Son el mismo gasto?» y al final el interés que ya va con una compra que se registra completa.
 */
export function resultadoVisto(original: Resultado, d: { separadas: ReadonlySet<number>; respuestas: Respuestas; completas: ReadonlySet<number> }): Resultado {
  return sinInteresesIncluidos(responder(d.respuestas, separar(d.separadas, original)), d.completas);
}

// ─── ¿Son el mismo gasto? ──────────────────────────────────────────────────────────────────────────────────────

/**
 * Los pares que se preguntan, cada fila y cada registro una vez, el más parecido primero (`ConciliadorMotor.posibles`):
 * mismo monto asentado de 3 a 5 días después, se llame como se llame; nombre parecido y monto casi igual en esa ventana; un
 * cobro de intermediario con monto casi igual, si es el único registro que encaja; y lo de los últimos días de antes del
 * período con el mismo monto.
 */
function posiblesDe(banco: readonly FilaBanco[], yala: readonly RegistroYala[], previos: readonly RegistroYala[]): ParPosible[] {
  const candidatos: ParPosible[] = [];
  for (const b of banco) {
    const encajan = yala.filter((y) => sePuedePreguntar(b, y));
    for (const y of encajan) {
      const motivo = motivoDe(b, y);
      const tarde = motivo.dias > DIAS_YALA_ANTES;
      if ((tarde && (mismoMonto(b.monto, y.monto) || !motivo.otroNombre)) || (motivo.intermediario && encajan.length === 1)) candidatos.push({ banco: b, yala: y, motivo, previo: false });
    }
    for (const y of previos) {
      if (mismoMonto(b.monto, y.monto) && sePuedePreguntar(b, y)) candidatos.push({ banco: b, yala: y, motivo: motivoDe(b, y), previo: true });
    }
  }
  candidatos.sort(
    (x, z) =>
      Math.abs(x.motivo.deMas) - Math.abs(z.motivo.deMas) ||
      Number(x.motivo.otroNombre) - Number(z.motivo.otroNombre) ||
      Math.abs(x.motivo.dias) - Math.abs(z.motivo.dias) ||
      x.banco.id - z.banco.id ||
      cmp(x.yala.id, z.yala.id),
  );
  const bancoVisto = new Set<number>();
  const yalaVisto = new Set<string>();
  return candidatos
    .filter((p) => {
      if (bancoVisto.has(p.banco.id) || yalaVisto.has(p.yala.id)) return false;
      bancoVisto.add(p.banco.id);
      yalaVisto.add(p.yala.id);
      return true;
    })
    .sort((x, z) => porFecha(x.banco, z.banco));
}

const sin = <T extends { id: number | string }>(xs: readonly T[], id: number | string) => xs.filter((x) => x.id !== id);

/**
 * El resultado con lo que la persona contestó (`ConciliadorMotor.responder`). Parte siempre del original, así que deshacer es
 * quitar la respuesta. «Mismo» pasa a «coinciden» y toma el monto del banco. «Aparte» suelta el registro y deja el cobro en lo
 * que falta, y entonces se mira si queda otro que encaje. Los «Sí» van antes que los «No»: con varios cobros idénticos, un
 * «No» no le quita el registro a uno ya confirmado.
 */
export function responder(respuestas: Respuestas, original: Resultado): Resultado {
  const r: Resultado = {
    ...original,
    coinciden: [...original.coinciden],
    faltan: [...original.faltan],
    soloEnYala: [...original.soloEnYala],
    posibles: [...original.posibles],
    previosLibres: [...original.previosLibres],
  };
  let cambia = false;
  const clave = (p: ParPosible) => claveDePar(p.banco.id, p.yala.id);
  const soltar = (p: ParPosible) => {
    r.posibles = r.posibles.filter((x) => clave(x) !== clave(p));
    r.faltan.push(p.banco);
    if (p.previo) {
      r.previosLibres.push(p.yala);
      r.saldoBanco = redondear(r.saldoBanco + p.banco.monto);
    } else r.soloEnYala.push(p.yala);
    cambia = true;
  };
  const confirmadas = [...respuestas]
    .filter(([, v]) => v === "mismo")
    .map(([k]) => ({ banco: Number(k.slice(0, k.indexOf("|"))), yala: k.slice(k.indexOf("|") + 1) }))
    .sort((a, b) => a.banco - b.banco || cmp(a.yala, b.yala));
  for (const c of confirmadas) {
    for (const p of r.posibles.filter((x) => x.banco.id === c.banco || x.yala.id === c.yala)) soltar(p);
    const banco = r.faltan.find((f) => f.id === c.banco);
    const previo = r.previosLibres.find((y) => y.id === c.yala);
    const yala = previo ?? r.soloEnYala.find((y) => y.id === c.yala);
    if (!banco || !yala) continue;
    r.faltan = sin(r.faltan, banco.id);
    r.previosLibres = sin(r.previosLibres, yala.id);
    r.soloEnYala = sin(r.soloEnYala, yala.id);
    const motivo = motivoDe(banco, yala);
    // El monto de una transferencia o de un gasto de grupo no se toca: coincide, y la diferencia se ve en el saldo.
    const toma = motivo.deMas !== 0 && !yala.fijo;
    const ajuste = previo?.ajuste_cierre;
    r.coinciden.push({ banco, yala, otroNombre: motivo.otroNombre, enCuotas: false, ...(toma ? { tomaMontoDelBanco: true } : {}), ...(ajuste ? { deshaceAjuste: ajuste } : {}) });
    if (toma) r.saldoYala = redondear(r.saldoYala + banco.monto - yala.monto);
    if (ajuste) {
      // El período anterior se cerró con el saldo del banco, que aún no tenía este cobro: el ajuste lo sacó de Yala. Ahora que el
      // banco lo asentó, los dos empiezan sin contarlo dos veces ni perderlo.
      r.saldoInicial = redondear(r.saldoInicial + yala.monto);
      r.saldoYala = redondear(r.saldoYala + yala.monto);
    } else if (previo) r.saldoBanco = redondear(r.saldoBanco - banco.monto);
    cambia = true;
  }
  for (const p of [...r.posibles]) if (respuestas.get(clave(p)) === "aparte") soltar(p);
  if (cambia) preguntarIguales(r, respuestas);
  r.faltan.sort(porFecha);
  r.soloEnYala.sort((x, y) => cmp(x.dia, y.dia));
  r.coinciden.sort((x, y) => porFecha(x.banco, y.banco));
  return r;
}

/**
 * Ningún cobro se da por nuevo mientras quede libre un registro del mismo monto que la persona no haya descartado para él:
 * se pregunta. Primero los que ya tienen un «Sí» y luego el más cercano.
 */
function preguntarIguales(r: Resultado, respuestas: Respuestas): void {
  for (;;) {
    const libres = [...r.soloEnYala.map((y) => ({ y, previo: false })), ...r.previosLibres.map((y) => ({ y, previo: true }))];
    const orden = (p: ParPosible) => (respuestas.get(claveDePar(p.banco.id, p.yala.id)) === "mismo" ? 0 : 1);
    const [par] = r.faltan
      .flatMap((b) =>
        libres
          .filter(({ y }) => mismoMonto(b.monto, y.monto) && sePuedePreguntar(b, y) && respuestas.get(claveDePar(b.id, y.id)) !== "aparte")
          .map(({ y, previo }): ParPosible => ({ banco: b, yala: y, motivo: motivoDe(b, y), previo })),
      )
      .sort((x, z) => orden(x) - orden(z) || Math.abs(x.motivo.dias) - Math.abs(z.motivo.dias) || x.banco.id - z.banco.id || cmp(x.yala.id, z.yala.id));
    if (!par) break;
    r.faltan = sin(r.faltan, par.banco.id);
    r.soloEnYala = sin(r.soloEnYala, par.yala.id);
    r.previosLibres = sin(r.previosLibres, par.yala.id);
    if (par.previo) r.saldoBanco = redondear(r.saldoBanco - par.banco.monto);
    r.posibles.push(par);
  }
  r.posibles.sort((x, y) => porFecha(x.banco, y.banco));
}

/** Lo contestado en una línea: cuántas preguntas son, cuántas van y cómo quedaron (`ConciliadorModelo.preguntas`). */
export function contarPreguntas(original: Resultado, ahora: Resultado, respuestas: Respuestas): { total: number; contestadas: number; iguales: number; aparte: number } {
  // También los que faltaban: un registro que se suelta puede traerles una pregunta.
  const cobros = new Set([...original.posibles.map((p) => p.banco.id), ...original.faltan.map((f) => f.id)]);
  const dichas = [...respuestas].map(([k, v]) => ({ banco: Number(k.slice(0, k.indexOf("|"))), v })).filter((x) => cobros.has(x.banco));
  const pendientes = new Set(ahora.posibles.map((p) => p.banco.id));
  const iguales = new Set(dichas.filter((x) => x.v === "mismo").map((x) => x.banco));
  const aparte = new Set(dichas.map((x) => x.banco).filter((b) => !iguales.has(b) && !pendientes.has(b)));
  return { total: dichas.length + pendientes.size, contestadas: dichas.length, iguales: iguales.size, aparte: aparte.size };
}

/** Sin la última respuesta que toca a esta línea. */
export function deshacerUltima(original: Resultado, respuestas: Respuestas): Respuestas {
  const cobros = new Set([...original.posibles.map((p) => p.banco.id), ...original.faltan.map((f) => f.id)]);
  const ultima = [...respuestas.keys()].reverse().find((k) => cobros.has(Number(k.slice(0, k.indexOf("|")))));
  const n = new Map(respuestas);
  if (ultima !== undefined) n.delete(ultima);
  return n;
}

// ─── Lo que falta, por día ─────────────────────────────────────────────────────────────────────────────────────

/** Lo que falta agrupado por día, en orden, con el total de cada uno (`ConciliadorLogica.faltasPorDia`). */
export function faltasPorDia(faltan: readonly FilaBanco[]): { dia: Day; filas: FilaBanco[]; total: number }[] {
  const dias = new Map<Day, FilaBanco[]>();
  for (const f of faltan) dias.set(f.dia, [...(dias.get(f.dia) ?? []), f]);
  return [...dias].sort(([a], [b]) => cmp(a, b)).map(([dia, filas]) => ({ dia, filas, total: redondear(suma(filas.map((f) => f.monto))) }));
}

// ─── El aviso de signos de una tarjeta ─────────────────────────────────────────────────────────────────────────

/** Con menos movimientos, unos pagos o devoluciones seguidos ya darían el aviso (`ConciliadorSignosTarjeta`). */
export const SIGNOS_MINIMO = 5;
/** Se avisa por ENCIMA de esta parte de ingresos. */
export const SIGNOS_PARTE = 0.8;

/** «Revisa los signos»: en una tarjeta, casi todo lo leído entró como ingreso, en el documento entero o en una página. */
export function avisaSignos(tarjeta: boolean, paginas: readonly (readonly number[])[]): boolean {
  if (!tarjeta) return false;
  return [paginas.flat(), ...paginas].some((montos) => {
    const conMonto = montos.filter((m) => m !== 0);
    return conMonto.length >= SIGNOS_MINIMO && conMonto.filter((m) => m > 0).length / conMonto.length > SIGNOS_PARTE;
  });
}

// ─── La categoría que se sugiere y el nombre del banco ─────────────────────────────────────────────────────────

const PREFIJOS_DE_PAGO = ["DP*", "IZI*", "SQ *", "PAYPAL *", "MPOS*", "TSP*", "PAY*", "POS ", "PAGO*"];

/** «DP*Starbucks Coffee #123» → «STARBUCKS COFFEE 123» (`MerchantCanonicalizer.canonicalize`): la clave de la memoria. */
export function canonico(crudo: string): string {
  let t = crudo.toUpperCase().trim();
  for (const p of PREFIJOS_DE_PAGO) if (t.startsWith(p)) t = t.slice(p.length);
  return t
    .replace(/[^\p{L}\p{M}\p{N}_\s]/gu, "")
    .replace(/\s+/g, " ")
    .trim();
}

/**
 * La subcategoría que se propone para una fila que falta: la que la persona ya enlazó con ese texto del banco; si no, la del
 * comercio registrado con el mismo nombre; si no, la del más reciente que se le parezca. Solo del lado del monto
 * (`esDelLado`). Se calcula en el navegador: el estado de cuenta no sale de él.
 */
export function sugerirSubcategoria(b: FilaBanco, a: Pick<Analisis, "comercios" | "memoria">, esDelLado: (subcategoria: string) => boolean): string | null {
  const claves = [canonico(b.crudo), canonico(b.nombre)].filter(Boolean);
  const memoria = (a.memoria ?? []).find(([n, s]) => claves.includes(n) && esDelLado(s));
  if (memoria) return memoria[1];
  const comercios = (a.comercios ?? []).filter(([, s]) => esDelLado(s));
  const igual = comercios.find(([n]) => claves.includes(canonico(n)));
  return (igual ?? comercios.find(([n]) => casaConFila(n, b)))?.[1] ?? null;
}

/** Lo elegido en una línea, por el id de la fila del banco (`movidos`, por el del registro). */
export interface Elegido {
  faltan: ReadonlySet<number>;
  corregidos: ReadonlySet<number>;
  /** Cuotas ya registradas que la persona marca igual: suman como una falta. */
  cuotas?: ReadonlySet<number>;
  /** Registros de «solo en Yala» que se van a otra cuenta. */
  movidos?: ReadonlySet<string>;
  /** Las cuotas que entran con su compra completa, y las compras (ya corregidas por la persona) de cada una. */
  completas?: ReadonlySet<number>;
  /** Los gastos que pasan a cuotas. */
  convertidos?: ReadonlySet<number>;
  propuestas?: Record<number, CompraPropuesta>;
}

/** Lo que se le suma al monto de una cuota para tener su compra completa; 0 si entra solo la cuota. */
const deMasDe = (r: Resultado, f: FilaBanco, e: Elegido): number => {
  const p = e.completas?.has(f.id) ? (e.propuestas ?? r.propuestas)[f.id] : undefined;
  return p ? montoEnYala(p) - f.monto : 0;
};
/** Lo que un gasto suma al pasar a cuotas: el interés de las que ya se cobraron. */
const alConvertir = (r: Resultado, e: Elegido) => suma(r.convertibles.filter((c) => e.convertidos?.has(c.banco.id)).map((c) => montoEnYala(c.compra) - c.yala.monto));

/** El saldo con el que Yala terminaría el período según lo elegido. */
export function saldoFinal(r: Resultado, e: Elegido): number {
  return redondear(
    r.saldoYala +
      suma(r.faltan.filter((f) => e.faltan.has(f.id)).map((f) => f.monto + deMasDe(r, f, e))) +
      suma(r.cuotasRegistradas.filter((c) => e.cuotas?.has(c.banco.id)).map((c) => c.banco.monto)) +
      suma(r.montoDistinto.filter((m) => e.corregidos.has(m.banco.id)).map(diferencia)) -
      suma(r.soloEnYala.filter((y) => e.movidos?.has(y.id)).map((y) => y.monto)) +
      alConvertir(r, e),
  );
}

/** El saldo del banco en el modelo de Yala: una compra completa cuenta entera aunque el banco solo haya cobrado una cuota. */
export const saldoDelBanco = (r: Resultado, e: Elegido): number => redondear(r.saldoBanco + suma(r.faltan.map((f) => deMasDe(r, f, e))) + alConvertir(r, e));

// ─── Las dos monedas ───────────────────────────────────────────────────────────────────────────────────────────

/** Una línea de la cuenta: la principal o una línea en otra divisa. */
export interface Linea {
  id: string;
  moneda: string;
}

export interface Reparto {
  porLinea: Map<string, FilaBanco[]>;
  /** Las filas en una moneda que la cuenta no tiene. */
  otraMoneda: FilaBanco[];
}

/** Reparte las filas por moneda. `lineas` empieza por la principal: una fila sin moneda va a ella. */
export function repartir(filas: readonly FilaBanco[], lineas: readonly Linea[]): Reparto {
  const porLinea = new Map<string, FilaBanco[]>(lineas.map((l) => [l.id, []]));
  const principal = lineas[0];
  if (!principal) return { porLinea, otraMoneda: [...filas] };
  const otraMoneda: FilaBanco[] = [];
  for (const f of filas) {
    const moneda = f.moneda?.trim().toUpperCase() ?? "";
    const linea = moneda ? lineas.find((l) => l.moneda.toUpperCase() === moneda) : principal;
    if (linea) porLinea.get(linea.id)!.push(f);
    else otraMoneda.push(f);
  }
  return { porLinea, otraMoneda };
}

export interface EntradaLinea {
  linea: Linea;
  yala: readonly RegistroYala[];
  saldoInicial: number;
  cuotasAnteriores?: readonly RegistroYala[];
  previos?: readonly RegistroYala[];
  contexto?: ContextoDeCuotas;
}

export interface ResultadoLinea {
  linea: Linea;
  resultado: Resultado;
}

/**
 * Una subida contra todas las líneas: un resultado por línea, en el orden de `entradas` (la principal primero). Lo que
 * está en una moneda que la cuenta no tiene va al «otra moneda» de la principal.
 */
export function conciliarLineas(banco: readonly FilaBanco[], entradas: readonly EntradaLinea[], periodo: Periodo, pago: Day | null = null): ResultadoLinea[] {
  const reparto = repartir(
    banco,
    entradas.map((x) => x.linea),
  );
  return entradas.map((entrada, i) => {
    const resultado = conciliar({
      banco: reparto.porLinea.get(entrada.linea.id) ?? [],
      yala: entrada.yala,
      periodo,
      monedaCuenta: entrada.linea.moneda,
      saldoInicial: entrada.saldoInicial,
      cuotasAnteriores: entrada.cuotasAnteriores ?? [],
      pago,
      previos: entrada.previos ?? [],
      ...(entrada.contexto ? { contexto: entrada.contexto } : {}),
    });
    if (i === 0) resultado.otraMoneda.push(...reparto.otraMoneda);
    return { linea: entrada.linea, resultado };
  });
}

// ─── El período ────────────────────────────────────────────────────────────────────────────────────────────────

const diaValido = (d: number | null | undefined): d is number => typeof d === "number" && Number.isInteger(d) && d >= 1 && d <= 28;
const elDia = (mes: Day, d: number): Day => `${mes.slice(0, 7)}-${String(d).padStart(2, "0")}`;

/**
 * El período que contiene `dia`: en una tarjeta con día de corte, el CICLO (del día siguiente al corte anterior hasta el
 * día de corte); sin él, el mes calendario. Como `ConciliadorTarjeta.periodo`.
 */
export function periodoQue(dia: Day, corte: number | null = null): Periodo {
  if (!diaValido(corte)) return { desde: monthStart(dia), hasta: monthEnd(dia) };
  const hasta = Number(dia.slice(8, 10)) <= corte ? elDia(dia, corte) : elDia(addMonths(dia, 1), corte);
  return { desde: addDays(elDia(addMonths(hasta, -1), corte), 1), hasta };
}

/** Si es un ciclo de tarjeta y no un mes calendario: decide si los textos dicen «noviembre» o «21 nov – 20 dic». */
export const esCiclo = (p: Periodo) => !(p.desde === monthStart(p.desde) && p.hasta === monthEnd(p.desde));

/** El último período cerrado: si hoy es día de corte, el ciclo de hoy aún no cerró y se ofrece el anterior. */
export function periodoPorDefecto(hoy: Day, corte: number | null = null): Periodo {
  return periodoQue(addDays(periodoQue(hoy, corte).desde, -1), corte);
}

/** El que va en curso y los doce últimos, del más reciente al más viejo. */
export function periodosElegibles(hoy: Day, corte: number | null = null): Periodo[] {
  const out = [periodoQue(hoy, corte)];
  while (out.length < 13) out.push(periodoQue(addDays(out[out.length - 1]!.desde, -1), corte));
  return out;
}

/** La fecha de pago del ciclo que cierra al final de `p`, o `null` sin día de corte. Un día de pago que no vale es el 1. */
export function pagoDelPeriodo(p: Periodo, corte: number | null, pago: number | null): Day | null {
  if (!diaValido(corte)) return null;
  return cicloDe(corte, diaValido(pago) ? pago : 1, p.hasta)?.pago ?? null;
}

// ─── Lo que se guarda ──────────────────────────────────────────────────────────────────────────────────────────

/** Un lote de `/api/conciliador/aplicar`: faltantes que se crean (`[id, día, monto, nota, índice en subs]`), montos que se corrigen o nombres que se aprenden. */
export interface LoteDeAplicar {
  linea: string;
  crear?: [string, Day, number, string, number][];
  /** Las subcategorías de lo que se crea: cada fila la nombra por su posición (-1, ninguna). */
  subs?: string[];
  corregir?: [string, number][];
  /** `[id, lo que escribe el banco, subcategoría]`: para la próxima vez. */
  aprender?: [string, string, string][];
  /** `[ajuste del cierre anterior, registro que compensaba]`: esa parte del ajuste se deshace. */
  deshacer?: [string, string][];
  /** La compra completa detrás de una cuota: `[id, día, total, nota, índice en subs, cuotas, TEA, primer pago]`. */
  compras?: [string, Day, number, string, number, number, number, Day][];
  /** Un gasto que pasa a cuotas: `[id, cuotas, TEA, primer pago]`. */
  convertir?: [string, number, number, Day][];
  /** `[registro, cuenta]`. */
  mover?: [string, string][];
  /** Lo que se deja para revisar: `[id, día, monto, nota, texto del banco, índice en subs, sus cuotas]`. */
  bandeja?: [string, Day, number, string, string, number, [number, number, Day] | null][];
  /** El ajuste de saldo del cierre: `[id, día, monto, nota]`. */
  ajustar?: [string, Day, number, string];
}

/** Las filas que caben en un lote: el Worker no acepta cuerpos de más de 4 KB. */
export const APLICAR_MAX_FILAS = 25;
export const APLICAR_MAX_BYTES = 3_800;
const NOTA_MAX = 120;

const bytes = (v: unknown) => new TextEncoder().encode(JSON.stringify(v)).length;

/** La nota de un faltante: el texto del banco, de una línea y hasta 120 caracteres. */
export const notaDe = (b: FilaBanco) => [...(b.crudo || b.nombre).replace(/[\p{Cc}]/gu, " ").replace(/\s+/g, " ").trim()].slice(0, NOTA_MAX).join("");

/** Parte `filas` en lotes de hasta 25 y bajo el tope de bytes. */
function partir<T>(filas: readonly T[], armar: (filas: T[]) => LoteDeAplicar): LoteDeAplicar[] {
  const out: LoteDeAplicar[] = [];
  let actual: T[] = [];
  for (const f of filas) {
    if (actual.length > 0 && (actual.length >= APLICAR_MAX_FILAS || bytes(armar([...actual, f])) > APLICAR_MAX_BYTES)) {
      out.push(armar(actual));
      actual = [];
    }
    actual.push(f);
  }
  if (actual.length > 0) out.push(armar(actual));
  return out;
}

/**
 * Los lotes de una línea: primero lo que se crea, después lo que se corrige, los ajustes que se deshacen y al final los nombres
 * que se aprenden, cada uno en lotes de hasta 25 filas y bajo el tope de bytes. `ids` da el id de cada faltante (lo pone la página una vez, para que
 * reintentar no duplique), `subcategoria`, la elegida para cada uno, y `nota`, su nombre.
 */
export function lotesDeAplicar(
  linea: string,
  crear: readonly FilaBanco[],
  corregir: readonly Pick<MontoDistinto, "banco" | "yala">[],
  ids: (b: FilaBanco) => string,
  subcategoria: (b: FilaBanco) => string | null = () => null,
  aprender: readonly [string, string, string][] = [],
  deshacer: readonly [string, string][] = [],
  nota: (b: FilaBanco) => string = notaDe,
): LoteDeAplicar[] {
  return [
    ...partir(crear, (filas) => {
      const subs = subsDe(filas, subcategoria);
      return { linea, crear: filas.map((b) => [ids(b), b.dia, b.monto, nota(b), subs.indexOf(subcategoria(b) ?? "")]), ...(subs.length > 0 ? { subs } : {}) };
    }),
    ...partir(corregir, (filas) => ({ linea, corregir: filas.map((m) => [m.yala.id, m.banco.monto]) })),
    ...partir(deshacer, (filas) => ({ linea, deshacer: [...filas] })),
    ...partir(aprender, (filas) => ({ linea, aprender: [...filas] })),
  ];
}

const subsDe = (filas: readonly FilaBanco[], subcategoria: (b: FilaBanco) => string | null) => [...new Set(filas.map(subcategoria).filter((x): x is string => !!x))];
const terminosDe = (c: CompraPropuesta): [number, number, Day] => [c.cuotas, c.tea, c.primerPago];

/**
 * Los lotes de lo demás que la persona decidió (YAL-868): los registros que se mueven y los gastos que pasan a cuotas se guardan
 * siempre; de lo marcado, `compras` son las que se registran completas y `bandeja`, lo que se deja para revisar (con su compra, si la
 * lleva).
 */
export function lotesDeCuotasYBandeja(
  linea: string,
  o: {
    mover: readonly [string, string][];
    convertir: readonly Convertible[];
    compras: readonly FilaBanco[];
    bandeja: readonly FilaBanco[];
    compraDe: (b: FilaBanco) => CompraPropuesta | undefined;
    ids: (b: FilaBanco) => string;
    subcategoria: (b: FilaBanco) => string | null;
    nota: (b: FilaBanco) => string;
  },
): LoteDeAplicar[] {
  const crudo = (b: FilaBanco) => [...b.crudo].slice(0, 300).join("");
  return [
    ...partir(o.mover, (filas) => ({ linea, mover: [...filas] })),
    ...partir(o.convertir, (filas) => ({ linea, convertir: filas.map((c) => [c.yala.id, ...terminosDe(c.compra)]) })),
    ...partir(
      o.compras.flatMap((b) => {
        const c = o.compraDe(b);
        return c ? [{ b, c }] : [];
      }),
      (filas) => {
        const subs = subsDe(filas.map((x) => x.b), o.subcategoria);
        return { linea, compras: filas.map(({ b, c }) => [o.ids(b), c.fecha, c.monto, o.nota(b), subs.indexOf(o.subcategoria(b) ?? ""), ...terminosDe(c)]), ...(subs.length > 0 ? { subs } : {}) };
      },
    ),
    ...partir(o.bandeja, (filas) => {
      const subs = subsDe(filas, o.subcategoria);
      return {
        linea,
        bandeja: filas.map((b) => {
          const c = o.compraDe(b);
          return [o.ids(b), c?.fecha ?? b.dia, c ? -c.monto : b.monto, o.nota(b), crudo(b), subs.indexOf(o.subcategoria(b) ?? ""), c ? terminosDe(c) : null];
        }),
        ...(subs.length > 0 ? { subs } : {}),
      };
    }),
  ];
}
