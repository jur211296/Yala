/**
 * El conciliador de estados de cuenta (paridad web 2/9).
 *
 * El motor (`client/app/conciliadorMotor.ts`, port de `ConciliadorMotor` y `ConciliadorTarjeta`): una cuenta bancaria, una
 * tarjeta en dos monedas con una sola subida, las cuotas que ya están registradas (sin duplicarlas), el período por ciclo
 * y los lotes bajo el tope de 4 KB del Worker.
 *
 * La lectura (`client/app/estadoDeCuentaPdf.ts`): PDFs hechos aquí, comprimidos como los de un banco, con fuente simple y
 * con fuente `Type0` y su `ToUnicode`; las columnas CARGO / ABONO / SALDO y S/ / US$; el texto pegado; y lo que no se
 * puede leer (cifrado, escaneado, otra cosa).
 *
 * Y las dos rutas de punta a punta por `app.ts` (`worker/conciliador.ts`): analizar (el ciclo, las líneas, el saldo de
 * antes y las compras en cuotas) y aplicar (crear los faltantes con `web_upsert_tx_item` y corregir montos con el grupo
 * `money` entero). La nube es el Supabase falso de `fakes.ts`; las funciones de web6_01 se imitan.
 */
import { describe, expect, it } from "vitest";
import {
  APLICAR_MAX_BYTES,
  APLICAR_MAX_FILAS,
  conciliar,
  conciliarLineas,
  cuadra,
  esCiclo,
  lotesDeAplicar,
  marcaDeCuota,
  nombresCasan,
  pagoDelPeriodo,
  periodoPorDefecto,
  periodoQue,
  periodosElegibles,
  saldoFinal,
  type Analisis,
  type FilaBanco,
  type RegistroYala,
} from "../../src/client/app/conciliadorMotor";
import { leerMonto, leerMovimientos, leerPdf, lineasDeTexto, PdfIlegible } from "../../src/client/app/estadoDeCuentaPdf";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK, type TestUser } from "../fakes";

const fila = (id: number, dia: string, monto: number, crudo: string, moneda: string | null = null): FilaBanco => ({ id, dia, monto, nombre: crudo, crudo, moneda });

// ─── El motor ──────────────────────────────────────────────────────────────────────────────────────────────────

describe("conciliación bancaria", () => {
  const periodo = { desde: "2026-11-01", hasta: "2026-11-30" };
  const yala: RegistroYala[] = [
    { id: "y1", dia: "2026-11-03", monto: -125.4, nombre: "Plaza Vea" },
    { id: "y2", dia: "2026-11-07", monto: -44.9, nombre: "Netflix" },
    { id: "y3", dia: "2026-11-10", monto: -80, nombre: "Luz del Sur" },
    { id: "y4", dia: "2026-11-15", monto: -12, nombre: "Café" },
    { id: "y5", dia: "2026-11-20", monto: 50, nombre: "", ajuste: true },
    { id: "y6", dia: "2026-11-25", monto: -300, nombre: "Pago tarjeta" },
  ];
  const banco = [
    fila(0, "2026-11-04", -125.4, "PLAZA VEA SAN ISIDRO"),
    fila(1, "2026-11-08", -44.9, "NETFLIX.COM"),
    fila(2, "2026-11-10", -82.3, "LUZ DEL SUR RECIBO"),
    fila(3, "2026-11-12", 3500, "HABERES EMPRESA SAC"),
    fila(4, "2026-11-25", -300, "TRANSF BCP A VISA"),
    fila(5, "2026-11-28", -15, "UBER TRIP"),
    fila(6, "2026-12-02", -20, "FUERA DEL MES"),
    fila(7, "2026-11-09", -5, "EN DOLARES", "USD"),
  ];
  const r = conciliar({ banco, yala, periodo, monedaCuenta: "PEN", saldoInicial: 1000 });

  it("mismo monto con Yala hasta 2 días antes o 1 después; otro nombre si no se parecen", () => {
    expect(r.coinciden.map((p) => [p.banco.id, p.yala.id, p.otroNombre])).toEqual([
      [0, "y1", false],
      [1, "y2", false],
      // Una transferencia se empareja (el pago a la tarjeta); un ajuste, no.
      [4, "y6", true],
    ]);
  });

  it("monto distinto, faltan, solo en Yala y lo que no entra", () => {
    expect(r.montoDistinto.map((m) => [m.banco.id, m.yala.id])).toEqual([[2, "y3"]]);
    expect(r.faltan.map((f) => f.id)).toEqual([3, 5]);
    expect(r.soloEnYala.map((y) => y.id)).toEqual(["y4"]);
    expect(r.fueraDelPeriodo.map((f) => f.id)).toEqual([6]);
    expect(r.otraMoneda.map((f) => f.id)).toEqual([7]);
  });

  it("los saldos: el ajuste cuenta en Yala; lo marcado y corregido mueve el final", () => {
    expect(r.saldoYala).toBe(487.7);
    expect(r.saldoBanco).toBe(3932.4);
    expect(saldoFinal(r, { faltan: new Set([3, 5]), corregidos: new Set([2]) })).toBe(3970.4);
    expect(saldoFinal(r, { faltan: new Set(), corregidos: new Set() })).toBe(487.7);
  });

  it("fuera de la ventana de días no empareja, aunque el monto sea el mismo", () => {
    const x = conciliar({ banco: [fila(0, "2026-11-10", -10, "A")], yala: [{ id: "y", dia: "2026-11-12", monto: -10, nombre: "A" }], periodo, monedaCuenta: "PEN", saldoInicial: 0 });
    expect(x.coinciden).toEqual([]);
    expect(x.faltan).toHaveLength(1);
    expect(nombresCasan("Café Tambo", "TAMBO+ MIRAFLORES")).toBe(true);
    expect(nombresCasan("Bus", "BUSES")).toBe(false);
  });
});

describe("tarjeta en dos monedas, una sola subida", () => {
  const periodo = { desde: "2026-11-21", hasta: "2026-12-20" };
  const resultados = conciliarLineas(
    [
      fila(0, "2026-12-02", -89.9, "WONG BENAVIDES", "PEN"),
      fila(1, "2026-12-03", -25, "AMAZON MKTPLACE", "USD"),
      fila(2, "2026-12-05", -10.99, "SPOTIFY", "USD"),
      fila(3, "2026-12-06", -50, "TAXI", null),
      fila(4, "2026-12-07", -9, "EN EUROS", "EUR"),
    ],
    [
      { linea: { id: "pen", moneda: "PEN" }, yala: [{ id: "a", dia: "2026-12-01", monto: -89.9, nombre: "Wong" }], saldoInicial: -100 },
      { linea: { id: "usd", moneda: "USD" }, yala: [{ id: "b", dia: "2026-12-03", monto: -25, nombre: "Amazon" }], saldoInicial: 0 },
    ],
    periodo,
  );

  it("cada moneda con su línea; sin moneda, a la principal; otra moneda, aparte en la principal", () => {
    const [pen, usd] = resultados.map((x) => x.resultado);
    expect(resultados.map((x) => x.linea.id)).toEqual(["pen", "usd"]);
    expect(pen!.coinciden.map((p) => p.yala.id)).toEqual(["a"]);
    expect(pen!.faltan.map((f) => f.id)).toEqual([3]);
    expect(pen!.otraMoneda.map((f) => f.id)).toEqual([4]);
    expect(usd!.coinciden.map((p) => p.yala.id)).toEqual(["b"]);
    expect(usd!.faltan.map((f) => f.id)).toEqual([2]);
    expect(usd!.otraMoneda).toEqual([]);
  });

  it("cada línea con su saldo", () => {
    const [pen, usd] = resultados.map((x) => x.resultado);
    expect([pen!.saldoYala, pen!.saldoBanco]).toEqual([-189.9, -239.9]);
    expect([usd!.saldoYala, usd!.saldoBanco]).toEqual([-25, -35.99]);
    expect(cuadra(saldoFinal(usd!, { faltan: new Set([2]), corregidos: new Set() }), usd!.saldoBanco)).toBe(true);
  });
});

describe("cuotas ya registradas", () => {
  const periodo = { desde: "2026-11-21", hasta: "2026-12-20" };
  const pago = "2027-01-05";
  const anterior: RegistroYala = { id: "c1", dia: "2026-11-10", monto: -600, nombre: "Saga Falabella", cuotas: { monto: 600, cuotas: 6, tea: 0, primerPago: "2026-12-05" } };
  const delPeriodo: RegistroYala = { id: "c2", dia: "2026-12-01", monto: -1200, nombre: "Hiraoka TV", cuotas: { monto: 1200, cuotas: 12, tea: 0, primerPago: "2027-01-05" } };
  const sinFila: RegistroYala = { id: "c3", dia: "2026-12-02", monto: -300, nombre: "Ripley", cuotas: { monto: 300, cuotas: 3, tea: 0, primerPago: "2027-02-05" } };
  const r = conciliar({
    banco: [fila(0, "2026-11-25", -100, "CUOTA 02/06 SAGA FALABELLA"), fila(1, "2026-12-01", -100, "HIRAOKA CUOTA 01/12"), fila(2, "2026-12-03", -77, "CUOTA 03/06 OTRA TIENDA")],
    yala: [delPeriodo, sinFila],
    periodo,
    monedaCuenta: "PEN",
    saldoInicial: -600,
    cuotasAnteriores: [anterior],
    pago,
  });

  it("la cuota de una compra de antes sale como ya registrada (desmarcada), no como falta", () => {
    expect(r.cuotasRegistradas.map((c) => [c.banco.id, c.compra.id, c.numero, c.de])).toEqual([[0, "c1", 2, 6]]);
    expect(r.faltan.map((f) => f.id)).toEqual([2]);
  });

  it("la cuota de una compra del período es su pareja «en cuotas»; la que aún no llega no es «solo en Yala»", () => {
    expect(r.coinciden.map((p) => [p.banco.id, p.yala.id, p.enCuotas])).toEqual([[1, "c2", true]]);
    expect(r.comprasEnCuotasSinFila.map((y) => y.id)).toEqual(["c3"]);
    expect(r.soloEnYala).toEqual([]);
  });

  it("el saldo, en el modelo de Yala: la compra entera; la cuota ya registrada no suma; marcarla igual sí", () => {
    expect(r.saldoYala).toBe(-2100);
    expect(r.saldoBanco).toBe(-2177);
    expect(saldoFinal(r, { faltan: new Set([2]), corregidos: new Set() })).toBe(-2177);
    expect(saldoFinal(r, { faltan: new Set([2]), corregidos: new Set(), cuotas: new Set([0]) })).toBe(-2277);
  });

  it("sin el número en el texto, la cuota que toca en el pago del ciclo", () => {
    const x = conciliar({ banco: [fila(0, "2026-11-25", -100, "SAGA FALABELLA CUOTA")], yala: [], periodo, monedaCuenta: "PEN", saldoInicial: 0, cuotasAnteriores: [anterior], pago });
    expect(x.cuotasRegistradas.map((c) => c.numero)).toEqual([2]);
  });

  it("sin compras en cuotas en juego, una fila con «CUOTA» se compara como cualquier otra", () => {
    const x = conciliar({ banco: [fila(0, "2026-12-01", -100, "CUOTA 02/06 TIENDA")], yala: [{ id: "n", dia: "2026-12-01", monto: -100, nombre: "Tienda" }], periodo, monedaCuenta: "PEN", saldoInicial: 0 });
    expect(x.coinciden.map((p) => p.yala.id)).toEqual(["n"]);
  });

  it("el texto de una cuota", () => {
    expect(marcaDeCuota("CUOTA 02/06")).toEqual({ numero: 2, de: 6 });
    expect(marcaDeCuota("cuota 2 de 6")).toEqual({ numero: 2, de: 6 });
    expect(marcaDeCuota("CTA 3-12 RIPLEY")).toEqual({ numero: 3, de: 12 });
    expect(marcaDeCuota("CUO 1 OF 3")).toEqual({ numero: 1, de: 3 });
    expect(marcaDeCuota("CUOTAS")).toEqual({ numero: null, de: null });
    expect(marcaDeCuota("PAGO CTA CTE")).toBeNull();
    expect(marcaDeCuota("12/05 COMPRA")).toBeNull();
    expect(marcaDeCuota("CUOTA 7/6")).toEqual({ numero: null, de: null });
  });
});

describe("el período", () => {
  it("por ciclo con día de corte: del día siguiente al corte anterior hasta el corte", () => {
    expect(periodoQue("2026-12-18", 20)).toEqual({ desde: "2026-11-21", hasta: "2026-12-20" });
    expect(periodoQue("2026-12-20", 20)).toEqual({ desde: "2026-11-21", hasta: "2026-12-20" });
    expect(periodoQue("2026-12-21", 20)).toEqual({ desde: "2026-12-21", hasta: "2027-01-20" });
    expect(periodoQue("2027-03-01", 28)).toEqual({ desde: "2027-03-01", hasta: "2027-03-28" });
    expect(esCiclo(periodoQue("2027-03-01", 28))).toBe(true);
    expect(periodoQue("2026-02-10", null)).toEqual({ desde: "2026-02-01", hasta: "2026-02-28" });
    expect(esCiclo(periodoQue("2026-02-10", null))).toBe(false);
  });

  it("el que se ofrece es el último cerrado; el día de corte, el anterior", () => {
    expect(periodoPorDefecto("2026-12-20", 20)).toEqual({ desde: "2026-10-21", hasta: "2026-11-20" });
    expect(periodoPorDefecto("2026-12-21", 20)).toEqual({ desde: "2026-11-21", hasta: "2026-12-20" });
    expect(periodoPorDefecto("2027-01-15", null)).toEqual({ desde: "2026-12-01", hasta: "2026-12-31" });
    const todos = periodosElegibles("2027-01-15", 20);
    expect(todos).toHaveLength(13);
    expect(todos[0]).toEqual({ desde: "2026-12-21", hasta: "2027-01-20" });
    expect(todos[12]).toEqual({ desde: "2025-12-21", hasta: "2026-01-20" });
  });

  it("la fecha de pago del ciclo", () => {
    expect(pagoDelPeriodo({ desde: "2026-11-21", hasta: "2026-12-20" }, 20, 5)).toBe("2027-01-05");
    expect(pagoDelPeriodo({ desde: "2026-11-21", hasta: "2026-12-20" }, 20, 25)).toBe("2026-12-25");
    expect(pagoDelPeriodo({ desde: "2026-11-01", hasta: "2026-11-30" }, null, 5)).toBeNull();
  });
});

describe("los lotes de lo que se guarda", () => {
  it("hasta 25 filas y bajo el tope de bytes; lo que se crea antes que lo que se corrige; el id es el de la página", () => {
    const largo = "X".repeat(200);
    const faltan = Array.from({ length: 60 }, (_, i) => fila(i, "2026-11-10", -i - 1, `${largo} ${i}`));
    const ids = new Map<number, string>();
    const idDe = (b: FilaBanco) => ids.get(b.id) ?? (ids.set(b.id, `00000000-0000-4000-8000-${String(b.id).padStart(12, "0")}`), ids.get(b.id)!);
    const lotes = lotesDeAplicar("L", faltan, [{ banco: fila(99, "2026-11-10", -5, "X"), yala: { id: "y", dia: "2026-11-10", monto: -4, nombre: "X" } }], idDe);
    for (const l of lotes) {
      expect((l.crear?.length ?? 0) + (l.corregir?.length ?? 0)).toBeLessThanOrEqual(APLICAR_MAX_FILAS);
      expect(new TextEncoder().encode(JSON.stringify(l)).length).toBeLessThanOrEqual(APLICAR_MAX_BYTES);
    }
    expect(lotes.flatMap((l) => l.crear ?? []).map((c) => c[0])).toEqual(faltan.map(idDe));
    // La nota se corta en 120 caracteres.
    expect(lotes[0]!.crear![0]![3]).toHaveLength(120);
    expect(lotes[lotes.length - 1]).toEqual({ linea: "L", corregir: [["y", -5]] });
  });
});

// ─── La lectura ────────────────────────────────────────────────────────────────────────────────────────────────

const bytesDe = (s: string) => Uint8Array.from(s, (c) => c.charCodeAt(0));

async function comprimir(s: string): Promise<Uint8Array> {
  return new Uint8Array(await new Response(new Blob([bytesDe(s)]).stream().pipeThrough(new CompressionStream("deflate"))).arrayBuffer());
}

/** Un PDF con estos objetos (el 1 es el catálogo), con sus flujos comprimidos. */
async function hacerPdf(objetos: (string | { dic: string; flujo: string })[]): Promise<Uint8Array> {
  const partes: Uint8Array[] = [bytesDe("%PDF-1.7\n%\xe2\xe3\xcf\xd3\n")];
  for (const [i, o] of objetos.entries()) {
    if (typeof o === "string") partes.push(bytesDe(`${i + 1} 0 obj\n${o}\nendobj\n`));
    else {
      const datos = await comprimir(o.flujo);
      partes.push(bytesDe(`${i + 1} 0 obj\n<< ${o.dic} /Filter /FlateDecode /Length ${datos.length} >>\nstream\n`), datos, bytesDe("\nendstream\nendobj\n"));
    }
  }
  partes.push(bytesDe(`trailer\n<< /Root 1 0 R /Size ${objetos.length + 1} >>\n%%EOF\n`));
  const out = new Uint8Array(partes.reduce((a, p) => a + p.length, 0));
  let o = 0;
  for (const p of partes) {
    out.set(p, o);
    o += p.length;
  }
  return out;
}

const en = (x: number, y: number, t: string) => `1 0 0 1 ${x} ${y} Tm (${t}) Tj`;
const hex = (t: string) => `<${[...t].map((c) => c.charCodeAt(0).toString(16).padStart(4, "0")).join("")}>`;

/** El estado de una cuenta de ahorros: cabecera de columnas, saldo anterior, un cargo y un abono (con `TJ`). */
const PAGINA_CUENTA = [
  "BT /F1 9 Tf",
  en(40, 760, "ESTADO DE CUENTA DE AHORROS"),
  en(40, 700, "FECHA"),
  en(100, 700, "DESCRIPCION"),
  en(330, 700, "CARGO"),
  en(400, 700, "ABONO"),
  en(470, 700, "SALDO"),
  en(100, 680, "SALDO ANTERIOR"),
  en(470, 680, "1,000.00"),
  en(40, 660, "03/11"),
  "1 0 0 1 100 660 Tm [(PLAZA) -250 (VEA SAN ISIDRO)] TJ",
  en(330, 660, "125.40"),
  en(470, 660, "874.60"),
  en(40, 640, "05/11"),
  en(100, 640, "HABERES EMPRESA SAC"),
  en(400, 640, "3,500.00"),
  en(470, 640, "4,374.60"),
  en(40, 600, "TOTAL CARGOS"),
  en(330, 600, "125.40"),
  "ET",
].join("\n");

/** Una tarjeta en S/ y US$ con fuente `Type0`: las columnas dicen la moneda; lo escrito negativo es un pago. */
const PAGINA_TARJETA = [
  "BT /F2 9 Tf",
  `1 0 0 1 40 700 Tm ${hex("FECHA")} Tj`,
  `1 0 0 1 100 700 Tm ${hex("DESCRIPCION")} Tj`,
  `1 0 0 1 380 700 Tm ${hex("S/")} Tj`,
  `1 0 0 1 460 700 Tm ${hex("US$")} Tj`,
  `1 0 0 1 40 680 Tm ${hex("28NOV 29NOV WONG BENAVIDES")} Tj`,
  `1 0 0 1 380 680 Tm ${hex("89.90")} Tj`,
  `1 0 0 1 40 660 Tm ${hex("03DIC SPOTIFY P1234567")} Tj`,
  `1 0 0 1 460 660 Tm ${hex("10.99")} Tj`,
  `1 0 0 1 40 640 Tm ${hex("05DIC PAGO BANCA MOVIL")} Tj`,
  `1 0 0 1 380 640 Tm ${hex("500.00-")} Tj`,
  `1 0 0 1 40 620 Tm ${hex("06DIC SAGA FALABELLA CUOTA 02/06")} Tj`,
  `1 0 0 1 380 620 Tm ${hex("100.00")} Tj`,
  "ET",
].join("\n");

const CMAP = "/CIDInit /ProcSet findresource begin 12 dict begin begincmap 1 begincodespacerange <0000> <FFFF> endcodespacerange 1 beginbfrange <0020> <007E> <0020> endbfrange endcmap end end";

async function pdfDeDosPaginas(): Promise<Uint8Array> {
  return hacerPdf([
    "<< /Type /Catalog /Pages 2 0 R >>",
    "<< /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 /Resources << /Font << /F1 5 0 R /F2 6 0 R >> >> >>",
    "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 9 0 R >>",
    "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 10 0 R >>",
    "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>",
    "<< /Type /Font /Subtype /Type0 /BaseFont /Arial /Encoding /Identity-H /DescendantFonts [7 0 R] /ToUnicode 8 0 R >>",
    "<< /Type /Font /Subtype /CIDFontType2 /BaseFont /Arial /DW 500 >>",
    { dic: "", flujo: CMAP },
    { dic: "", flujo: PAGINA_CUENTA },
    { dic: "", flujo: PAGINA_TARJETA },
  ]);
}

describe("leer el PDF", () => {
  it("las líneas y sus celdas, de arriba abajo, en las dos fuentes", async () => {
    const [cuenta, tarjeta] = await leerPdf(await pdfDeDosPaginas());
    expect(cuenta!.map((l) => l.map((c) => c.texto))).toEqual([
      ["ESTADO DE CUENTA DE AHORROS"],
      ["FECHA", "DESCRIPCION", "CARGO", "ABONO", "SALDO"],
      ["SALDO ANTERIOR", "1,000.00"],
      ["03/11", "PLAZA VEA SAN ISIDRO", "125.40", "874.60"],
      ["05/11", "HABERES EMPRESA SAC", "3,500.00", "4,374.60"],
      ["TOTAL CARGOS", "125.40"],
    ]);
    expect(tarjeta![1]!.map((c) => c.texto)).toEqual(["28NOV 29NOV WONG BENAVIDES", "89.90"]);
  });

  it("los movimientos de una cuenta: el signo por la columna; saldos y totales fuera", async () => {
    const [cuenta] = await leerPdf(await pdfDeDosPaginas());
    const { filas } = leerMovimientos([cuenta!], { periodo: { desde: "2026-11-01", hasta: "2026-11-30" }, tarjeta: false });
    expect(filas.map((f) => [f.dia, f.monto, f.crudo, f.moneda])).toEqual([
      ["2026-11-03", -125.4, "PLAZA VEA SAN ISIDRO", null],
      ["2026-11-05", 3500, "HABERES EMPRESA SAC", null],
    ]);
    expect(filas[0]!.nombre).toBe("Plaza Vea San Isidro");
  });

  it("una tarjeta en dos monedas: la moneda por la columna, la fecha de proceso fuera, el pago en positivo", async () => {
    const [, tarjeta] = await leerPdf(await pdfDeDosPaginas());
    const { filas, monedas } = leerMovimientos([tarjeta!], { periodo: { desde: "2026-11-21", hasta: "2026-12-20" }, tarjeta: true });
    expect(filas.map((f) => [f.dia, f.monto, f.crudo, f.moneda])).toEqual([
      ["2026-11-28", -89.9, "WONG BENAVIDES", "PEN"],
      ["2026-12-03", -10.99, "SPOTIFY P1234567", "USD"],
      ["2026-12-05", 500, "PAGO BANCA MOVIL", "PEN"],
      ["2026-12-06", -100, "SAGA FALABELLA CUOTA 02/06", "PEN"],
    ]);
    expect(monedas.sort()).toEqual(["PEN", "USD"]);
  });

  it("lo que no se puede leer lo dice", async () => {
    const motivo = async (b: Uint8Array) => leerPdf(b).then(() => "leído", (e: unknown) => (e instanceof PdfIlegible ? e.motivo : "otro"));
    expect(await motivo(bytesDe("no soy un pdf"))).toBe("no_es_pdf");
    expect(await motivo(bytesDe("%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\ntrailer\n<< /Root 1 0 R /Encrypt 5 0 R >>\n%%EOF"))).toBe("cifrado_raro");
    const escaneado = await hacerPdf([
      "<< /Type /Catalog /Pages 2 0 R >>",
      "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
      "<< /Type /Page /Parent 2 0 R /Contents 4 0 R >>",
      { dic: "", flujo: "q 595 0 0 842 0 0 cm /Im1 Do Q 0 0 10 10 re f" },
    ]);
    expect(await motivo(escaneado)).toBe("sin_texto");
  });
});

describe("el texto pegado y los montos", () => {
  it("una tarjeta copiada del PDF: lo escrito en positivo es consumo; «-», «CR» y «PAGO», abono", () => {
    const texto = [
      "FECHA   DESCRIPCION                 MONTO",
      "02/12   RAPPI*RAPPIPRIME 99887766   45.90",
      "04/12   DEVOLUCION RIPLEY           30.00",
      "05/12   ABONO EN LINEA              250.00 CR",
      "07/12   TOTTUS LA MOLINA            (12.50)",
      "SALDO ANTERIOR                      1,200.00",
    ].join("\n");
    const { filas } = leerMovimientos([lineasDeTexto(texto)], { periodo: { desde: "2026-11-21", hasta: "2026-12-20" }, tarjeta: true });
    expect(filas.map((f) => [f.dia, f.monto, f.nombre])).toEqual([
      ["2026-12-02", -45.9, "Rappi Rappiprime"],
      ["2026-12-04", 30, "Devolucion Ripley"],
      ["2026-12-05", 250, "Abono En Linea"],
      ["2026-12-07", 12.5, "Tottus La Molina"],
    ]);
  });

  it("una cuenta sin columnas: el saldo de la línea anterior dice el signo", () => {
    const texto = ["SALDO ANTERIOR  1,000.00", "03-11-2026  COMPRA POS WONG  50.00  950.00", "04-11-2026  TRANSFERENCIA  200.00  1,150.00"].join("\n");
    const { filas } = leerMovimientos([lineasDeTexto(texto)], { periodo: { desde: "2026-11-01", hasta: "2026-11-30" }, tarjeta: false });
    expect(filas.map((f) => [f.dia, f.monto])).toEqual([
      ["2026-11-03", -50],
      ["2026-11-04", 200],
    ]);
  });

  it("los montos de cada banco", () => {
    expect(leerMonto("1,234.56")).toMatchObject({ valor: 1234.56, negativo: false });
    expect(leerMonto("1.234,56-")).toMatchObject({ valor: 1234.56, negativo: true });
    expect(leerMonto("S/ 12.00")).toMatchObject({ valor: 12, moneda: "PEN" });
    expect(leerMonto("US$ 5.00 CR")).toMatchObject({ valor: 5, moneda: "USD", credito: true });
    expect(leerMonto("(45.90)")).toMatchObject({ valor: 45.9, negativo: true });
    expect(leerMonto("1.234")).toMatchObject({ valor: 1234 });
    // Una referencia o un año no son montos.
    expect(leerMonto("2026")).toBeNull();
    expect(leerMonto("12345678")).toBeNull();
  });
});

// ─── Las rutas, de punta a punta ────────────────────────────────────────────────────────────────────────────────

type Llamada = { fn: string; args: Record<string, unknown> };

/** El reloj de la sesión: 15-ene-2027 a las 08:00 UTC, en Lima las 03:00 del mismo día. */
const AHORA_MS = 1_800_000_000_000;
const VISA = "aaaaaaaa-0000-4000-8000-000000000001";
const VISA_USD = "aaaaaaaa-0000-4000-8000-000000000002";
const AHORROS = "aaaaaaaa-0000-4000-8000-000000000003";
const ARCHIVADA = "aaaaaaaa-0000-4000-8000-000000000004";
const GRUPOS = "aaaaaaaa-0000-4000-8000-000000000005";
const SUB_ROPA = "cccccccc-0000-4000-8000-000000000001";
const CAT_ROPA = "bbbbbbbb-0000-4000-8000-000000000001";
const TX = (n: number) => `dddddddd-0000-4000-8000-${String(n).padStart(12, "0")}`;

function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  sb.seed("accounts", ana, [
    { sync_id: VISA, name: "Visa BCP", currency_code: "PEN", type: "Tarjeta de crédito", is_archived: false, credit_card_statement_day: 20, credit_card_payment_day: 5 },
    { sync_id: VISA_USD, name: "Visa BCP US$", currency_code: "USD", type: "Tarjeta de crédito", is_archived: false, parent_account_id: VISA },
    { sync_id: AHORROS, name: "Ahorros", currency_code: "PEN", type: "Cuenta de ahorros", is_archived: false },
    { sync_id: ARCHIVADA, name: "Vieja", currency_code: "PEN", is_archived: true },
    { sync_id: GRUPOS, name: "Grupos", currency_code: "PEN", is_archived: false, is_system_account: true },
  ]);
  sb.seed("categories", ana, [{ sync_id: CAT_ROPA, name: "Ropa", is_income: false }]);
  sb.seed("subcategories", ana, [{ sync_id: SUB_ROPA, name: "Tiendas", category_ref: CAT_ROPA }]);
  sb.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2026-12-01", base: "USD", rates: { USD: 1, PEN: 3.75 }, timestamp: "2026-12-01T06:00:00Z" }]);
  sb.seed("tx_items", ana, [
    // Antes del ciclo: una compra en 6 cuotas (su cuota 2 llega en el estado del ciclo 21 nov – 20 dic) y un consumo.
    { sync_id: TX(1), date: "2026-11-10T17:00:00.000Z", local_day: "2026-11-10", amount: -600, currency_code: "PEN", note: "Saga Falabella", account_ref: VISA, installment_count: 6, installment_annual_rate: 0, installment_first_due_date: "2026-12-05T17:00:00.000Z" },
    { sync_id: TX(2), date: "2026-11-15T17:00:00.000Z", local_day: "2026-11-15", amount: -40, currency_code: "PEN", note: null, subcategory_ref: SUB_ROPA, account_ref: VISA },
    // En el ciclo.
    { sync_id: TX(3), date: "2026-11-27T17:00:00.000Z", local_day: "2026-11-27", amount: -89.9, currency_code: "PEN", note: "Wong", account_ref: VISA },
    { sync_id: TX(4), date: "2026-12-05T17:00:00.000Z", local_day: "2026-12-05", amount: 500, currency_code: "PEN", note: "Pago tarjeta", account_ref: VISA, transfer_pair_id: "pp-1", balance_adjustment_type: "transfer" },
    { sync_id: TX(5), date: "2026-12-10T17:00:00.000Z", local_day: "2026-12-10", amount: -20, currency_code: "PEN", note: "Uber", account_ref: VISA },
    { sync_id: TX(6), date: "2026-12-11T17:00:00.000Z", local_day: "2026-12-11", amount: 15, currency_code: "PEN", note: "Ajuste", account_ref: VISA, balance_adjustment_type: "adjustment" },
    { sync_id: TX(7), date: "2026-12-03T17:00:00.000Z", local_day: "2026-12-03", amount: -10.99, currency_code: "USD", note: "Spotify", account_ref: VISA_USD },
    // Después del ciclo: no entra.
    { sync_id: TX(8), date: "2026-12-22T17:00:00.000Z", local_day: "2026-12-22", amount: -5, currency_code: "PEN", note: "Después", account_ref: VISA },
    // La cuenta de ahorros, en diciembre.
    { sync_id: TX(9), date: "2026-12-03T17:00:00.000Z", local_day: "2026-12-03", amount: -125.4, currency_code: "PEN", note: "Plaza Vea", account_ref: AHORROS },
    { sync_id: TX(10), date: "2026-11-30T17:00:00.000Z", local_day: "2026-11-30", amount: 1000, currency_code: "PEN", note: null, account_ref: AHORROS, balance_adjustment_type: "initial_balance" },
  ]);
}

async function montar(responder?: (l: Llamada, n: number) => Response | undefined, ajustar?: (sb: FakeSupabase) => void, sinColumna?: string) {
  const supabase = await FakeSupabase.create();
  const env = makeEnv();
  const clock = { now: AHORA_MS / 1000 };
  supabase.now = () => clock.now;
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const l = { fn, args: JSON.parse(String(init?.body)) as Record<string, unknown> };
      llamadas.push(l);
      const propia = responder?.(l, llamadas.length);
      if (propia) return propia;
      return Response.json({ op: "upsert", sync_id: l.args.p_sync_id, hlc: l.args.p_row_hlc, noop: false, created: true });
    }
    // La nube aún no tiene esa columna: contesta 42703 si se pide.
    if (sinColumna && (url.searchParams.get("select") ?? "").includes(sinColumna)) return Response.json({ code: "42703" }, { status: 400 });
    return supabase.fetcher(input, init);
  };
  const app = createApp({
    fetcher,
    verify: makeReaderVerifier(env, supabase.jwks),
    appVerify: makeAppVerifier(env, supabase.jwks),
    nowSec: () => clock.now,
    nowMs: () => AHORA_MS,
  });
  const browser = new Browser((req: Request) => app.fetch(req, env));
  const ana: TestUser = supabase.addUser({ email: "ana@yala.test", kind: "complete" });
  sembrar(supabase, ana);
  ajustar?.(supabase);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  return { browser, llamadas, supabase };
}

async function post(b: Browser, path: string, body: unknown) {
  const raw = JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

const plano = (campos: unknown) => Object.assign({}, ...Object.values(campos as Record<string, Record<string, unknown>>)) as Record<string, unknown>;

describe("analizar", () => {
  it("una tarjeta: el último ciclo cerrado, sus dos líneas, el saldo de antes, las cuotas de antes y la fecha de pago", async () => {
    const { browser, llamadas } = await montar();
    // Abierta desde la línea en dólares: la principal va primero igual.
    const res = await post(browser, "/api/conciliador/analizar", { cuenta: VISA_USD });
    expect(res.status).toBe(200);
    const a = (await res.json()) as Analisis;
    expect(a.cuenta).toEqual({ id: VISA, nombre: "Visa BCP", tarjeta: true });
    expect(a.periodo).toEqual({ desde: "2026-11-21", hasta: "2026-12-20" });
    expect(a.ciclo).toBe(true);
    expect(a.pago).toBe("2027-01-05");
    expect(a.periodos[0]).toEqual({ desde: "2026-12-21", hasta: "2027-01-20" });
    expect(a.lineas.map((l) => [l.id, l.divisa, l.saldo_inicial])).toEqual([
      [VISA, "PEN", -640],
      [VISA_USD, "USD", 0],
    ]);
    const pen = a.lineas[0]!;
    expect(pen.registros.map((r) => [r.id, r.dia, r.monto, r.nombre, r.ajuste ?? false])).toEqual([
      [TX(3), "2026-11-27", -89.9, "Wong", false],
      // Una transferencia no es un ajuste: se empareja con el pago del banco.
      [TX(4), "2026-12-05", 500, "Pago tarjeta", false],
      [TX(5), "2026-12-10", -20, "Uber", false],
      [TX(6), "2026-12-11", 15, "Ajuste", true],
    ]);
    expect(pen.anteriores.map((r) => [r.id, r.cuotas])).toEqual([[TX(1), { monto: 600, cuotas: 6, tea: 0, primerPago: "2026-12-05" }]]);
    expect(a.lineas[1]!.registros.map((r) => r.id)).toEqual([TX(7)]);
    // Solo lee lo aprendido (YAL-822); no escribe nada.
    expect(llamadas.map((l) => l.fn)).toEqual(["web_merchant_memory", "web_statement_draft_ready"]);
  });

  describe("con cuotas adelantadas", () => {
    /** La compra de Saga (6 de 100, la primera el 5 de diciembre) con `adelantadas` (`null`: la nube no tiene la columna); el pago del ciclo es el 5 de enero. */
    const analizada = async (adelantadas: number | null) => {
      const { browser, supabase } = await montar(undefined, (sb) => {
        if (adelantadas !== null) Object.assign(sb.tables.get("tx_items")!.find((t) => t.sync_id === TX(1))!, { installment_prepaid_count: adelantadas });
      }, adelantadas === null ? "installment_prepaid_count" : undefined);
      const a = (await (await post(browser, "/api/conciliador/analizar", { cuenta: VISA })).json()) as Analisis;
      // La nube falsa devuelve la fila entera: que la columna se pida de verdad se mira aparte.
      if (adelantadas !== null) expect(supabase.calls.some((c) => c.search.includes("installment_prepaid_count"))).toBe(true);
      return a;
    };
    const saga = { monto: 600, cuotas: 6, tea: 0, primerPago: "2026-12-05" };
    /** «CUOTA» sin número: la que toca en el pago del ciclo. */
    const comparar = (a: Analisis) =>
      conciliar({
        banco: [fila(0, "2026-12-06", -100, "SAGA FALABELLA CUOTA")],
        yala: a.lineas[0]!.registros,
        periodo: a.periodo,
        monedaCuenta: "PEN",
        saldoInicial: a.lineas[0]!.saldo_inicial,
        cuotasAnteriores: a.lineas[0]!.anteriores,
        pago: a.pago,
      });

    it("en parte: la compra llega con sus adelantadas y la cuota del ciclo sigue siendo la 2", async () => {
      const a = await analizada(2);
      expect(a.lineas[0]!.anteriores.map((r) => r.cuotas)).toEqual([{ ...saga, adelantadas: 2 }]);
      // El saldo no cambia: Yala guarda la compra entera.
      expect(a.lineas[0]!.saldo_inicial).toBe(-640);
      expect(comparar(a).cuotasRegistradas.map((c) => c.numero)).toEqual([2]);
    });

    it("liquidada: en este corte no toca ninguna; si el banco cobra una, se reconoce sin número y no falta, como en el iPhone", async () => {
      const r = comparar(await analizada(5));
      expect(r.cuotasRegistradas.map((c) => [c.compra.id, c.numero])).toEqual([[TX(1), null]]);
      expect(r.faltan).toEqual([]);
    });

    it("si la nube aún no tiene la columna, las cuotas llegan como sin adelanto", async () => {
      const a = await analizada(null);
      expect(a.lineas[0]!.anteriores.map((r) => r.cuotas)).toEqual([saga]);
      expect(comparar(a).cuotasRegistradas.map((c) => c.numero)).toEqual([2]);
    });
  });

  it("otro período: cualquier día de él; una cuenta sin día de corte va por mes; el nombre de la subcategoría si no hay nota", async () => {
    const { browser } = await montar();
    const tarjeta = (await (await post(browser, "/api/conciliador/analizar", { cuenta: VISA, periodo: "2026-11-01" })).json()) as Analisis;
    expect(tarjeta.periodo).toEqual({ desde: "2026-10-21", hasta: "2026-11-20" });
    expect(tarjeta.lineas[0]!.registros.map((r) => r.nombre)).toEqual(["Saga Falabella", "Tiendas"]);
    const ahorros = (await (await post(browser, "/api/conciliador/analizar", { cuenta: AHORROS })).json()) as Analisis;
    expect([ahorros.periodo, ahorros.ciclo, ahorros.pago, ahorros.cuenta.tarjeta]).toEqual([{ desde: "2026-12-01", hasta: "2026-12-31" }, false, null, false]);
    // El saldo inicial del 30 de noviembre es de antes del mes.
    expect(ahorros.lineas[0]!.saldo_inicial).toBe(1000);
  });

  it("ni archivadas ni de sistema; una que no existe es 404; lo mal formado, 400", async () => {
    const { browser } = await montar();
    expect((await post(browser, "/api/conciliador/analizar", { cuenta: ARCHIVADA })).status).toBe(403);
    expect((await post(browser, "/api/conciliador/analizar", { cuenta: GRUPOS })).status).toBe(403);
    expect((await post(browser, "/api/conciliador/analizar", { cuenta: "aaaaaaaa-0000-4000-8000-000000000099" })).status).toBe(404);
    expect((await post(browser, "/api/conciliador/analizar", { cuenta: "visa" })).status).toBe(400);
    expect((await post(browser, "/api/conciliador/analizar", { cuenta: VISA, periodo: "2026-02-30" })).status).toBe(400);
  });
});

describe("aplicar", () => {
  const ID1 = "eeeeeeee-0000-4000-8000-000000000001";
  const ID2 = "eeeeeeee-0000-4000-8000-000000000002";

  it("los faltantes, directo en la nube: su id, la línea, sin categoría y la nota del banco; reintentar no duplica", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/conciliador/aplicar", {
      linea: VISA_USD,
      crear: [
        [ID1, "2026-12-04", -12.5, "NETFLIX.COM"],
        [TX(7), "2026-12-03", -10.99, "SPOTIFY"],
      ],
    });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      resultados: [
        { id: ID1, estado: "creado" },
        { id: TX(7), estado: "ya_estaba" },
      ],
      creados: 1,
      ya_estaban: 1,
      corregidos: 0,
      errores: 0,
    });
    expect(llamadas.map((l) => [l.fn, l.args.p_sync_id])).toEqual([["web_upsert_tx_item", ID1]]);
    const campos = llamadas[0]!.args.p_fields as Record<string, Record<string, unknown>>;
    expect(plano(campos)).toMatchObject({ account_ref: VISA_USD, currency_code: "USD", note: "NETFLIX.COM", category_ref: null, subcategory_ref: null, local_day: "2026-12-04" });
    // 12,50 US$ a soles con la tasa del día.
    expect(campos.money).toMatchObject({ amount: "-12.5000", amount_in_preferred_currency: "-46.8750", preferred_currency_code: "PEN" });
  });

  it("«Usar el del banco»: el monto nuevo con el grupo `money` entero; ni transferencias, ni ajustes, ni otro signo, ni de otra línea", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/conciliador/aplicar", {
      linea: VISA,
      corregir: [
        [TX(5), -22.4],
        [TX(4), 450],
        [TX(6), 20],
        [TX(3), 89.9],
        [TX(7), -11],
      ],
    });
    expect(res.status).toBe(200);
    const body = (await res.json()) as { resultados: { id: string; estado: string; campo?: string }[]; corregidos: number; errores: number };
    expect(body.resultados.map((r) => [r.id, r.estado, r.campo])).toEqual([
      [TX(5), "corregido", undefined],
      [TX(4), "error", "tipo"],
      [TX(6), "error", "tipo"],
      [TX(3), "error", "monto"],
      [TX(7), "error", "cuenta"],
    ]);
    expect([body.corregidos, body.errores]).toEqual([1, 4]);
    expect(llamadas).toHaveLength(1);
    const campos = llamadas[0]!.args.p_fields as Record<string, Record<string, unknown>>;
    expect(llamadas[0]!.args.p_sync_id).toBe(TX(5));
    expect(campos.money).toMatchObject({ amount: "-22.4000", amount_in_preferred_currency: "-22.4000", preferred_currency_code: "PEN" });
    expect(Object.keys(campos)).toEqual(["money"]);
  });

  it("la cuenta volviendo a iCloud: 409 limpio si nada se guardó", async () => {
    const { browser } = await montar(() => Response.json({ code: "P0001", message: "yala_account_reverting" }, { status: 400 }));
    const res = await post(browser, "/api/conciliador/aplicar", { linea: VISA, crear: [[ID2, "2026-12-04", -5, "X"]] });
    expect(res.status).toBe(409);
    expect(await res.json()).toEqual({ error: "cuenta_en_reversa" });
  });

  it("la forma: sin filas, más de 25, monto cero, día que no existe, nota larga o cuenta archivada", async () => {
    const { browser } = await montar();
    const mal = async (body: unknown) => (await post(browser, "/api/conciliador/aplicar", body)).status;
    expect(await mal({ linea: VISA })).toBe(400);
    expect(await mal({ linea: VISA, crear: Array.from({ length: 26 }, (_, i) => [`eeeeeeee-0000-4000-8000-${String(i).padStart(12, "0")}`, "2026-12-01", -1, ""]) })).toBe(400);
    expect(await mal({ linea: VISA, crear: [[ID1, "2026-12-01", 0, ""]] })).toBe(400);
    expect(await mal({ linea: VISA, crear: [[ID1, "2026-12-32", -1, ""]] })).toBe(400);
    expect(await mal({ linea: VISA, crear: [[ID1, "2026-12-01", -1, "x".repeat(121)]] })).toBe(400);
    expect(await mal({ linea: ARCHIVADA, crear: [[ID1, "2026-12-01", -1, ""]] })).toBe(403);
  });
});

describe("de punta a punta: un estado de tarjeta en dos monedas, con una cuota ya registrada", () => {
  it("analizar → leer → comparar → guardar solo lo que falta, sin duplicar la cuota", async () => {
    const { browser, llamadas } = await montar();
    const a = (await (await post(browser, "/api/conciliador/analizar", { cuenta: VISA })).json()) as Analisis;
    const texto = [
      "FECHA  DESCRIPCION                    S/          US$",
      "27NOV  WONG BENAVIDES                 89.90",
      "03DIC  SPOTIFY                                    10.99",
      "04DIC  NETFLIX.COM                                12.50",
      "05DIC  PAGO BANCA MOVIL               500.00-",
      "06DIC  SAGA FALABELLA CUOTA 02/06     100.00",
      "10DIC  UBER TRIP                      22.40",
      "12DIC  CINEPLANET                     35.00",
    ].join("\n");
    const { filas } = leerMovimientos([lineasDeTexto(texto)], { periodo: a.periodo, tarjeta: a.cuenta.tarjeta });
    expect(filas.map((f) => f.moneda)).toEqual(["PEN", "USD", "USD", "PEN", "PEN", "PEN", "PEN"]);
    const resultados = conciliarLineas(
      filas,
      a.lineas.map((l) => ({ linea: { id: l.id, moneda: l.divisa }, yala: l.registros, saldoInicial: l.saldo_inicial, cuotasAnteriores: l.anteriores })),
      a.periodo,
      a.pago,
    );
    const [pen, usd] = resultados.map((x) => x.resultado);
    expect(pen!.coinciden.map((p) => p.yala.id)).toEqual([TX(3), TX(4)]);
    expect(pen!.cuotasRegistradas.map((c) => [c.compra.id, c.numero])).toEqual([[TX(1), 2]]);
    expect(pen!.montoDistinto.map((m) => [m.yala.id, m.banco.monto])).toEqual([[TX(5), -22.4]]);
    expect(pen!.faltan.map((f) => f.crudo)).toEqual(["CINEPLANET"]);
    expect(usd!.faltan.map((f) => f.crudo)).toEqual(["NETFLIX.COM"]);

    const ids = new Map<number, string>();
    const idDe = (b: FilaBanco) => ids.get(b.id) ?? (ids.set(b.id, crypto.randomUUID()), ids.get(b.id)!);
    const lotes = resultados.flatMap(({ linea, resultado: r }) => lotesDeAplicar(linea.id, r.faltan, linea.id === VISA ? r.montoDistinto : [], idDe));
    for (const lote of lotes) expect((await post(browser, "/api/conciliador/aplicar", lote)).status).toBe(200);
    // Dos creados (Cineplanet en soles, Netflix en dólares) y un monto corregido; la cuota no se registra.
    expect(llamadas.filter((l) => l.args.p_fields).map((l) => plano(l.args.p_fields).note ?? l.args.p_sync_id)).toEqual(["CINEPLANET", TX(5), "NETFLIX.COM"]);
    // Con eso, los dólares cuadran; en soles solo queda el ajuste de saldo de Yala (+15), que el banco no tiene.
    const marcadas = new Set(resultados.flatMap((x) => x.resultado.faltan.map((f) => f.id)));
    const finalPen = saldoFinal(pen!, { faltan: marcadas, corregidos: new Set(pen!.montoDistinto.map((m) => m.banco.id)) });
    expect(cuadra(finalPen - 15, pen!.saldoBanco)).toBe(true);
    expect(cuadra(saldoFinal(usd!, { faltan: marcadas, corregidos: new Set() }), usd!.saldoBanco)).toBe(true);
  });
});
