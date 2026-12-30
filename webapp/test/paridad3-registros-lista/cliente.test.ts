/** Lo que la lista y el calendario de Registros deciden en el navegador, como la app (YAL-866). */
import { readdirSync, readFileSync } from "node:fs";
import { beforeAll, describe, expect, it } from "vitest";
import type { Movimiento } from "../../src/client/app/api";
import { diaDeLista } from "../../src/client/app/format";
import { categoriaDeFila, largoDeBarra, lineasDeFila, maximoDelPeriodo, mesesConDatos, mesesDeLaLista, tonoDeFila, type RegistroBase } from "../../src/client/app/registro";
import type { Lang } from "../../src/client/i18n";
import { TEXTOS } from "../../src/client/i18n/areas/registros-lista";

const mov = (over: Partial<RegistroBase>): RegistroBase => ({ importe_en_divisa_preferida: -10, nota: null, tipo: "gasto", categoria: "Transporte", subcategoria: "Taxi", cuenta: "BCP", ...over });
const APP = new URL("../../src/client/app/", import.meta.url);

describe("la fila (REG-35)", () => {
  it("un taxi sin nota pagado con BCP dice «Taxi / BCP»; con nota, «Uber / Taxi • BCP»", () => {
    expect(lineasDeFila(mov({}))).toEqual({ titulo: "Taxi", debajo: "BCP" });
    expect(lineasDeFila(mov({ nota: "Uber" }))).toEqual({ titulo: "Uber", debajo: "Taxi • BCP" });
    expect(lineasDeFila(mov({ categoria: null, subcategoria: null }))).toEqual({ titulo: "Sin categoría", debajo: "BCP" });
  });
  it("lo que te deben lo dice, y la cuenta de Grupos nombra el grupo", () => {
    const venta = mov({ nota: "Entradas", tipo: "ajuste_de_saldo", cobro: "por_cobrar", cuenta: "Grupos PEN", cuenta_de_sistema: true });
    expect(lineasDeFila(venta, "Viaje a Cusco").debajo).toBe("Taxi • Por cobrar • Viaje a Cusco");
    expect(lineasDeFila(venta).debajo).toBe("Taxi • Por cobrar • Grupos PEN");
    expect(categoriaDeFila(mov({ cobro: "cobrado" }))).toBe("Taxi • Cobrado");
    expect(lineasDeFila(mov({ nota: "Hotel" }), "Viaje a Cusco").debajo).toBe("Taxi • BCP");
  });
  it("transferencias y ajustes en gris", () => {
    expect((["gasto", "ingreso", "transferencia", "ajuste_de_saldo"] as const).map((tipo) => tonoDeFila(mov({ tipo })))).toEqual(["", " in", " neutro", " neutro"]);
  });
});

describe("la fecha de cada día (REG-36)", () => {
  it("«vie, 17 oct», también hoy; de otro año, con el año", () => {
    expect(diaDeLista("2025-10-17", "2025-10-17")).toMatch(/^vie, 17 oct\.?$/);
    expect(diaDeLista("2025-07-04", "2026-01-02")).toMatch(/^vie, 4 jul\.? 2025$/);
    expect(diaDeLista(null)).toBe("");
  });
});

describe("las cabeceras de mes (REG-32)", () => {
  it("cada mes con sus registros y lo gastado, del más reciente al más antiguo", () => {
    const cuantos = { "2026-10-02": 100, "2026-10-31": 82, "2026-12-01": 1, "2027-01-03": 2 };
    const gastos = { "2026-10-02": 6000.1, "2026-10-31": 419.9, "2027-01-03": -20 };
    expect(mesesDeLaLista(cuantos, gastos)).toEqual([
      { mes: "2027-01", registros: 2, gastado: -20 },
      { mes: "2026-12", registros: 1, gastado: 0 },
      { mes: "2026-10", registros: 182, gastado: 6420 },
    ]);
  });
});

describe("el calendario", () => {
  it("un día de S/ 200 con un máximo anual de S/ 2,000 sale al 10 %, aunque sea el máximo de su mes (REG-43)", () => {
    const gastos = { "2026-03-05": 200, "2026-07-01": 2000, "2025-12-31": 9000 };
    const max = maximoDelPeriodo(gastos, "2026-01-01", "2026-12-31");
    expect(largoDeBarra(200, max)).toBe(10);
    expect(largoDeBarra(1, max)).toBe(0.1);
    expect([largoDeBarra(2000, max), largoDeBarra(-5, max), largoDeBarra(5, 0)]).toEqual([100, 0, 0]);
  });
  it("con «Todo el tiempo» y datos de un año, solo los meses de ese año (REG-44)", () => {
    const cuantos = { "2026-03-05": 1, "2026-05-05": 3, "2010-01-01": 1 };
    expect(mesesConDatos("2017-01-15", "2027-01-15", "2027-01-15", cuantos)).toEqual(["2026-03", "2026-04", "2026-05"]);
    expect(mesesConDatos("2017-01-15", "2027-01-15", "2027-01-15", {})).toEqual(["2027-01"]);
    expect(mesesConDatos("2026-01-01", "2026-12-31", "2027-01-15", {})).toEqual(["2026-12"]);
  });
  it("cambiar de mes suelta el día elegido (REG-44)", () => {
    expect(readFileSync(new URL("Registros.tsx", APP), "utf8")).toMatch(/onMes=\{\(m\) => \{\s*setMesCal\(m\);\s*setDia\(null\);/);
  });
});

describe("lo que se pinta", () => {
  type Html = (n: unknown) => string;
  let html: Html;
  // Sin tipos: esta configuración de TypeScript no lee `.tsx`.
  let pantalla: any;
  let filas: any;
  let crear: (typeof import("react"))["createElement"];
  beforeAll(async () => {
    const react = await import("react");
    (globalThis as { React?: unknown }).React = react.default;
    crear = react.createElement;
    const { renderToStaticMarkup } = await import("react-dom/server");
    html = (n) => renderToStaticMarkup(n as never);
    // Cargar la pantalla tarda segundos con la máquina ocupada: aquí, y no dentro de una prueba.
    const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
    [pantalla, filas] = [await cargar("Registros.tsx"), await cargar("FilaRegistro.tsx")];
  }, 60_000);
  const fila = (over: Partial<Movimiento>) => ({ id: "1", fecha: "2027-01-10", importe: -26, divisa: "PEN", etiquetas: [], gasto_de_grupo: false, categoria_id: null, subcategoria_id: null, cuenta_id: null, icono: null, color: null, necesidad: "opcional", ...mov({ nota: "Uber" }), ...over }) as Movimiento;
  const sinMarcas = (s: string) => s.replace(/<[^>]+>/g, "").replace(/\u00a0/g, " ");

  it("la pregunta de borrar dice el importe, sin signo y donde el ojo lo tapa (REG-48)", () => {
    const { preguntaDeBorrar } = pantalla;
    const h = html(crear("p", null, preguntaDeBorrar(fila({}))));
    expect(sinMarcas(h)).toBe("¿Eliminar «Uber · S/ 26.00»?");
    expect(h).toContain('<span class="amt-s">');
  });

  it("la cabecera de mes dice el mes, el recuento y lo gastado, y lleva a los demás", () => {
    const { CabeceraDeMes } = pantalla;
    const meses = [{ mes: "2026-10", registros: 182, gastado: 6420 }, { mes: "2026-08", registros: 1, gastado: 0 }];
    const h = html(crear(CabeceraDeMes, { mes: "2026-10", meses, divisa: "PEN", onIr: () => undefined }));
    expect(sinMarcas(h.replace(/<select[\s\S]*<\/select>/, ""))).toBe("Octubre de 2026182 registros · S/ -6,420.00");
    expect([...h.matchAll(/<option[^>]*>([^<]*)</g)].map((m) => m[1])).toEqual(["Octubre de 2026 · 182 registros", "Agosto de 2026 · 1 registro"]);
    const sinGasto = html(crear(CabeceraDeMes, { mes: "2026-08", meses, divisa: "PEN", onIr: () => undefined }));
    expect(sinGasto).not.toContain("S/");
  });

  it("la fila: ingreso sin «+», etiquetas de su color y el grupo en su cápsula", () => {
    const { FilaRegistro } = filas;
    const ingreso = html(crear(FilaRegistro, { m: fila({ tipo: "ingreso", importe: 100 }), ancha: true }));
    expect(sinMarcas(ingreso)).toContain("S/ 100.00");
    expect(ingreso).not.toContain("+");
    const h = html(crear(FilaRegistro, { m: fila({ etiquetas: ["Viaje"], colores_de_etiquetas: ["#F59E0B"] }), grupo: "Viaje a Cusco", ancha: true }));
    expect(h).toContain("--dot:#F59E0B");
    expect(h).toMatch(/class="fila-grupo">.*Viaje a Cusco/);
    expect(html(crear(FilaRegistro, { m: fila({ tipo: "transferencia" }) }))).toContain("amt neutro");
  });
});

it("ninguna tabla para lectores de pantalla ensancha la página (REG-69)", () => {
  expect(readFileSync(new URL("RegistrosCalendario.tsx", APP), "utf8")).toMatch(/<div className="solo-lectores">\s*<table>/);
  expect(readFileSync(new URL("../styles.css", APP), "utf8")).toMatch(/table\.solo-lectores \{\s*position: fixed;/);
});

it("la lista sigue sola al llegar al final; el botón queda para un fallo (REG-34)", () => {
  const f = readFileSync(new URL("Registros.tsx", APP), "utf8");
  expect(f).toContain("new IntersectionObserver(");
  expect(f).toContain("{cursor && !solo ? (");
});

describe("los textos son los de la app", () => {
  const RES = new URL("../../../Yala/Resources/", import.meta.url);
  const valor = (l: string, clave: string) => {
    for (const f of readdirSync(new URL(`${l}.lproj/`, RES)).filter((x) => x.endsWith(".strings"))) {
      const m = new RegExp(`^"${clave.replace(/\./g, "\\.")}"\\s*=\\s*"((?:[^"\\\\]|\\\\.)*)";`, "m").exec(readFileSync(new URL(`${l}.lproj/${f}`, RES), "utf8"));
      if (m) return m[1];
    }
    return undefined;
  };
  it.each(Object.keys(TEXTOS) as Lang[])("%s", (l) => {
    const t = TEXTOS[l];
    expect([t.otroMes, t.porCobrar, t.cobrado]).toEqual([valor(l, "records23.month.goToAnotherMonth"), valor(l, "records.receivable"), valor(l, "records.collected")]);
  });
});
