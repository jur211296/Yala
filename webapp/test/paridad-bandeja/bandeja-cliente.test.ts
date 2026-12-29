/** Paridad de la Bandeja (YAL-821), en la página: qué se pregunta, qué se recuerda, qué entra en el lote y los textos. */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { completos, editableEnLaWeb } from "../../src/client/app/bandejaMotor";
import { apuntarDistintos, clavesAlSeparar, clavesDelNo, conPreguntas, elegirPagos, preguntasAhora } from "../../src/client/app/bandejaPreguntas";
import { TEXTOS } from "../../src/client/i18n/areas/bandeja";
import type { Borrador } from "../../src/worker/lecturas/bandeja";
import type { Preguntas } from "../../src/worker/lecturas/bandejaLazos";

const b = (sync_id: string, o: Partial<Borrador> = {}) =>
  ({ sync_id, note: sync_id, amount: -12, date: "2027-01-14T12:00:00Z", dia: "2027-01-14", account_ref: "bcp", subcategory_ref: "sub", falta: [], estado: null, esDeGrupo: false, unidoCon: null, yaRegistrado: null, enlazado: false, sePuede: true, pago: null, archivo: null, ...o }) as unknown as Borrador;
const pareja = (sostiene: string, llega: string, tiempo = 0, nivel = 1) => ({ sostiene, llega, nivel, tiempo, importe: 0, creado: 0 }) as Preguntas["parejas"][number];
const deUnPago = (llega: string, pago: string, importe: number, nivel = 1, dias = 0) => ({ llega, pago, nivel, importe, dias }) as Preguntas["pagos"][number];
const plan = (id: string, borrador: string | null = null) => ({ id, nombre: id, importe: -42, divisa: "PEN", estimado: true, vence: "2027-01-16", borrador });
const NADA: ReadonlySet<string> = new Set();

describe("qué se pregunta", () => {
  it("una por pendiente, la mejor pareja primero; el ya emparejado no se pregunta por un pago", () => {
    const lista = [b("a"), b("b"), b("c")];
    const q: Preguntas = { parejas: [pareja("a", "b", 60), pareja("a", "c", 5)], pagos: [deUnPago("c", "p", 0), deUnPago("b", "p", 0.1)], planificados: [plan("p")] };
    const p = preguntasAhora(lista, q, NADA);
    expect(p.map((x) => [x.tipo, x.llega.sync_id])).toEqual([["mismo", "c"], ["pago", "b"]]);
    expect(conPreguntas(lista, p).map((e) => (e.tipo === "fila" ? e.b.sync_id : e.id))).toEqual(["a+c", "b"]);
  });

  it("el pendiente que ese pago ya tenía va dentro de la tarjeta", () => {
    const lista = [b("cargo"), b("otro"), b("suyo")];
    const p = preguntasAhora(lista, { parejas: [], pagos: [deUnPago("cargo", "p", 0)], planificados: [plan("p", "suyo")] }, NADA);
    expect(conPreguntas(lista, p).map((e) => (e.tipo === "fila" ? e.b.sync_id : e.id))).toEqual(["suyo+cargo", "otro"]);
  });

  it("Apple One e iCloud: se cruzan si así los importes quedan más cerca", () => {
    const r = elegirPagos([deUnPago("x", "one", 0.0, 1), deUnPago("x", "icloud", 0.01, 1), deUnPago("y", "one", 0.02, 1), deUnPago("y", "icloud", 0.5, 1)]);
    expect(r.map((p) => `${p.llega}-${p.pago}`).sort()).toEqual(["x-icloud", "y-one"]);
  });

  it("«Son distintos» no se vuelve a preguntar, salvo que cambie el importe", () => {
    const q: Preguntas = { parejas: [pareja("a", "b")], pagos: [], planificados: [] };
    const [p] = preguntasAhora([b("a"), b("b")], q, NADA);
    const no = apuntarDistintos(NADA, clavesDelNo(p!));
    expect(preguntasAhora([b("a"), b("b")], q, no)).toEqual([]);
    expect(preguntasAhora([b("a"), b("b", { amount: -13 })], q, no)).toHaveLength(1);
  });

  it("lo recién separado no vuelve a preguntar si es el mismo ni si es ese pago", () => {
    const no = apuntarDistintos(NADA, clavesAlSeparar([{ id: "a", importe: -12 }, { id: "b", importe: -12 }], "p"));
    const q: Preguntas = { parejas: [pareja("a", "b")], pagos: [deUnPago("b", "p", 0)], planificados: [plan("p")] };
    expect(preguntasAhora([b("a"), b("b")], q, no)).toEqual([]);
  });
});

describe("el lote", () => {
  const cats = [{ id: "c", nombre: "Casa", es_ingreso: false, oculta: false, subcategorias: [{ id: "sub", nombre: "Hogar", oculta: false }] }] as never;
  const cuentas = [{ id: "bcp", nombre: "BCP", archivada: false }] as never;
  it("un pago planificado entra solo si la nube ya sabe cerrarlo; un posible duplicado, nunca", () => {
    const lista = [
      b("alquiler", { enlazado: true, sePuede: true }),
      b("sin-sql", { enlazado: true, sePuede: false }),
      b("wong", { yaRegistrado: { dia: "2027-01-14", nota: "Wong", importe: -12, divisa: "PEN" } }),
      b("taxi"),
    ];
    expect(completos(lista, {}, cats, cuentas, "2027-01-15").map((x) => x.b.sync_id)).toEqual(["alquiler", "taxi"]);
    expect(editableEnLaWeb(lista[1]!)).toBe(false);
  });
});

describe("los textos", () => {
  it("los de la app son los de la app, en los 16 idiomas", () => {
    const idiomas = Object.entries(TEXTOS);
    expect(idiomas).toHaveLength(16);
    for (const [idioma, x] of idiomas) {
      const de = (tabla: string, clave: string) => {
        const m = new RegExp(`^"${clave.replace(/\./g, "\\.")}" = "(.*)";$`, "m").exec(readFileSync(new URL(`../../../Yala/Resources/${idioma}.lproj/${tabla}.strings`, import.meta.url), "utf8"));
        return m?.[1]?.replace("%1$@", "A").replace("%2$@", "B").replace("%@", "A").replace(/\\"/g, '"');
      };
      const unir = (c: string) => de("BandejaUnir", `bandejaUnir.${c}`);
      const loc = (c: string) => de("Localizable", c);
      expect([x.separar, x.separarNota, x.mismoTitulo, x.esElMismo, x.sonDistintos, x.esTuPago("A"), x.siEsEsePago, x.noEsEsePago, x.planificadoDetalle("A", "B"), x.estimado("A"), x.antesEstimado("A")], idioma).toEqual(
        ["separate", "separate.hint", "ask.title", "ask.same", "ask.distinct", "planned.ask.title", "planned.ask.yes", "planned.ask.no", "planned.ask.detail", "planned.amount.estimate", "planned.before.estimate"].map(unir),
      );
      expect([x.posibleDuplicado, x.parecido("A"), x.guardarIgual, x.volverAPendientes, x.eliminarSiempre, x.sinVuelta, x.verRegistro, x.seleccionar], idioma).toEqual(
        ["inbox.duplicateWarningTitle", "inbox.duplicateWarningNamed", "inbox.createAnyway", "inbox.returnToPending", "inbox.draft.deleteForever", "inbox.deleteMessage", "scheduled.view.record", "common.select"].map(loc),
      );
    }
  });
});
