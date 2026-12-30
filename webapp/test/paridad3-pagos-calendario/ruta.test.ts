/** `/api/pagos/repetidos` de punta a punta, con los ejemplos de los tickets: el gimnasio de tres meses y Netflix de S/ 34.90 a S/ 44.90. */
import { expect, it } from "vitest";
import type { MesDePagos } from "../../src/worker/lecturas/pagos";
import type { Repetidos } from "../../src/worker/lecturas/repetidosTipos";
import { CTA, montar, P, pago, registro, SUB } from "../paridad-pagos/montaje";

const cobro = (n: number, nota: string, dia: string, monto: number, mas = {}) => ({ ...registro(n, "", dia, monto), scheduled_payment_ref: null, note: nota, subcategory_ref: SUB, ...mas });

it("propone el gimnasio, avisa de Netflix y no toca lo que es de un grupo", async () => {
  const m = await montar(
    "2027-01-15",
    [
      pago({ sync_id: P.a, name: "Netflix", amount: 34.9, next_due_date: "2027-01-20T05:00:00.000Z" }),
      pago({ sync_id: P.b, name: "Casa", amount: 34.9, group_zone_id: "z1" }),
    ],
    [
      cobro(1, "Gimnasio", "2026-11-05", -120), cobro(2, "Gimnasio", "2026-12-05", -120), cobro(3, "Gimnasio", "2027-01-05", -120),
      cobro(4, "NETFLIX.COM", "2026-11-20", -44.9), cobro(5, "NETFLIX.COM", "2026-12-20", -44.9),
      cobro(6, "Casa", "2026-11-20", -50), cobro(7, "Casa", "2026-12-20", -50),
    ],
  );
  const r = await m.leer<Repetidos>("/api/pagos/repetidos");
  expect(r.propuestas).toHaveLength(1);
  expect(r.propuestas[0]).toMatchObject({ nombre: "Gimnasio", importe: 120, divisa: "PEN", veces: 3, cadencia: { tipo: "mensual", dia: 5, aprox: false }, ultimo: "2027-01-05", proxima: "2027-02-05", cuenta: CTA, cuenta_nombre: "BCP", subcategoria: SUB });
  expect(r.cambios).toEqual([{ pago: P.a, ficha: "price:4490", tipo: "precio", nuevo: 44.9, nombre: "Netflix", importe: 34.9, divisa: "PEN" }]);
});

it("un cobro ya enlazado a su pago planificado no se propone, y borrado el pago vuelve a proponerse", async () => {
  const cobros = ["2026-11-05", "2026-12-05", "2027-01-05"].map((d, i) => cobro(i + 1, "Clases de yoga", d, -80, { scheduled_payment_ref: P.a }));
  const con = await montar("2027-01-15", [pago({ sync_id: P.a, name: "Mis clases", amount: 80 })], cobros);
  expect((await con.leer<Repetidos>("/api/pagos/repetidos")).propuestas).toEqual([]);
  const sin = await montar("2027-01-15", [], cobros);
  expect((await sin.leer<Repetidos>("/api/pagos/repetidos")).propuestas.map((p) => p.nombre)).toEqual(["Clases de yoga"]);
});

it("el seguro anual de junio en pausa sale solo en junio, con su fecha; uno terminado no sale (PAGO-41)", async () => {
  const m = await montar("2027-01-15", [
    pago({ sync_id: P.a, name: "Seguro del auto", amount: 980, recurrence_type: "yearly", yearly_month: 6, yearly_day: 12, next_due_date: "2027-06-12T05:00:00.000Z", is_active: false }),
    pago({ sync_id: P.b, name: "Curso de inglés", amount: 200, next_due_date: "2026-12-10T05:00:00.000Z", end_date: "2026-11-30T05:00:00.000Z", is_active: false }),
    pago({ sync_id: P.c, name: "Luz", next_due_date: "2027-01-20T05:00:00.000Z" }),
  ]);
  const de = async (mes: string) => (await m.leer<MesDePagos>(`/api/pagos/mes?mes=${mes}`)).pausados.map((p) => [p.nombre, p.dia]);
  expect(await de("2027-01")).toEqual([]);
  expect(await de("2026-11")).toEqual([]);
  expect(await de("2027-06")).toEqual([["Seguro del auto", "2027-06-12"]]);
});
