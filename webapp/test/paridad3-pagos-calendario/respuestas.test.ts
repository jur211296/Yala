/** Lo que se contesta a los pagos que se repiten, el total del día y el formulario prellenado (PAGO-33, PAGO-34 y PAGO-39). */
import { describe, expect, it } from "vitest";
import { TEXTOS } from "../../src/client/i18n/areas/pagos";
import { borradorDePropuesta } from "../../src/client/app/pagos/propuesta";
import { type Almacen, ahoraNo, cambiosVisibles, dejarAsi, descartados, guardarRespuestas, huella, leerRespuestas, noEsFijo, olvidarPropuesta, propuestasVisibles, SIN_RESPUESTAS } from "../../src/client/app/pagos/respuestas";
import { totalDelDia } from "../../src/client/app/pagos/totalDelDia";
import type { CambioDePagoVisto, PropuestaDePago } from "../../src/worker/lecturas/repetidosTipos";

const gimnasio: PropuestaDePago = {
  clave: "gimnasio bodytech|PEN|m", nombre: "Gimnasio Bodytech", suscripcion: false, divisa: "PEN", cadencia: { tipo: "mensual", dia: 31, aprox: false }, veces: 3, importe: 120, variable: false,
  ultimo: "2027-01-31", proxima: "2027-02-28", cuenta: "c1", cuenta_nombre: "Visa", subcategoria: "s1",
};
const netflix: CambioDePagoVisto = { pago: "p1", ficha: "price:4490", tipo: "precio", nuevo: 44.9, nombre: "Netflix", importe: 34.9, divisa: "PEN" };
function memoria(): Almacen & { m: Map<string, string> } {
  const m = new Map<string, string>();
  return { m, getItem: (k) => m.get(k) ?? null, setItem: (k, v) => void m.set(k, v) };
}

describe("lo contestado", () => {
  it("«Ahora no» lo esconde hasta el siguiente cobro", () => {
    const r = ahoraNo(SIN_RESPUESTAS, gimnasio);
    expect(propuestasVisibles(r, [gimnasio])).toEqual([]);
    expect(descartados(r, [gimnasio])).toEqual([]);
    expect(propuestasVisibles(r, [{ ...gimnasio, ultimo: "2027-02-28" }])).toHaveLength(1);
  });
  it("«No es fijo» lo descarta para siempre, con su fecha, y se puede volver a proponer", () => {
    const r = noEsFijo(ahoraNo(SIN_RESPUESTAS, gimnasio), gimnasio, "2027-02-01");
    expect(propuestasVisibles(r, [{ ...gimnasio, ultimo: "2027-02-28" }])).toEqual([]);
    expect(descartados(r, [gimnasio])).toEqual([{ p: gimnasio, dia: "2027-02-01" }]);
    expect(olvidarPropuesta(r, gimnasio)).toEqual(SIN_RESPUESTAS);
  });
  it("«Dejar así» vale para ese precio: con otro se vuelve a preguntar", () => {
    const r = dejarAsi(SIN_RESPUESTAS, netflix);
    expect(cambiosVisibles(r, [netflix])).toEqual([]);
    expect(cambiosVisibles(r, [{ ...netflix, ficha: "price:4990" }])).toHaveLength(1);
  });
  it("apagado no propone ni avisa de cambios, y no olvida lo contestado", () => {
    const r = { ...noEsFijo(SIN_RESPUESTAS, gimnasio, "2027-02-01"), apagado: true };
    expect(propuestasVisibles(r, [{ ...gimnasio, clave: "otra" }])).toEqual([]);
    expect(cambiosVisibles(r, [netflix])).toEqual([]);
    expect(descartados(r, [gimnasio])).toHaveLength(1);
  });
  it("se guarda por persona y sin el nombre del comercio", () => {
    const a = memoria();
    const r = noEsFijo(SIN_RESPUESTAS, gimnasio, "2027-02-01");
    guardarRespuestas(a, "ana", r);
    expect(leerRespuestas(a, "ana")).toEqual(r);
    expect(leerRespuestas(a, "luis")).toEqual(SIN_RESPUESTAS);
    expect([...a.m.values()].join().toLowerCase()).not.toContain("gimnasio");
  });
  it("lo guardado a medias o roto se lee como sin respuestas", () => {
    const a = memoria();
    a.setItem("yala.pagos.repetidos.ana", "{no es json");
    expect(leerRespuestas(a, "ana")).toEqual(SIN_RESPUESTAS);
    a.setItem("yala.pagos.repetidos.ana", '{"no":[1],"luego":{"x":3},"apagado":"si"}');
    expect(leerRespuestas(a, "ana")).toEqual(SIN_RESPUESTAS);
    expect(leerRespuestas(null, "ana")).toEqual(SIN_RESPUESTAS);
  });
  it("dos comercios parecidos no comparten huella", () => {
    expect(new Set(["netflix|PEN", "netflix|USD", "netflix |PEN", "Netflix|PEN"].map(huella)).size).toBe(4);
  });
});

describe("crear el pago desde una propuesta", () => {
  it("llega escrito, y uno del 31 sigue siendo del 31 aunque el próximo caiga en febrero", () => {
    expect(borradorDePropuesta(gimnasio)).toMatchObject({ nombre: "Gimnasio Bodytech", monto: "120", divisa: "PEN", cuenta: "c1", subcategoria: "s1", frecuencia: "monthly", dia_del_mes: 31, fecha: "2027-02-28", suscripcion: false, variable: false });
  });
  it("uno semanal lleva su día, y uno sin cuenta la deja por elegir", () => {
    expect(borradorDePropuesta({ ...gimnasio, cadencia: { tipo: "semanal", dia: 1 }, cuenta: null, subcategoria: null, importe: 12.5 })).toMatchObject({ frecuencia: "weekly", dias_semana: [1], cuenta: "", subcategoria: "", monto: "12.50" });
  });
});

describe("el total del día (PAGO-39)", () => {
  const f = (importe: number, divisa = "PEN", mas: { estimado?: boolean; pagado_con?: { importe: number; divisa: string } } = {}) => ({ importe, divisa, estimado: false, pagado_con: null, ...mas });
  it("día 5 con S/ 100 y S/ 45: S/ 145", () => expect(totalDelDia([f(100), f(45)])).toMatch(/^S\/\s145\.00$/));
  it("una cifra por divisa, sin convertir", () => expect(totalDelDia([f(100), f(10, "USD"), f(45)])).toMatch(/^S\/\s145\.00 \+ .*10\.00$/));
  it("un monto estimado lleva «≈», y lo pagado cuenta con lo que se pagó", () => {
    expect(totalDelDia([f(100, "PEN", { estimado: true })])).toMatch(/^≈ S\/\s100\.00$/);
    expect(totalDelDia([f(100, "PEN", { pagado_con: { importe: 90, divisa: "PEN" } })])).toMatch(/^S\/\s90\.00$/);
  });
});

it("los textos de Planificación son los de la app (PAGO-54)", () => {
  const { es } = TEXTOS;
  expect([es.teFalta, es.saltadas, es.form.cuando, es.form.subcategoria, es.form.tituloEditar, es.form.borrar]).toEqual(["Te falta pagar", "Saltados", "Cuándo", "Categoría", "Editar pago planificado", "Eliminar pago"]);
});
