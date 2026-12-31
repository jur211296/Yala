/** CTA-03, 05, 06, 07 y 08 en el Worker: lo que `analizar` da de más y lo que `aplicar` guarda. */
import { describe, expect, it } from "vitest";
import type { Analisis, FilaBanco } from "../../src/client/app/conciliadorMotor";
import { APLICAR_MAX_BYTES, conciliarLineas, lotesDeAplicar, lotesDeCuotasYBandeja, notaDe } from "../../src/client/app/conciliadorMotor";
import type { FakeSupabase, TestUser } from "../fakes";
import { d1, montar, plano, post, type Llamada } from "../lote-web-conciliador-cuentas-grupos/montaje";

const AHORA = 1_800_000_000_000; // 15-ene-2027: la sesión de las pruebas empieza ahí
const cta = (n: number) => `aaaaaaaa-0000-4000-8000-00000000000${n}`;
const cat = (n: number) => `bbbbbbbb-0000-4000-8000-00000000000${n}`;
const sub = (n: number) => `cccccccc-0000-4000-8000-00000000000${n}`;
const id = (n: number) => `dddddddd-0000-4000-8000-${String(n).padStart(12, "0")}`;
const [VISA, BCP, EFECTIVO, AHORROS, DOLARES, VIEJA] = [1, 2, 3, 4, 5, 6].map(cta) as [string, string, string, string, string, string];

const sembrar = (sb: FakeSupabase, ana: TestUser) => {
  sb.seed("user_preferences", ana, [["defaultCurrencyCode", "PEN"], ["timeZoneIdentifier", "America/Lima"]].map(([key, value]) => ({ key, value })) as never);
  const c = (sync_id: string, name: string, type: string, mas: object = {}) => ({ sync_id, name, currency_code: "PEN", type, is_archived: false, is_system_account: false, parent_account_id: null, ...mas });
  sb.seed("accounts", ana, [c(VISA, "Visa", "Tarjeta de crédito"), c(BCP, "BCP", "Cuenta bancaria"), c(EFECTIVO, "Efectivo", "Efectivo"), c(AHORROS, "Ahorros", "Cuenta de ahorros"), c(DOLARES, "Dólares", "Cuenta bancaria", { currency_code: "USD" }), c(VIEJA, "Vieja", "Cuenta bancaria", { is_archived: true })] as never);
  sb.seed("categories", ana, [{ sync_id: cat(1), name: "Comida", is_income: false }, { sync_id: cat(2), name: "Ingresos", is_income: true }, { sync_id: cat(3), name: "Sistema", is_income: false }] as never);
  sb.seed("subcategories", ana, [{ sync_id: sub(1), name: "Supermercado", category_ref: cat(1) }, { sync_id: sub(2), name: "Sueldo", category_ref: cat(2) }, { sync_id: sub(3), name: "Ajuste de saldo", category_ref: cat(3) }] as never);
  const tx = (n: number, cuenta: string, dia: string, amount: number, note: string, mas: object = {}) => ({ sync_id: id(n), account_ref: cuenta, date: `${dia}T17:00:00.000Z`, local_day: dia, amount, note, currency_code: "PEN", created_at: `${dia}T18:00:00.000Z`, ...mas });
  sb.seed("tx_items", ana, [
    tx(1, VISA, "2026-08-01", 10, "Saldo inicial", { balance_adjustment_type: "initial_balance" }),
    tx(2, VISA, "2026-09-09", -600, "Ripley", { subcategory_ref: sub(1) }),
    tx(3, VISA, "2026-10-09", -1200, "Oechsle", { installment_count: 6, installment_annual_rate: 0.35, installment_first_due_date: "2026-10-10T05:00:00.000Z" }),
    tx(4, VISA, "2026-11-09", -1200, "Saga", { subcategory_ref: sub(1) }),
    tx(5, VISA, "2026-11-10", -12, "Interés de Oechsle", { meta_ref: `cuotaInteres:${Date.parse("2026-10-09T18:00:00.000Z")}:2` }),
    tx(6, BCP, "2026-11-20", -30, "Almuerzo con Luis"),
    tx(7, BCP, "2026-11-21", -40, "Pago a la tarjeta", { balance_adjustment_type: "transfer", transfer_pair_id: id(99) }),
    tx(8, EFECTIVO, "2026-11-22", -8, "Ya movido"),
  ] as never);
};
const abrir = (responder?: (l: Llamada) => Response | undefined) => montar({ ahoraMs: AHORA, db: d1(), sembrar, ...(responder ? { responder } : {}) });
const analizar = async (cuenta: string, responder?: (l: Llamada) => Response | undefined) => (await (await post((await abrir(responder)).browser, "/api/conciliador/analizar", { cuenta, periodo: "2026-11-10" })).json()) as Analisis;
const aplicar = async (cuerpo: object, responder?: (l: Llamada) => Response | undefined) => {
  const { browser, llamadas } = await abrir(responder);
  const r = await post(browser, "/api/conciliador/aplicar", cuerpo);
  return { status: r.status, body: (await r.json()) as Record<string, unknown>, llamadas };
};
const sinFuncion = () => Response.json({ code: "PGRST202", message: "no existe" }, { status: 404 });

describe("analizar", () => {
  it("en una tarjeta da el historial, desde cuándo hay registros, el último ajuste y de qué compra es cada interés", async () => {
    const [l] = (await analizar(VISA)).lineas;
    expect(l!.contexto).toMatchObject({ propone: true, cuentaDesde: "2026-08-01", ultimoAjuste: "2026-08-01", historial: [{ id: id(2), monto: -600 }] });
    expect(l!.registros.find((x) => x.id === id(5))!.interes).toEqual({ compra: id(3), numero: 2 });
    // El ejemplo del ticket, de punta a punta con lo que da el Worker.
    const saga: FilaBanco = { id: 1, dia: "2026-11-10", monto: -200, nombre: "Saga", crudo: "SAGA CUOTA 01/06", moneda: null };
    const [r] = conciliarLineas([saga], [{ linea: { id: VISA, moneda: "PEN" }, yala: l!.registros, saldoInicial: l!.saldo_inicial, cuotasAnteriores: l!.anteriores, contexto: l!.contexto! }], { desde: "2026-11-01", hasta: "2026-11-30" });
    expect(r!.resultado.convertibles).toMatchObject([{ yala: { id: id(4) }, compra: { cuotas: 6, monto: 1200 } }]);
  });

  it("los destinos son las cuentas activas de la misma moneda, el efectivo primero; en una cuenta no hay cuotas", async () => {
    const a = await analizar(BCP);
    expect(a.lineas[0]!.destinos!.map(([, n]) => n)).toEqual(["Efectivo", "Ahorros", "Visa"]);
    expect(a.lineas[0]!.contexto).toBeUndefined();
  });

  it("«A la Bandeja» se ofrece solo con web9_21 en la nube", async () => {
    expect((await analizar(BCP, (l) => (l.fn === "web_statement_draft_ready" ? sinFuncion() : undefined))).bandeja).toBe(false);
    expect((await analizar(BCP, (l) => (l.fn === "web_statement_draft_ready" ? Response.json({ ready: true }) : undefined))).bandeja).toBe(true);
  });
});

describe("aplicar", () => {
  it("un gasto pasa a cuotas: solo cambian sus tres columnas", async () => {
    const { body, llamadas } = await aplicar({ linea: VISA, convertir: [[id(4), 6, 0, "2026-11-10"], [id(3), 6, 0.35, "2026-10-10"], [id(2), 0.5, 0, "x"]].slice(0, 2) });
    expect(body).toMatchObject({ convertidos: 2, errores: 0 });
    expect(llamadas.map((l) => [l.fn, l.args.p_sync_id, plano(l.args.p_fields)])).toEqual([["web_upsert_tx_item", id(4), { installment_count: 6, installment_annual_rate: null, installment_first_due_date: "2026-11-10T05:00:00.000Z" }]]);
  });

  it("la compra completa entra con su fecha, su total y sus cuotas", async () => {
    const { body, llamadas } = await aplicar({ linea: VISA, subs: [sub(1)], compras: [[id(50), "2026-09-09", 1200, "Oechsle", 0, 6, 0.35, "2026-09-30"]] });
    expect(body).toMatchObject({ creados: 1, errores: 0 });
    expect(plano(llamadas[0]!.args.p_fields)).toMatchObject({ amount: "-1200.0000", local_day: "2026-09-09", note: "Oechsle", subcategory_ref: sub(1), account_ref: VISA, installment_count: 6, installment_first_due_date: "2026-09-30T05:00:00.000Z" });
    const mal = await aplicar({ linea: BCP, subs: [sub(1)], compras: [[id(50), "2026-09-09", 1200, "Oechsle", 0, 6, 0, "2026-09-30"]] });
    expect(mal.body.resultados).toMatchObject([{ estado: "error", campo: "cuenta" }]);
  });

  it("mover: a una cuenta activa de la misma moneda; una transferencia no, y reintentar no falla", async () => {
    const { body, llamadas } = await aplicar({ linea: BCP, mover: [[id(6), EFECTIVO], [id(7), EFECTIVO], [id(8), EFECTIVO]] });
    expect(body).toMatchObject({ movidos: 2, errores: 1, resultados: [{ id: id(6), estado: "movido" }, { id: id(7), campo: "tipo" }, { id: id(8), estado: "movido" }] });
    expect(llamadas.map((l) => plano(l.args.p_fields))).toEqual([{ account_ref: EFECTIVO }]);
    for (const destino of [DOLARES, VIEJA, BCP]) expect((await aplicar({ linea: BCP, mover: [[id(6), destino]] })).body.resultados).toMatchObject([{ campo: "destino" }]);
  });

  it("a la Bandeja: con origen «Estado de cuenta», sin exigir categoría y con las cuotas de una compra", async () => {
    const { body, llamadas } = await aplicar({ linea: VISA, subs: [sub(1)], bandeja: [[id(60), "2026-11-14", -22, "Tambo", "TAMBO MIRAFLORES", -1, null], [id(61), "2026-09-09", -1200, "Oechsle", "OECHSLE CUOTA 03/06", 0, [6, 0.35, "2026-09-30"]]] });
    expect(body).toMatchObject({ en_bandeja: 2, errores: 0 });
    expect(llamadas.map((l) => [l.fn, l.args.p_sync_id])).toEqual([["web_new_statement_draft", id(60)], ["web_new_statement_draft", id(61)]]);
    expect(llamadas[0]!.args.p_cols).toMatchObject({ source_type_raw: "bankStatement", amount: "-22.0000", note: "Tambo", evidence: "TAMBO MIRAFLORES", account_ref: VISA, subcategory_ref: null, needs_user_input: ["subcategory"] });
    expect(llamadas[1]!.args.p_cols).toMatchObject({ evidence: "OECHSLE CUOTA 03/06\ncuotas:6:0.35:2026-09-30", subcategory_ref: sub(1), needs_user_input: [] });
  });

  it("ajustar al cierre: −S/ 5.00 el último día del período, a mediodía, como ajuste de saldo", async () => {
    const { body, llamadas } = await aplicar({ linea: BCP, ajustar: [id(70), "2026-11-30", -5, "Ajuste de saldo - 30 nov 2026"] });
    expect(body).toMatchObject({ ajustado: true, errores: 0 });
    expect([llamadas[0]!.fn, llamadas[0]!.args.p_type]).toEqual(["web_import_special", "adjustment"]);
    expect(plano(llamadas[0]!.args.p_fields)).toMatchObject({ amount: "-5.0000", date: "2026-11-30T17:00:00.000Z", local_day: "2026-11-30", subcategory_ref: sub(3), account_ref: BCP });
  });

  it("si la nube aún no puede, se dice y no se finge", async () => {
    const r = await aplicar({ linea: BCP, bandeja: [[id(60), "2026-11-14", -22, "Tambo", "TAMBO", -1, null]] }, (l) => (l.fn === "web_new_statement_draft" ? sinFuncion() : undefined));
    expect([r.status >= 400, r.body.error]).toEqual([true, "escritura_apagada"]);
  });

  it("un lote mal hecho es 400", async () => {
    for (const mal of [{ compras: [[id(1), "2026-11-10", 100, "x", 0, 6, 0, "2026-11-10"]] }, { convertir: [[id(4), 1, 0, "2026-11-10"]] }, { convertir: [[id(4), 6, 11, "2026-11-10"]] }, { mover: [[id(6)]] }, { bandeja: [[id(60), "2026-11-14", 0, "x", "x", -1, null]] }, { ajustar: [id(70), "2026-11-31", -5, "x"] }]) {
      expect((await aplicar({ linea: VISA, ...mal })).status, JSON.stringify(mal)).toBe(400);
    }
  });
});

describe("una lectura que falla no es «no hay»", () => {
  /** La nube contesta `r` a lo que pida `columna` de los registros. */
  const conFallo = async (columna: string, r: () => Response) => {
    const { browser, supabase } = await abrir();
    const suyo = supabase.fetcher;
    (supabase as { fetcher: typeof suyo }).fetcher = async (input, init) => (decodeURIComponent(input instanceof Request ? input.url : String(input)).includes(columna) ? r() : suyo(input, init));
    return post(browser, "/api/conciliador/analizar", { cuenta: VISA, periodo: "2026-11-10" });
  };
  const caida = () => Response.json({ message: "fuera de servicio" }, { status: 503 });

  it.each(["installment_count=not.is.null", "meta_ref=not.is.null", "credit_card_statement_day"])("si se cae la lectura de %s, no se concilia a medias: propondría de más", async (columna) => {
    expect((await conFallo(columna, caida)).status).toBeGreaterThanOrEqual(500);
  });

  it("si la nube aún no tiene las cuotas, se concilia sin proponerlas", async () => {
    const r = await conFallo("installment_count", () => Response.json({ code: "42703", message: "column does not exist" }, { status: 400 }));
    expect(r.status).toBe(200);
    expect(((await r.json()) as Analisis).lineas[0]!.contexto).toMatchObject({ propone: false });
  });
});

describe("los lotes de la página", () => {
  const f = (n: number, monto = -10): FilaBanco => ({ id: n, dia: "2026-11-10", monto, nombre: `Comercio ${n}`, crudo: `COMERCIO NUMERO ${n} LIMA PERU ${"X".repeat(120)}`, moneda: null });

  it("el nombre que edita la persona es la nota; cada lote cabe en 4 KB", () => {
    const [lote] = lotesDeAplicar(BCP, [f(1)], [], () => id(1), () => sub(1), [], [], () => "Bodega de Rosa");
    expect(lote!.crear).toEqual([[id(1), "2026-11-10", -10, "Bodega de Rosa", 0]]);
    const muchas = Array.from({ length: 60 }, (_, i) => f(i));
    const lotes = lotesDeCuotasYBandeja(BCP, { mover: [], convertir: [], compras: [], bandeja: muchas, compraDe: () => undefined, ids: (b) => id(b.id), subcategoria: () => null, nota: notaDe });
    expect(lotes.flatMap((l) => l.bandeja!)).toHaveLength(60);
    for (const l of lotes) expect(new TextEncoder().encode(JSON.stringify(l)).length).toBeLessThanOrEqual(APLICAR_MAX_BYTES);
  });
});
