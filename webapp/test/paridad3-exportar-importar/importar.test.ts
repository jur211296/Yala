/**
 * Importar en la web crea lo que falta, revisa lo mismo que el iPhone y se puede deshacer (YAL-865): los ejemplos de
 * `paridad-importar-crear-lo-que-falta-1` y `-2`. La app es `ImportAccountResolver`, `CategoryImportNatureLogic`,
 * `ImportPreviewLogic`, `ImportAmountParser`, `XLSXReader` e `ImportUndoService`.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import { ApiError, type Categoria } from "../../src/client/app/api";
import { abrirApuntes, CLAVE, leerApunte, VIDA_MS, type ParaDeshacer } from "../../src/client/app/importar/apunte";
import { deshacerImportacion, importar, type EtiquetaGuardada, type Nube } from "../../src/client/app/importar/guardar";
import {
  aTabla,
  columnasSinUsar,
  convencionDeImportes,
  cuentasDePartida,
  elegirHoja,
  esNueva,
  filasDePlantilla,
  filasPorCuentaNueva,
  IMPORTAR_MAX_FILAS,
  leerCsv,
  leerImporte,
  leerImporteDelArchivo,
  leerLibro,
  prepararArchivo,
  resumenDeFilas,
  soloLasElegidas,
  sugerirColumnas,
  type FilaConId,
  type OpcionesDeFilas,
} from "../../src/client/app/importarArchivo";
import { montar, post } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { buildXlsx, hoja, zip } from "../../src/client/app/xlsx";

const BCP = "aaaaaaaa-0000-4000-8000-000000000001";
const VIEJA = "aaaaaaaa-0000-4000-8000-000000000002";
const O: OpcionesDeFilas = {
  orden: "dmy",
  cuentaPorDefecto: BCP,
  cuentas: [
    { id: BCP, nombre: "BCP", divisa: "PEN", archivada: false },
    { id: VIEJA, nombre: "Vieja", divisa: "PEN", archivada: true },
  ],
  categorias: [
    { id: "comida", nombre: "Comida", es_ingreso: false, subcategorias: [{ id: "rest", nombre: "Restaurantes" }] },
    { id: "otros", nombre: "Otros", es_ingreso: false, subcategorias: [{ id: "varios", nombre: "Varios" }] },
  ],
  divisaPorDefecto: "PEN",
  hoy: "2027-01-15",
  crearCuentas: true,
};
const CAB = "date,amount,currency,account,category,subcategory,note,tags";
const leer = (filas: string[], o: Partial<OpcionesDeFilas> = {}, cab = CAB) => {
  const t = aTabla(leerCsv([cab, ...filas].join("\n")));
  return prepararArchivo(t, sugerirColumnas(t.cabeceras, t.filas), { ...O, ...o });
};
const conId = (filas: ReturnType<typeof leer>["filas"]): FilaConId[] => filas.filter((f) => !f.error).map((f) => ({ ...f, id: `tx-${f.n}` }));

describe("REG-55 · las cuentas que faltan", () => {
  const siete = ["BCP", "Interbank", "Efectivo", "BBVA", "Yape", "Plin", "Ahorro"];
  const conDos: Partial<OpcionesDeFilas> = { cuentas: [...O.cuentas, { id: "ib", nombre: "Interbank", divisa: "PEN", archivada: false }] };

  it("un archivo con 7 cuentas cuando solo tienes 2: propone crear 5 y todas sus filas entran", () => {
    const { filas, faltan } = leer(siete.map((c) => `2027-01-02,-10.00,PEN,${c},Comida,Restaurantes,x,`), conDos);
    expect(faltan.cuentas.map((c) => c.nombre)).toEqual(["Efectivo", "BBVA", "Yape", "Plin", "Ahorro"]);
    expect(filas.every((f) => !f.error)).toBe(true);
    expect([...filasPorCuentaNueva(filas).values()]).toEqual([1, 1, 1, 1, 1]);
  });

  it("la misma cuenta escrita distinto es una; su moneda es la de su primera fila y otra moneda no entra", () => {
    const { filas, faltan } = leer(["2027-01-02,-10,PEN,Crédito BCP,,,,", "2027-01-03,-5,PEN,credito  bcp,,,,", "2027-01-04,-5,USD,Crédito BCP,,,,"]);
    expect(faltan.cuentas).toEqual([{ id: expect.stringMatching(/^nueva:/), nombre: "Crédito BCP", divisa: "PEN" }]);
    expect(filas[2]!.error).toEqual({ motivo: "moneda", valor: "Crédito BCP", divisa: "PEN" });
  });

  it("no se crea otra con el nombre de una archivada, ni por una fila que no vale", () => {
    const { filas, faltan } = leer(["2027-01-02,-10,PEN,Vieja,,,,", "no es fecha,-10,PEN,Nueva,,,,"]);
    expect(filas.map((f) => f.error?.motivo)).toEqual(["archivada", "fecha"]);
    expect(faltan.cuentas).toEqual([]);
  });

  it("la nube dice a qué cuentas no se importa: las archivadas, que la página no tiene, y la de Grupos", async () => {
    const m = await montar({
      ahoraMs: Date.UTC(2027, 0, 15, 17),
      sembrar: (sb, ana) => {
        const c = (sync_id: string, name: string, over: object = {}) => ({ sync_id, name, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...over });
        sb.seed("accounts", ana, [c(BCP, "BCP"), c(VIEJA, "Vieja", { is_archived: true }), c("aaaaaaaa-0000-4000-8000-000000000003", "Grupos PEN", { is_system_account: true })]);
      },
    });
    const r = (await (await post(m.browser, "/api/importar/previsualizar", { cabeceras: ["date"], muestra: [], capacidades: true })).json()) as { cerradas: { nombre: string }[] };
    expect(r.cerradas.map((x) => x.nombre).sort()).toEqual(["Grupos PEN", "Vieja"]);
  });

  it("con el plan gratis se eligen: de partida, las de más filas; las filas de las demás no entran y se dice", () => {
    const { filas, faltan } = leer(["2027-01-02,-1,PEN,A,,,,", "2027-01-02,-1,PEN,B,,,,", "2027-01-03,-1,PEN,B,,,,", "2027-01-02,-1,PEN,C,,,,"]);
    const n = filasPorCuentaNueva(filas);
    const nombres = (s: Set<string>) => faltan.cuentas.filter((c) => s.has(c.id)).map((c) => c.nombre);
    expect(nombres(cuentasDePartida(faltan.cuentas, n, null))).toEqual(["A", "B", "C"]);
    expect(nombres(cuentasDePartida(faltan.cuentas, n, 2))).toEqual(["A", "B"]);
    expect(nombres(cuentasDePartida(faltan.cuentas, n, 1))).toEqual(["B"]);
    expect(cuentasDePartida(faltan.cuentas, n, 0).size).toBe(0);
    const una = soloLasElegidas(filas, cuentasDePartida(faltan.cuentas, n, 1), faltan.cuentas);
    expect(una.map((f) => f.error ?? null)).toEqual([{ motivo: "noElegida", valor: "A" }, null, null, { motivo: "noElegida", valor: "C" }]);
  });
});

describe("REG-55 · «Crear categorías nuevas»", () => {
  it("apagado, entra sin categoría; encendido, se crea la subcategoría en la suya o la categoría entera", () => {
    const filas = ["2027-01-02,-10,PEN,BCP,Comida,Panadería,,", "2027-01-02,-10,PEN,BCP,Mascotas,Veterinario,,", "2027-01-03,-10,PEN,BCP,Mascotas,Comida de perro,,"];
    expect(leer(filas).filas.every((f) => f.sinCategoria)).toBe(true);
    const { filas: con, faltan } = leer(filas, { crearCategorias: true });
    expect(con.every((f) => !f.sinCategoria && esNueva(f.subcategoria))).toBe(true);
    expect(faltan.subcategorias.map((s) => [s.nombreCategoria, s.nombre, esNueva(s.categoria)])).toEqual([
      ["Comida", "Panadería", false],
      ["Mascotas", "Veterinario", true],
      ["Mascotas", "Comida de perro", true],
    ]);
  });

  it("un ingreso en una categoría que solo hay de gasto crea la de ingreso; una devolución usa la que ya creó el archivo", () => {
    const { filas, faltan } = leer(["2027-01-02,1500,PEN,BCP,Otros,Bonificación,,", "2027-01-02,-30,PEN,BCP,Mascotas,Veterinario,,", "2027-01-03,30,PEN,BCP,Mascotas,Veterinario,,"], { crearCategorias: true });
    expect(faltan.subcategorias.map((s) => [s.nombreCategoria, s.esIngreso])).toEqual([["Otros", true], ["Mascotas", false]]);
    expect(filas[2]!.subcategoria).toBe(filas[1]!.subcategoria);
  });

  it("una categoría oculta es la que ya hay, y las filas de la de Grupos no entran", () => {
    const cats = [...O.categorias, { id: "oc", nombre: "Mascotas", es_ingreso: false, oculta: true, subcategorias: [{ id: "vet", nombre: "Veterinario" }] }, { id: "g", nombre: "Grupos", es_ingreso: false, de_sistema: true, subcategorias: [{ id: "p", nombre: "Préstamo a grupos" }] }];
    const { filas, faltan } = leer(["2027-01-02,-10,PEN,BCP,Mascotas,Veterinario,,", "2027-01-02,-10,PEN,BCP,Grupos,Préstamo a grupos,,"], { crearCategorias: true, categorias: cats });
    expect([filas[0]!.subcategoria, filas[1]!.error?.motivo, faltan.subcategorias]).toEqual(["vet", "grupo", []]);
  });

  it("sin categoría o sin subcategoría no hay nada que crear", () => {
    expect(leer(["2027-01-02,-10,PEN,BCP,Mascotas,,,", "2027-01-02,-10,PEN,BCP,,Veterinario,,"], { crearCategorias: true }).faltan.subcategorias).toEqual([]);
  });
});

describe("REG-59 · archivos grandes", () => {
  it("un historial de 3,000 filas entra entero, sin tardar", () => {
    expect(IMPORTAR_MAX_FILAS).toBeGreaterThanOrEqual(3_000);
    const { filas } = leer(Array.from({ length: 3_000 }, (_, i) => `2026-0${(i % 9) + 1}-10,-${i + 1}.00,PEN,BCP,Comida,Restaurantes,fila ${i},`));
    expect(filas.filter((f) => !f.error)).toHaveLength(3_000);
  });
});

describe("REG-61 · la revisión", () => {
  const libro = (hojas: [string, string[][]][]) => {
    const enc = new TextEncoder();
    // El libro de la app con más hojas: cada celda lleva su texto dentro.
    const xml = (filas: string[][]) => `<worksheet><sheetData>${filas.map((f, i) => `<row r="${i + 1}">${f.map((c, k) => `<c r="${String.fromCharCode(65 + k)}${i + 1}" ${/^-?[\d.]+$/.test(c) ? `><v>${c}</v>` : `t="inlineStr"><is><t>${c}</t></is>`}</c>`).join("")}</row>`).join("")}</sheetData></worksheet>`;
    return zip([
      ["xl/workbook.xml", enc.encode(`<workbook><sheets>${hojas.map(([n], i) => `<sheet name="${n}" sheetId="${i + 1}" r:id="rId${i + 1}"/>`).join("")}</sheets></workbook>`)],
      ["xl/_rels/workbook.xml.rels", enc.encode(`<Relationships>${hojas.map((_, i) => `<Relationship Id="rId${i + 1}" Target="worksheets/sheet${i + 1}.xml"/>`).join("")}</Relationships>`)],
      ...hojas.map(([, f], i): [string, Uint8Array] => [`xl/worksheets/sheet${i + 1}.xml`, enc.encode(xml(f))]),
    ]);
  };
  const mes = (dia: string) => [["Fecha", "Monto", "Nota"], [dia, "-12.5", "Pan"]];

  it("un Excel con «Enero» y «Febrero»: lee una y dice cuál no", async () => {
    const r = elegirHoja(await leerLibro(libro([["Enero", mes("2027-01-05")], ["Febrero", mes("2027-02-05")]])));
    expect(r.leida.nombre).toBe("Enero");
    expect(r.otras).toEqual(["Febrero"]);
  });

  it("una portada sin movimientos ni se lee ni se nombra; con una sola hoja no hay nada que decir", async () => {
    const r = elegirHoja(await leerLibro(libro([["Portada", [["Mis gastos"], ["2026"]]], ["Enero &amp; más", mes("2027-01-05")]])));
    expect([r.leida.nombre, r.otras]).toEqual(["Enero & más", []]);
    expect(elegirHoja(await leerLibro(buildXlsx(["date", "amount"], [["2027-01-05", "-3.00"]], "Registros"))).otras).toEqual([]);
  });

  it("un número de Excel con tres decimales no se lee como miles", async () => {
    const { leida } = elegirHoja(await leerLibro(libro([["H", [["Fecha", "Monto"], ["2027-01-05", "1.234"]]]])));
    expect(leerImporteDelArchivo(leida.filas[1]![1]!, convencionDeImportes([]), "PEN")).toEqual({ valor: 1.234, dudoso: false });
  });

  it("cuánto suma, por moneda, entre qué días y qué columnas no se usan", () => {
    const t = aTabla(leerCsv("date,amount,currency,Mi columna,split_total\n2027-01-02,-10.10,PEN,x,\n2027-01-09,-0.20,PEN,x,\n2027-01-05,-5,USD,x,"));
    const m = sugerirColumnas(t.cabeceras, t.filas);
    expect(columnasSinUsar(t, m)).toEqual(["Mi columna", "split_total"]);
    const { filas } = prepararArchivo(t, m, { ...O, cuentas: [...O.cuentas, { id: "usd", nombre: "D", divisa: "USD", archivada: false }], cuentaPorDivisa: { USD: "usd" } });
    expect(resumenDeFilas(filas)).toEqual({ desde: "2027-01-02", hasta: "2027-01-09", totales: [{ divisa: "PEN", importe: -10.3 }, { divisa: "USD", importe: -5 }] });
    expect(resumenDeFilas([])).toBeNull();
  });

  it("«1,500» es dudoso si el archivo no dice su decimal, y no lo es si lo dice", () => {
    const una = (importes: string[]) => leer(importes.map((x) => `2027-01-02,"${x}",PEN,BCP,,,,`)).filas.map((f) => [f.importe, f.dudoso ?? null]);
    expect(una(["-1,500"])).toEqual([[-1500, "-1,500"]]);
    expect(una(["-1,500", "-12.50"])).toEqual([[-1500, null], [-12.5, null]]);
    // Con coma decimal en el resto, 1,500 sería 1.5: tres decimales no existen en soles, así que se enseña.
    expect(una(["-1,500", "-12,50"])).toEqual([[-1.5, "-1,500"], [-12.5, null]]);
    // El archivo se contradice.
    expect(una(["-1,500", "-12,50", "-12.50"])[0]).toEqual([-1500, "-1,500"]);
    expect(leerImporteDelArchivo("1,500", { decimal: null, contradice: false }, "KWD")).toEqual({ valor: 1.5, dudoso: true });
  });

  it("el menos de Numbers y las rayas de los bancos son un gasto", () => {
    expect(["−12.50", "–12.50", "1.500,–", "(45.90)", "S/ 1,234,567", "0,500"].map(leerImporte)).toEqual([-12.5, -12.5, 1500, -45.9, 1234567, 0.5]);
  });

  it("lo de mañana en adelante se deja fuera y se cuenta; lo de hoy entra", () => {
    expect(leer(["2027-01-15,-1,PEN,BCP,,,,", "2027-01-16,-1,PEN,BCP,,,,"]).filas.map((f) => f.error?.motivo ?? null)).toEqual([null, "futura"]);
  });
});

describe("REG-62 · la plantilla", () => {
  it("una fila por subcategoría con tu moneda, y vuelve a entrar con sus categorías", () => {
    const filas = filasDePlantilla(
      [
        ...O.categorias.map((c) => ({ ...c, subcategorias: c.subcategorias.map((s) => ({ ...s, oculta: s.id === "varios" })) })),
        { nombre: "Ingresos", es_ingreso: true, subcategorias: [{ nombre: "Sueldo" }, { nombre: "Ajustes de saldo" }] },
        { nombre: "Escondida", es_ingreso: false, oculta: true, subcategorias: [{ nombre: "X" }] },
      ],
      "2027-01-15",
      "PEN",
    );
    expect(filas).toEqual([
      ["2027-01-15", "-50.00", "PEN", "Comida", "Restaurantes", "", ""],
      ["2027-01-15", "100.00", "PEN", "Ingresos", "Sueldo", "", ""],
    ]);
    const vuelta = leer(filas.map((f) => f.join(",")), {}, "date,amount,currency,category,subcategory,tags,note").filas;
    expect(vuelta[0]).toMatchObject({ importe: -50, subcategoria: "rest", cuenta: BCP });
    expect(hoja(["date"], [["2027-01-15"]]).xml).toContain("<v>");
  });
});

// ─── Guardar y deshacer ────────────────────────────────────────────────────────────────────────────────────────

/** Una nube en memoria que hace lo que hacen las rutas. */
function nubeFalsa(o: { cats?: Categoria[]; etiquetas?: EtiquetaGuardada[]; tope?: number } = {}) {
  let n = 0;
  const nuevo = (p: string) => `${p}-${++n}`;
  const tx = new Map<string, { cuenta: string; sub: string | null; etiquetas: string[] }>();
  const cuentas = new Map<string, { nombre: string; divisa: string }>();
  const cats = o.cats ?? [];
  const tags = o.etiquetas ?? [];
  const pasos: string[] = [];
  let antesDeConfirmar: (() => void) | null = null;
  const vacio = { pagos: 0, favoritos: 0, pendientes: 0, presupuestos: 0 };
  const cat = (id: string) => cats.find((c) => c.id === id)!;
  const nube: Nube = {
    crearCuenta: async (c) => {
      if (o.tope !== undefined && cuentas.size >= o.tope) throw new ApiError(403, { error: "requiere_pro", motivo: "limite_cuentas" });
      const id = nuevo("cuenta");
      cuentas.set(id, c);
      return id;
    },
    crearCategoria: async (c) => {
      const id = nuevo("cat");
      const sub = nuevo("sub");
      cats.push({ id, nombre: c.nombre, es_ingreso: c.esIngreso, subcategorias: [{ id: sub, nombre: c.subcategoria }] } as unknown as Categoria);
      return { id, subcategoria: sub };
    },
    crearSubcategoria: async (c) => {
      const id = nuevo("sub");
      cat(c.categoria).subcategorias.push({ id, nombre: c.nombre } as never);
      return id;
    },
    etiquetas: async () => tags,
    crearEtiqueta: async (e) => {
      const id = nuevo("tag");
      tags.push({ id, activa: true, ...e });
      return id;
    },
    activarEtiqueta: async (id) => void (tags.find((x) => x.id === id)!.activa = true),
    confirmar: async (lote) => {
      antesDeConfirmar?.();
      const resultados = lote.filas.map((f) => {
        const estado = tx.has(f[0]) ? ("ya_estaba" as const) : ("creado" as const);
        tx.set(f[0], { cuenta: lote.cuentas[f[3]]!, sub: f[4] < 0 ? null : lote.subs[f[4]]!, etiquetas: (f[7]?.e ?? []).map((i) => lote.etiquetas![i]!) });
        return { id: f[0], estado };
      });
      pasos.push(`lote:${lote.filas.length}`);
      return { resultados, creados: resultados.length, ya_estaban: 0, errores: 0 };
    },
    borrar: async (ids) => {
      pasos.push(`borrar:${ids.length}`);
      for (const id of ids) tx.delete(id);
    },
    categorias: async () => structuredClone(cats),
    verCuenta: async (id) => ({ vacia: ![...tx.values()].some((t) => t.cuenta === id), huella: "h" }),
    quitarCuenta: async (id) => cuentas.delete(id),
    verCategoria: async ({ tipo, id }) => {
      const subs = tipo === "categoria" ? cat(id).subcategorias.map((s) => s.id) : [id];
      return { ...vacio, registros: [...tx.values()].filter((t) => t.sub && subs.includes(t.sub)).length };
    },
    quitarCategoria: async ({ tipo, id }) => {
      if (tipo === "categoria") cats.splice(cats.indexOf(cat(id)), 1);
      else for (const c of cats) c.subcategorias = c.subcategorias.filter((s) => s.id !== id);
    },
    etiquetaEnUso: async (id) => [...tx.values()].some((t) => t.etiquetas.includes(id)),
    quitarEtiqueta: async (id) => tags.splice(tags.findIndex((x) => x.id === id), 1),
    dormir: async (ms) => void pasos.push(`dormir:${ms}`),
  };
  return { nube, tx, cuentas, cats, tags, pasos, fallar: (f: (() => void) | null) => (antesDeConfirmar = f) };
}
const catsDe = (): Categoria[] => structuredClone(O.categorias) as unknown as Categoria[];
const archivo = () => {
  const { filas, faltan } = leer(["2027-01-02,-10,PEN,BBVA,Comida,Panadería,,viaje", "2027-01-02,-10,PEN,BBVA,Mascotas,Veterinario,,Viaje;una etiqueta larguísima de verdad", "2027-01-03,-10,PEN,BCP,Mascotas,Juguetes,,"], { crearCategorias: true });
  return { filas: conId(filas), faltan };
};

describe("importar crea lo que falta y luego guarda", () => {
  it("la cuenta, la subcategoría suelta, la categoría con las suyas y las etiquetas, una vez cada una", async () => {
    const f = nubeFalsa({ cats: catsDe() });
    const r = await importar({ ...archivo(), parejas: [], nube: f.nube });
    expect(r).toMatchObject({ creados: 3, fallidos: 0, corte: null });
    expect([...f.cuentas.values()]).toEqual([{ nombre: "BBVA", divisa: "PEN" }]);
    expect(f.cats.map((c) => [c.nombre, c.subcategorias.map((s) => s.nombre)])).toEqual([["Comida", ["Restaurantes", "Panadería"]], ["Otros", ["Varios"]], ["Mascotas", ["Veterinario", "Juguetes"]]]);
    // «viaje» y «Viaje» son la misma, y un nombre largo se queda en las 20 letras que admite la nube.
    expect(f.tags.map((x) => x.nombre)).toEqual(["viaje", "una etiqueta larguís"]);
    expect([...f.tx.values()].some((t) => esNueva(t.cuenta) || esNueva(t.sub))).toBe(false);
    expect(r.creado.registros).toHaveLength(3);
  });

  it("si una cuenta no cabe en el plan no se importa nada y no queda nada a medias", async () => {
    const f = nubeFalsa({ cats: catsDe(), tope: 1 });
    const { filas, faltan } = leer(["2027-01-02,-10,PEN,A,,,,", "2027-01-02,-10,PEN,B,,,,"]);
    expect(await importar({ filas: conId(filas), faltan, parejas: [], nube: f.nube })).toMatchObject({ creados: 0, corte: "requiere_pro" });
    expect([f.cuentas.size, f.tx.size]).toEqual([0, 0]);
  });

  it("un lote que se corta en el camino se repite sin contar dos veces, y espera lo que pide el límite", async () => {
    const f = nubeFalsa({ cats: catsDe() });
    let veces = 0;
    f.fallar(() => {
      if (++veces === 1) throw new ApiError(429, {});
    });
    expect((await importar({ ...archivo(), parejas: [], nube: f.nube })).creados).toBe(3);
    expect(f.pasos).toEqual(["dormir:20000", "lote:3"]);
  });

  it("antes del primer lote queda apuntado todo lo que puede crearse", async () => {
    const f = nubeFalsa({ cats: catsDe() });
    let apuntado: ParaDeshacer | null = null;
    f.fallar(() => expect(apuntado!.registros).toEqual(["tx-2", "tx-3", "tx-4"]));
    await importar({ ...archivo(), parejas: [], nube: f.nube, alApuntar: (p) => (apuntado = p) });
    expect(apuntado!.cuentas).toHaveLength(1);
  });
});

describe("REG-57 · deshacer una importación", () => {
  it("300 filas en la cuenta equivocada se van con un toque, y lo creado con ellas", async () => {
    const f = nubeFalsa({ cats: catsDe() });
    const { filas, faltan } = leer(Array.from({ length: 300 }, (_, i) => `2027-01-02,-${i + 1},PEN,Equivocada,Mascotas,Veterinario,${i},viaje`), { crearCategorias: true });
    const r = await importar({ filas: conId(filas), faltan, parejas: [], nube: f.nube });
    expect(f.tx.size).toBe(300);
    const avance: number[] = [];
    await deshacerImportacion(r.creado, f.nube, (n) => avance.push(n));
    expect([f.tx.size, f.cuentas.size, f.tags.length, f.cats.length]).toEqual([0, 0, 0, 2]);
    expect(avance).toEqual([200, 300]);
  });

  it("lo creado que ya se usa se queda; lo de antes ni se mira", async () => {
    const f = nubeFalsa({ cats: catsDe(), etiquetas: [{ id: "mia", nombre: "Viaje", color: null, activa: false }] });
    const r = await importar({ ...archivo(), parejas: [], nube: f.nube });
    const bbva = [...f.cuentas.keys()][0]!;
    const mascotas = f.cats.find((c) => c.nombre === "Mascotas")!;
    f.tx.set("a-mano", { cuenta: bbva, sub: mascotas.subcategorias[0]!.id, etiquetas: [] });
    await deshacerImportacion(r.creado, f.nube);
    expect([...f.tx.keys()]).toEqual(["a-mano"]);
    expect(f.cuentas.size).toBe(1);
    expect(f.cats.map((c) => [c.nombre, c.subcategorias.map((s) => s.nombre)])).toEqual([["Comida", ["Restaurantes"]], ["Otros", ["Varios"]], ["Mascotas", ["Veterinario"]]]);
    expect(f.tags.map((x) => x.id)).toEqual(["mia"]);
  });

  it("si la nube falla lo dice, y volver a pedirlo termina", async () => {
    const f = nubeFalsa({ cats: catsDe() });
    const r = await importar({ ...archivo(), parejas: [], nube: f.nube });
    const { borrar } = f.nube;
    f.nube.borrar = async () => Promise.reject(new ApiError(409, {}));
    await expect(deshacerImportacion(r.creado, f.nube)).rejects.toThrow();
    f.nube.borrar = borrar;
    await deshacerImportacion(r.creado, f.nube);
    expect(f.tx.size).toBe(0);
  });
});

describe("REG-57 · durante 24 horas, en esta cuenta", () => {
  const p: ParaDeshacer = { registros: ["1", "2"], cuentas: [], categorias: [], subcategorias: [], etiquetas: [] };
  const AHORA = 1_800_000_000_000;
  const almacen = () => {
    const m = new Map<string, string>();
    return { m, getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v), removeItem: (k: string) => void m.delete(k) };
  };
  const entrar = (correo: string, equipoCompartido = false) => vi.stubGlobal("fetch", async () => Response.json({ correo, equipoCompartido }));
  afterEach(() => vi.unstubAllGlobals());

  it("lo guardado vale 24 horas, y no de otra cuenta ni con otra forma", () => {
    const raw = JSON.stringify({ de: 7, en: AHORA, ...p });
    expect(leerApunte(raw, 7, AHORA + VIDA_MS - 1)?.registros).toEqual(["1", "2"]);
    expect(leerApunte(raw, 7, AHORA + VIDA_MS)).toBeNull();
    expect(leerApunte(raw, 8, AHORA)).toBeNull();
    expect(leerApunte("no es json", 7, AHORA)).toBeNull();
    expect(leerApunte(JSON.stringify({ de: 7, en: AHORA, registros: ["1"] }), 7, AHORA)).toBeNull();
  });

  it("se guarda sin el correo escrito y otra cuenta no lo ve", async () => {
    const a = almacen();
    entrar("ana@yala.test");
    (await abrirApuntes(() => a)).guardar(p, AHORA);
    expect(a.m.get(CLAVE)).not.toContain("ana");
    entrar("luis@yala.test");
    expect((await abrirApuntes(() => a)).leer(AHORA)).toBeNull();
  });

  it("en un equipo compartido no se escribe, y dura lo que la página", async () => {
    const a = almacen();
    entrar("eva@yala.test", true);
    const x = await abrirApuntes(() => a);
    x.guardar(p, AHORA);
    expect(a.m.size).toBe(0);
    expect(x.leer(AHORA)?.registros).toEqual(["1", "2"]);
    x.reponer(null);
    expect(x.leer(AHORA)).toBeNull();
  });
});
