/** El detector de la web da lo mismo que `RecurringPaymentDetectorTests` y `PagosRecurrentesS2Tests` del iPhone (PAGO-33 y PAGO-34). */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { detectarCambios, detectarRepetidos, servicioDeCobro, type Cobro, type PagoVigilado } from "../../src/worker/lecturas/repetidos";
import { SERVICIOS } from "../../src/worker/lecturas/servicios";

const HOY = "2026-11-20";
const d = (m: number, dia: number, anio = 2026) => `${anio}-${String(m).padStart(2, "0")}-${String(dia).padStart(2, "0")}`;
const cobros = (nombre: string, dias: string[], importes: number | number[], divisa = "PEN"): Cobro[] =>
  dias.map((dia, i) => ({ nombre, dia, fecha: `${dia}T17:00:00.000Z`, importe: Array.isArray(importes) ? importes[i]! : importes, divisa }));
const meses = (de: number, a: number, dia: number) => Array.from({ length: a - de + 1 }, (_, i) => d(de + i, dia));
const plan = (nombre: string, logo: string | null = null, importe: number | null = null) => ({ nombre, logo, importe });
const ver = (c: Cobro[], p: ReturnType<typeof plan>[] = [], hoy = HOY) => detectarRepetidos(c, p, hoy).map((x) => x.r);

it("los servicios son los de la app, en su orden", () => {
  const swift = readFileSync(new URL("../../../Yala/App/Logic/SubscriptionBrandCatalog.swift", import.meta.url), "utf8");
  const filas = [...swift.matchAll(/\.init\(id: "([^"]+)", name: "([^"]+)".*?aliases: \[(.*?)\]\)/g)].map((m) => ({ id: m[1], nombre: m[2], alias: [...m[3]!.matchAll(/"([^"]+)"/g)].map((x) => x[1]) }));
  expect(filas.length).toBeGreaterThan(30);
  expect(SERVICIOS).toEqual(filas);
});

describe("PAGO-33 · qué se propone", () => {
  it("Netflix, cada mes el 14, con su nombre y como suscripción", () => {
    expect(ver(cobros("NETFLIX.COM", meses(7, 11, 14), 44.9))).toEqual([
      { clave: "brand:netflix|PEN", nombre: "Netflix", suscripcion: true, divisa: "PEN", cadencia: { tipo: "mensual", dia: 14, aprox: false }, veces: 5, importe: 44.9, variable: false, ultimo: d(11, 14), proxima: d(12, 14) },
    ]);
  });
  it("Luz del Sur, con el último monto y el día aproximado", () => {
    expect(ver(cobros("Luz del Sur", [d(9, 3), d(10, 2), d(11, 4)], [112, 125, 131]))[0]).toMatchObject({ suscripcion: false, variable: true, importe: 131, cadencia: { tipo: "mensual", dia: 3, aprox: true }, proxima: d(12, 3) });
  });
  it("dos cobros no bastan, y lo irregular no se repite", () => {
    expect(ver(cobros("Smart Fit", [d(10, 1), d(11, 1)], 99.9))).toEqual([]);
    const dias = [8, 9, 10, 11].flatMap((m) => [2, 3, 5, 9, 10, 14, 15, 16, 19].map((x) => d(m, x)));
    expect(ver(cobros("Uber *Trip 4821", dias, dias.map((_, i) => 9 + ((i * 7) % 30))))).toEqual([]);
  });
  it("lo que ya está planificado, no", () => {
    const spotify = cobros("Spotify", meses(7, 11, 5), 18.9);
    expect(ver(spotify, [plan("Spotify Premium")])).toEqual([]);
    expect(ver(spotify, [plan("Música", "spotify")])).toEqual([]);
    expect(ver(spotify, [plan("Netflix")])).toHaveLength(1);
    expect(ver(cobros("LUZ DEL SUR 0042", meses(8, 11, 3), 120), [plan("Luz del sur")])).toEqual([]);
  });
  it("cada moneda va aparte", () => {
    const r = ver([...cobros("iCloud+", meses(9, 11, 12), 2.99, "USD"), ...cobros("iCloud+", [d(10, 25), d(11, 15)], 10)]);
    expect(r.map((x) => x.clave)).toEqual(["brand:icloud|USD"]);
  });
  it("cada semana, con cuatro cobros", () => {
    const natacion = [d(3, 15), d(3, 22), d(3, 29), d(4, 5)];
    expect(ver(cobros("Clases de natación", natacion, 40), [], d(4, 8))[0]).toMatchObject({ cadencia: { tipo: "semanal", dia: 1 }, proxima: d(4, 12) });
    expect(ver(cobros("Clases de natación", natacion.slice(1), 40), [], d(4, 8))).toEqual([]);
  });
  it("a fin de mes: del 31 al último de febrero", () => {
    expect(ver(cobros("Alquiler cochera", [d(1, 31), d(2, 28), d(3, 31)], 300), [], d(4, 10))[0]).toMatchObject({ cadencia: { tipo: "mensual", dia: 31, aprox: true }, proxima: d(4, 30) });
  });
  it("lo de hace más de 45 días ya no", () => {
    expect(ver(cobros("Seguro", meses(6, 9, 1), 80))).toEqual([]);
    expect(ver(cobros("Seguro", meses(8, 10, 7), 80))).toHaveLength(1);
  });
  it("una suscripción pide el mismo monto; lo demás, uno parecido", () => {
    expect(ver(cobros("Netflix", meses(8, 11, 14), [44.9, 44.9, 44.9, 49.9]))).toEqual([]);
    expect(ver(cobros("Colegio", meses(8, 11, 14), [500, 500, 500, 545]))).toHaveLength(1);
    expect(ver(cobros("Colegio", meses(8, 11, 14), [500, 500, 500, 625]))).toEqual([]);
  });
  it("los números del nombre no cuentan, y lo viejo que no encaja se ignora", () => {
    const [a, b, c] = meses(9, 11, 8).map((dia) => cobros("claro", [dia], 35)[0]!);
    expect(ver([{ ...a!, nombre: "CLARO 1234" }, { ...b!, nombre: "Claro 5678" }, c!])).toHaveLength(1);
    expect(ver(cobros("Internet Movistar", [d(6, 2), ...meses(8, 11, 10)], [70, 90, 90, 90, 90]))[0]).toMatchObject({ veces: 4 });
  });
  it("un comercio que empieza como un servicio va con su nombre", () => {
    expect(["PRIME GYM", "Disney Store", "NETFLIX.COM", "Spotify Premium Familiar"].map((n) => servicioDeCobro(n)?.id ?? null)).toEqual([null, null, "netflix", "spotify"]);
    expect(ver(cobros("PRIME GYM", meses(9, 11, 6), [99, 99, 105]))[0]).toMatchObject({ clave: "name:prime gym|PEN", nombre: "PRIME GYM", suscripcion: false });
  });
  it("la próxima fecha no repite el ciclo recién pagado", () => {
    expect(ver(cobros("Agua", [d(8, 31), d(9, 30), d(11, 1)], 50), [], d(11, 5))[0]?.proxima).toBe(d(11, 30));
    expect(ver(cobros("Agua", [d(9, 1), d(10, 1), d(10, 30)], 50), [], d(10, 31))[0]?.proxima).toBe(d(12, 1));
  });
  it("ni lo futuro ni lo que está en cero", () => {
    const dias = [...meses(9, 11, 18), d(12, 18)];
    expect(ver(cobros("Agua", dias, [50, 0, 50, 50]))).toEqual([]);
    expect(ver(cobros("Agua", dias, 50))[0]).toMatchObject({ veces: 3, ultimo: d(11, 18) });
  });
  it("dos cuentas de Netflix se proponen por separado, y un pago solo cubre la suya", () => {
    const dos = [...cobros("Netflix", meses(8, 11, 14), 44.9), ...cobros("NETFLIX.COM", meses(8, 11, 3), 24.9)];
    expect(ver(dos).map((r) => [r.nombre, r.importe])).toEqual([["NETFLIX.COM", 24.9], ["Netflix", 44.9]]);
    expect(ver(dos, [plan("Netflix", null, 44.9)]).map((r) => r.importe)).toEqual([24.9]);
  });
});

describe("PAGO-34 · qué cambió", () => {
  const pago = (nombre: string, importe: number, o: Partial<PagoVigilado> = {}): PagoVigilado => ({ id: "p", nombre, logo: null, importe, divisa: "PEN", variable: false, frecuencia: "monthly", cada: 1, creado: "2026-01-01", pagado: null, ...o });
  const cambios = (p: PagoVigilado[], c: Cobro[]) => detectarCambios(p, c, HOY);
  it("Netflix pasó de 34.90 a 44.90", () => {
    const dos = cobros("NETFLIX.COM", [d(10, 14), d(11, 14)], 44.9);
    expect(cambios([pago("Netflix", 34.9)], dos)).toEqual([{ pago: "p", ficha: "price:4490", tipo: "precio", nuevo: 44.9 }]);
    // Un solo cobro distinto, un pago que cambia cada vez, un salto de más del doble u otra moneda no avisan.
    expect(cambios([pago("Netflix", 34.9)], cobros("Netflix", [d(10, 14), d(11, 14)], [34.9, 44.9]))).toEqual([]);
    expect(cambios([pago("Netflix", 34.9, { variable: true })], dos)).toEqual([]);
    expect(cambios([pago("Netflix", 20)], dos)).toEqual([]);
    expect(cambios([pago("Netflix", 34.9, { divisa: "USD" })], dos)).toEqual([]);
    expect(cambios([pago("Netflix", 34.9)], cobros("Netflix", [d(8, 20), d(9, 20)], 44.9))).toEqual([]);
  });
  it("bajó, con los cobros apuntados desde el pago aunque se llamen distinto", () => {
    const suyos = cobros("Cuota gimnasio", [d(10, 1), d(11, 1)], 89.9).map((c) => ({ ...c, pago: "p" }));
    expect(cambios([pago("Smart Fit", 99.9)], suyos)).toMatchObject([{ tipo: "precio", nuevo: 89.9 }]);
  });
  it("con dos pagos del mismo servicio, cada cobro va al de monto más cercano", () => {
    const p = [pago("YouTube Premium", 25.9, { id: "a" }), pago("YouTube Music", 10.9, { id: "b" })];
    expect(cambios(p, cobros("YouTube", [d(10, 5), d(11, 5)], 12.9))).toMatchObject([{ pago: "b", nuevo: 12.9 }]);
  });
  it("Spotify, sin cobros desde hace más de dos meses", () => {
    const c = cobros("Spotify", [d(8, 5), d(9, 5)], 18.9);
    expect(cambios([pago("Spotify", 18.9)], c)).toEqual([{ pago: "p", ficha: "stop:2026-09-05", tipo: "parado", desde: "2026-09-05" }]);
    expect(cambios([pago("Spotify", 18.9, { pagado: d(11, 5) })], c)).toEqual([]);
    expect(cambios([pago("Spotify", 18.9, { creado: d(11, 1) })], c)).toEqual([]);
    expect(cambios([pago("Spotify", 18.9)], c.slice(1))).toEqual([]);
    expect(cambios([pago("Spotify", 18.9, { frecuencia: "yearly" })], c)).toEqual([]);
    expect(cambios([pago("Spotify", 18.9)], cobros("Spotify", [d(9, 5), d(10, 5)], 18.9))).toEqual([]);
  });
  it("cada semana, tres semanas sin cobro", () => {
    expect(cambios([pago("Clases de piano", 60, { frecuencia: "weekly" })], cobros("Clases de piano", [d(10, 16), d(10, 23)], 60))).toMatchObject([{ tipo: "parado", desde: d(10, 23) }]);
  });
});
