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

/** La tolerancia de monto: la de la Bandeja para decir «ya lo tienes» (`InboxDuplicateCheck`). */
export const TOLERANCIA_MONTO = 0.01;
/** Por debajo de medio céntimo, dos saldos son el mismo. */
export const TOLERANCIA_SALDO = 0.005;
/** Días que Yala puede ir por delante del banco (el banco asienta la compra uno o dos días después). */
export const DIAS_YALA_ANTES = 2;
/** Días que Yala puede ir por detrás del banco. */
export const DIAS_YALA_DESPUES = 1;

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
}


// ─── Salida ────────────────────────────────────────────────────────────────────────────────────────────────────

export interface Pareja {
  banco: FilaBanco;
  yala: RegistroYala;
  /** El mismo pago con otro nombre (el banco usa la razón social). */
  otroNombre: boolean;
  /** Una compra en cuotas de Yala con su cuota del banco: el monto no es el mismo y no hay nada que corregir. */
  enCuotas: boolean;
}

/** Una cuota del banco de una compra en cuotas que Yala ya tiene entera: registrarla la contaría dos veces. */
export interface CuotaRegistrada {
  banco: FilaBanco;
  compra: RegistroYala;
  /** Qué cuota es (1…n), si se supo. */
  numero: number | null;
  de: number;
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
export const comparados = (r: Resultado) => r.coinciden.length + r.montoDistinto.length + r.faltan.length + r.cuotasRegistradas.length;
export const cuadra = (a: number, b: number) => Math.abs(a - b) < TOLERANCIA_SALDO;
export const cuadraSinCambios = (r: Resultado) => r.faltan.length === 0 && r.montoDistinto.length === 0 && r.soloEnYala.length === 0 && cuadra(r.saldoYala, r.saldoBanco);

// ─── Piezas ────────────────────────────────────────────────────────────────────────────────────────────────────

export const mismoMonto = (a: number, b: number) => Math.abs(a - b) <= TOLERANCIA_MONTO + 1e-9;

const enDias = (d: Day) => Date.UTC(Number(d.slice(0, 4)), Number(d.slice(5, 7)) - 1, Number(d.slice(8, 10))) / 86_400_000;

/** Días de Yala menos el banco, si están dentro de la ventana; `null` si no. */
export function distanciaEnDias(banco: Day, yala: Day): number | null {
  const dias = Math.round(enDias(yala) - enDias(banco));
  return dias >= -DIAS_YALA_ANTES && dias <= DIAS_YALA_DESPUES ? dias : null;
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
  const crudo = marcaDeCuota(b.crudo);
  if (crudo && crudo.numero !== null) return crudo;
  return marcaDeCuota(b.nombre) ?? crudo;
}

/**
 * Qué cuota de `compra` es la fila, o `undefined` si no lo es: un cargo, del número de cuotas que dice el banco, con el
 * monto de esa cuota en el plan de Yala. El número es el del texto; sin él, el que toca en el pago del ciclo; sin pago,
 * cualquiera cuyo monto case (`null`).
 */
export function numeroDeCuota(b: FilaBanco, compra: RegistroYala, marca: MarcaDeCuota, pago: Day | null): number | null | undefined {
  const t = compra.cuotas;
  if (b.monto >= 0 || !t) return undefined;
  const p = plan(t.monto, t.tea, t.cuotas);
  if (!p) return undefined;
  if (marca.de !== null && marca.de !== t.cuotas) return undefined;
  const numero = marca.numero ?? (pago ? cuotaDelPago(t, pago) : null);
  if (numero !== null) {
    const fila = p.filas[numero - 1];
    return fila && mismoMonto(-b.monto, fila.cuota) ? numero : undefined;
  }
  return p.filas.some((f) => mismoMonto(-b.monto, f.cuota)) ? null : undefined;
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
    saldoInicial: e.saldoInicial,
    saldoBanco: 0,
    saldoYala: 0,
  };
  const pago = e.pago ?? null;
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
  const hayCuotas = comprasDelPeriodo.length > 0 || anteriores.length > 0;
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
    // Pasada de cuotas: cada fila con «CUOTA», con la compra cuyo plan da ese monto en esa cuota.
    const compraUsada = new Set<string>();
    const candidatas = [...comprasDelPeriodo, ...anteriores];
    const conMarca = delBanco.filter((b) => marcas.has(b.id)).sort(porFecha);
    for (const b of conMarca) {
      const marca = marcas.get(b.id)!;
      const opciones: [RegistroYala, number | null][] = [];
      for (const compra of candidatas) {
        if (compraUsada.has(compra.id)) continue;
        const n = numeroDeCuota(b, compra, marca, pago);
        if (n !== undefined) opciones.push([compra, n]);
      }
      const elegida = elegir(opciones, b);
      if (!elegida || !elegida[0].cuotas) continue;
      const [compra, numero] = elegida;
      compraUsada.add(compra.id);
      bancoUsado.add(b.id);
      if (comprasDelPeriodo.some((c) => c.id === compra.id) && !yalaUsado.has(compra.id)) {
        yalaUsado.add(compra.id);
        enCuotas.set(b.id, compra.monto);
        r.coinciden.push({ banco: b, yala: compra, otroNombre: !casaConFila(compra.nombre, b), enCuotas: true });
      } else {
        r.cuotasRegistradas.push({ banco: b, compra, numero, de: compra.cuotas!.cuotas });
      }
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
      enCuotas.set(b.id, compra.monto);
      r.coinciden.push({ banco: b, yala: compra, otroNombre: false, enCuotas: true });
    }

    // Las filas con «CUOTA» que no son de ninguna compra en cuotas se comparan como cualquier otra.
    mismoMontoYFecha(delBanco.filter((b) => marcas.has(b.id)));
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
    e.saldoInicial + suma(delBanco.filter((b) => !fuera.has(b.id)).map((b) => enCuotas.get(b.id) ?? b.monto)) + suma(r.comprasEnCuotasSinFila.map((y) => y.monto)),
  );
  r.saldoYala = redondear(e.saldoInicial + suma(deYala.map((y) => y.monto)));
  return r;
}

/**
 * El saldo con el que Yala terminaría el período según lo marcado: suma lo que falta y se registra y cambia los montos que
 * se corrigen. Las cuotas ya registradas que la persona marca igual (salen desmarcadas) suman como una falta.
 */
export function saldoFinal(r: Resultado, marcadas: { faltan: ReadonlySet<number>; corregidos: ReadonlySet<number>; cuotas?: ReadonlySet<number> }): number {
  const cuotas = marcadas.cuotas ?? new Set<number>();
  return redondear(
    r.saldoYala +
      suma(r.faltan.filter((f) => marcadas.faltan.has(f.id)).map((f) => f.monto)) +
      suma(r.cuotasRegistradas.filter((c) => cuotas.has(c.banco.id)).map((c) => c.banco.monto)) +
      suma(r.montoDistinto.filter((m) => marcadas.corregidos.has(m.banco.id)).map(diferencia)),
  );
}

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

/** Un lote de `/api/conciliador/aplicar`: faltantes que se crean (`[id, día, monto, nota]`) o montos que se corrigen. */
export interface LoteDeAplicar {
  linea: string;
  crear?: [string, Day, number, string][];
  corregir?: [string, number][];
}

/** Las filas que caben en un lote: el Worker no acepta cuerpos de más de 4 KB. */
export const APLICAR_MAX_FILAS = 25;
export const APLICAR_MAX_BYTES = 3_800;
const NOTA_MAX = 120;

const bytes = (v: unknown) => new TextEncoder().encode(JSON.stringify(v)).length;

/** La nota de un faltante: el texto del banco, de una línea y hasta 120 caracteres. */
export const notaDe = (b: FilaBanco) => [...(b.crudo || b.nombre).replace(/[\p{Cc}]/gu, " ").replace(/\s+/g, " ").trim()].slice(0, NOTA_MAX).join("");

/**
 * Los lotes de una línea: primero lo que se crea y después lo que se corrige, cada uno en lotes de hasta 25 filas y bajo
 * el tope de bytes. `ids` da el id de cada faltante (lo pone la página una vez, para que reintentar no duplique).
 */
export function lotesDeAplicar(linea: string, crear: readonly FilaBanco[], corregir: readonly MontoDistinto[], ids: (b: FilaBanco) => string): LoteDeAplicar[] {
  const out: LoteDeAplicar[] = [];
  const partir = <T>(filas: readonly T[], clave: "crear" | "corregir") => {
    let actual: T[] = [];
    for (const f of filas) {
      const prueba = { linea, [clave]: [...actual, f] };
      if (actual.length > 0 && (actual.length >= APLICAR_MAX_FILAS || bytes(prueba) > APLICAR_MAX_BYTES)) {
        out.push({ linea, [clave]: actual });
        actual = [];
      }
      actual.push(f);
    }
    if (actual.length > 0) out.push({ linea, [clave]: actual });
  };
  partir(
    crear.map((b): [string, Day, number, string] => [ids(b), b.dia, b.monto, notaDe(b)]),
    "crear",
  );
  partir(
    corregir.map((m): [string, number] => [m.yala.id, m.banco.monto]),
    "corregir",
  );
  return out;
}
