/**
 * Una parte del saldo inicial de una tarjeta, en cuotas (PAGO-65). Port de `SaldoInicialEnCuotasService` (iPhone); las cuentas y lo
 * anotado, en `lecturas/saldoEnCuotas.ts`.
 *
 * - `POST /api/cuotas/saldo/guardar` con `tarjeta` pasa `monto` del saldo inicial a una parte de `cuotas` cuotas, con la próxima
 *   el día `proxima`. Con `id` cambia esa parte, y la diferencia vuelve al saldo inicial o sale de él.
 * - `POST /api/cuotas/saldo/devolver` devuelve la parte `id` entera al saldo inicial.
 *
 * Lo que debes no cambia. El saldo y sus partes se escriben juntos con `web_split_initial_balance` (web9_34), que compara lo que
 * sumaban y lo que suman: si el iPhone se adelantó, `conflicto` y no escribe nada. Sin ella aplicada, `escritura_apagada`.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { num } from "../../../shared-core/src/logic/types";
import { loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import { empaquetar } from "./escrituraPersonal";
import { leerTarjeta, TARJETA } from "./escrituraCuotas";
import { claveDe, contexto, grupoMoney, KNOWN_CURRENCIES } from "./escrituraMovimientos";
import { centimos } from "./lecturas/cuotasCalculo";
import { disponible, esParte, identidad, problema, reparto, saldoDeTarjeta, textoDeDescontado, textoDeMarca, type Descontado, type FilaDeSaldo } from "./lecturas/saldoEnCuotas";
import { notasDe } from "./notasDeCuotas";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";
import { NOMBRES_SEMILLA } from "./semillaCategorias";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);
const entrada = (campo: string) => ({ ok: false, error: "invalid", campo }) as const;
/** La próxima cuota, como mucho a cinco años. */
const PROXIMA_MAX_DIAS = 5 * 366;

interface Fila extends FilaDeSaldo {
  account_ref: string | null;
  date: string | null;
  local_day: string | null;
  note: string | null;
  category_ref: string | null;
  subcategory_ref: string | null;
  installment_first_due_date: string | null;
  tag_refs: string[] | null;
  need_override: string | null;
}
const COLS =
  "sync_id,account_ref,date,local_day,amount,currency_code,note,category_ref,subcategory_ref,created_at,meta_ref,balance_adjustment_type,installment_count,installment_first_due_date,tag_refs,need_override";

interface FilaAEscribir {
  id: string;
  kind: "initial" | "part";
  op: "upsert" | "delete" | "promote";
  fields?: Record<string, unknown>;
}

const leerFilas = async (ctx: ToolContext, cuenta: string): Promise<Fila[]> =>
  (await ctx.reader.all<Fila>("tx_items", [["select", COLS], NOT_DELETED, ["account_ref", `eq.${cuenta}`], ["balance_adjustment_type", "in.(initial_balance,adjustment)"], ["order", "sync_id.asc"]])).rows.filter(
    (f) => f.balance_adjustment_type === "initial_balance" || esParte(f),
  );

type Leido = { ok: true; cuenta: string; divisa: string; filas: Fila[] } | Extract<RespuestaDeEscritura, { ok: false }>;

async function leer(ctx: ToolContext, cuenta: string): Promise<Leido> {
  const [tarjeta, filas] = await Promise.all([leerTarjeta(ctx, cuenta), leerFilas(ctx, cuenta)]);
  if (!tarjeta) return { ok: false, error: "not_found" };
  if (tarjeta.type !== TARJETA || tarjeta.is_archived === true || tarjeta.is_system_account === true) return { ok: false, error: "not_allowed" };
  const divisa = (filas[0]?.currency_code ?? tarjeta.currency_code ?? "").toUpperCase();
  return KNOWN_CURRENCIES.has(divisa) ? { ok: true, cuenta, divisa, filas } : entrada("divisa");
}

/** La cuenta de una parte. Un registro que no es una parte no se toca por aquí. */
async function cuentaDeLaParte(ctx: ToolContext, id: string): Promise<{ ok: true; cuenta: string } | Extract<RespuestaDeEscritura, { ok: false }>> {
  const [f] = await ctx.reader.one<Fila>("tx_items", [["select", "sync_id,account_ref,balance_adjustment_type,installment_count"], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  if (!f) return { ok: false, error: "not_found" };
  return f.account_ref && esParte(f) ? { ok: true, cuenta: f.account_ref.toLowerCase() } : { ok: false, error: "not_allowed" };
}

/** Una fila que ocupa el sitio de otra: más nueva que la que sustituye, y con un número que desempata igual en todos los teléfonos. */
const conVersionNueva = (l: Descontado, nowMs: number): Descontado => ({
  ...l,
  version: Math.max(nowMs, l.version + 1),
  desempate: 1 + (crypto.getRandomValues(new Uint32Array(1))[0]! % 0x7ffffffe),
});

const unidades = (centavos: number) => centavos / 100;
/** Un número ya en céntimos, sin el «-0» que daría un saldo que queda en cero. */
const limpio = (v: number) => (v === 0 ? 0 : v);

async function escribir(p: PeticionDeEscritura, cuenta: string, antes: number, despues: number, filas: FilaAEscribir[]): Promise<RespuestaDeEscritura | null> {
  const p_rows = [];
  for (const f of filas) {
    if (!f.fields) {
      p_rows.push(f);
      continue;
    }
    const e = empaquetar("tx_items", f.fields);
    if (!e.ok) return entrada(e.campo);
    p_rows.push({ ...f, fields: e.campos });
  }
  const r = await p.rpc("web_split_initial_balance", { p_account_id: cuenta, p_before: unidades(antes).toFixed(2), p_after: unidades(despues).toFixed(2), p_rows, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? null : r;
}

async function guardar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  if (!p.cuerpo || typeof p.cuerpo !== "object" || Array.isArray(p.cuerpo)) return entrada("cuerpo");
  const b = p.cuerpo as Record<string, unknown>;
  const ctx = p.lector;
  const parteId = b.id === undefined || b.id === null ? null : uuid(b.id);
  if (b.id !== undefined && b.id !== null && !parteId) return entrada("id");
  let cuenta = parteId ? null : uuid(b.tarjeta);
  if (parteId) {
    const r = await cuentaDeLaParte(ctx, parteId);
    if (!r.ok) return r;
    cuenta = r.cuenta;
  }
  if (!cuenta) return entrada("tarjeta");
  const { monto, cuotas, proxima } = b;
  if (typeof monto !== "number") return entrada("monto");
  if (typeof cuotas !== "number") return entrada("cuotas");
  if (typeof proxima !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(proxima) || Number.isNaN(Date.parse(proxima)) || new Date(proxima).toISOString().slice(0, 10) !== proxima) return entrada("proxima");

  const leido = await leer(ctx, cuenta);
  if (!leido.ok) return leido;
  const { divisa, filas } = leido;
  const s = saldoDeTarjeta(filas, cuenta);
  // Con dos saldos iniciales no se sabe de cuál descontar: el iPhone los funde al abrirse.
  if (!s) return { ok: false, error: "conflict" };
  const parte = parteId ? filas.find((f) => f.sync_id.toLowerCase() === parteId && esParte(f)) : null;
  if (parteId && !parte) return { ok: false, error: "not_found" };
  if (!parte && !s.saldo) return { ok: false, error: "not_found" };
  const c = await contexto(ctx, p.nowMs, [divisa]);
  const proximaDeAntes = parte?.installment_first_due_date ? dayInZone(parte.installment_first_due_date, c.tz) : null;
  if (proxima !== proximaDeAntes && (proxima < c.hoy || proxima > addDays(c.hoy, PROXIMA_MAX_DIAS))) return entrada("proxima");
  const saldoAhora = unidades(s.centavos);
  const parteAhora = num(parte?.amount) ?? 0;
  const mal = problema(monto, cuotas, disponible(saldoAhora, parteAhora));
  if (mal) return entrada(mal);
  const queda = reparto(saldoAhora, parteAhora, monto);

  const origen = (s.saldo ?? parte)!;
  const date = origen.date!;
  const book = await loadRates(ctx, claveDe(date));
  const dinero = (importe: number) => grupoMoney(limpio(importe), divisa, c.preferida, date, book);
  const lista = s.lista;
  const enCuotas = { installment_count: cuotas, installment_first_due_date: zonedDayStartUtc(proxima as Day, c.tz).toISOString() };
  const creado = new Date(p.nowMs).toISOString();
  const escritas: FilaAEscribir[] = [];
  const id = parte?.sync_id ?? crypto.randomUUID();

  if (parte) {
    const sube = centimos(Math.abs(queda.parte)) - centimos(Math.abs(parteAhora));
    const { clave, centavos } = identidad(parte, cuenta);
    const cambiaMonto = sube !== 0;
    if (cambiaMonto) lista.partes.set(clave, (lista.partes.get(clave) ?? 0) + sube);
    escritas.push({ id, kind: "part", op: "upsert", fields: { ...enCuotas, ...(cambiaMonto ? { ...dinero(queda.parte), meta_ref: textoDeMarca({ cuenta, clave, centavos: centavos + sube }) } : {}) } });
  } else {
    const marca = { cuenta, clave: crypto.randomUUID().slice(0, 8).toUpperCase(), centavos: centimos(Math.abs(queda.parte)) };
    lista.partes.set(marca.clave, marca.centavos);
    escritas.push({
      id,
      kind: "part",
      op: "upsert",
      fields: {
        date,
        local_day: origen.local_day,
        ...dinero(queda.parte),
        currency_code: divisa,
        note: notasDe(b.idioma).saldoEnCuotas,
        category_ref: origen.category_ref,
        subcategory_ref: origen.subcategory_ref,
        account_ref: cuenta,
        created_at: creado,
        ...enCuotas,
        meta_ref: textoDeMarca(marca),
      },
    });
  }
  if (s.saldo) {
    // La lista viaja siempre con el importe: por separado, otro teléfono podría quedarse con una y el otro.
    if (s.porDescontar !== null || centimos(num(s.saldo.amount) ?? 0) !== centimos(queda.saldoInicial)) {
      escritas.push({ id: s.saldo.sync_id, kind: "initial", op: "upsert", fields: { ...dinero(queda.saldoInicial), meta_ref: textoDeDescontado(lista) } });
    }
  } else if (centimos(queda.saldoInicial) !== 0) {
    // El saldo inicial se borró: lo que sale de la parte vuelve a uno nuevo, o lo que debes cambiaría.
    escritas.push({
      id: crypto.randomUUID(),
      kind: "initial",
      op: "upsert",
      fields: {
        date,
        local_day: origen.local_day,
        ...dinero(queda.saldoInicial),
        currency_code: divisa,
        note: notaDelSaldo(b.idioma),
        category_ref: origen.category_ref,
        subcategory_ref: origen.subcategory_ref,
        account_ref: cuenta,
        created_at: creado,
        meta_ref: textoDeDescontado(conVersionNueva({ ...lista, edicion: Math.max(p.nowMs, lista.edicion + 1) }, p.nowMs)),
      },
    });
  }
  const suma = filas.reduce((n, f) => n + centimos(num(f.amount) ?? 0), 0);
  const fallo = await escribir(p, cuenta, suma, suma + (s.porDescontar ?? 0), escritas);
  return fallo ?? { ok: true, status: parte ? 200 : 201, body: { id, creada: !parte, saldo_inicial: limpio(queda.saldoInicial), en_cuotas: Math.abs(queda.parte) } };
}

const notaDelSaldo = (idioma: unknown): string =>
  (typeof idioma === "string" && Object.hasOwn(NOMBRES_SEMILLA, idioma) ? NOMBRES_SEMILLA[idioma]?.["account.initialBalanceNote"] : undefined) ?? NOMBRES_SEMILLA.es!["account.initialBalanceNote"]!;

async function devolver(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = p.cuerpo as { id?: unknown; idioma?: unknown } | null;
  const id = uuid(b?.id);
  if (!id) return entrada("id");
  const ctx = p.lector;
  const de = await cuentaDeLaParte(ctx, id);
  if (!de.ok) return de;
  const { cuenta } = de;
  const leido = await leer(ctx, cuenta);
  if (!leido.ok) return leido;
  const { divisa, filas } = leido;
  const s = saldoDeTarjeta(filas, cuenta);
  if (!s) return { ok: false, error: "conflict" };
  const parte = filas.find((f) => f.sync_id.toLowerCase() === id && esParte(f));
  if (!parte) return { ok: false, error: "not_found" };
  const suma = filas.reduce((n, f) => n + centimos(num(f.amount) ?? 0), 0);
  const { saldo } = s;
  let escritas: FilaAEscribir[];
  let queda = centimos(num(parte.amount) ?? 0);
  if (saldo) {
    queda += s.centavos;
    const { clave } = identidad(parte, cuenta);
    s.lista.partes.delete(clave);
    s.lista.devueltas.add(clave);
    const c = await contexto(ctx, p.nowMs, [divisa]);
    // Otra fila en su lugar, que recuerda lo devuelto: si otro teléfono guarda después sin conexión, no se pierde de la deuda.
    escritas = [
      { id: parte.sync_id, kind: "part", op: "delete" },
      { id: saldo.sync_id, kind: "initial", op: "delete" },
      {
        id: crypto.randomUUID(),
        kind: "initial",
        op: "upsert",
        fields: {
          date: saldo.date,
          local_day: saldo.local_day,
          ...grupoMoney(unidades(queda), divisa, c.preferida, saldo.date!, await loadRates(ctx, claveDe(saldo.date!))),
          currency_code: divisa,
          note: saldo.note,
          category_ref: saldo.category_ref,
          subcategory_ref: saldo.subcategory_ref,
          account_ref: cuenta,
          ...(saldo.tag_refs?.length ? { tag_refs: saldo.tag_refs } : {}),
          ...(saldo.need_override ? { need_override: saldo.need_override } : {}),
          // La tarjeta sigue apuntada desde el mismo día: el estado de cuenta lo mira.
          created_at: saldo.created_at,
          meta_ref: textoDeDescontado(conVersionNueva(s.lista, p.nowMs)),
        },
      },
    ];
  } else {
    // Sin saldo inicial, la parte pasa a serlo.
    escritas = [{ id: parte.sync_id, kind: "part", op: "promote", fields: { note: notaDelSaldo(b?.idioma), installment_count: null, installment_annual_rate: null, installment_first_due_date: null, meta_ref: null } }];
  }
  const fallo = await escribir(p, cuenta, suma, suma + (s.porDescontar ?? 0), escritas);
  return fallo ?? { ok: true, status: 200, body: { id, devuelta: true, saldo_inicial: unidades(queda) } };
}

export const GUARDAR_SALDO_EN_CUOTAS: RutaDeEscritura = { escribir: guardar };
export const DEVOLVER_SALDO_EN_CUOTAS: RutaDeEscritura = { escribir: devolver };
