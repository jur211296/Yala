/** Las reglas de Nuevo registro, favoritos y la lectura con IA que en la app son lógica pura (YAL-867), con los ejemplos de los tickets. */
import { describe, expect, it } from "vitest";
import { ApiError, cambiosDeOrden, llevarFavorito, type Favorito, type Movimiento, type Propuesta } from "../../src/client/app/api";
import { faltaParaGuardar } from "../../src/client/app/apuntar/falta";
import { avisoDeFaltantes, escalaDePagina, esHeic, esPdf, leerTanda, porLeer, type Foto } from "../../src/client/app/apuntar/fotos";
import { casan, categoriasRecientes, detectar, porUso, sinMencion } from "../../src/client/app/apuntar/menciones";
import { casaPorPalabra } from "../../src/client/app/apuntar/palabras";
import { borradorDe, estaCompleta, marcadas, porDia, sumaDe, sumarLectura, type Borrador } from "../../src/client/app/apuntar/propuestas";
import { destinoSugerido, montoVale, pasosDe, puedeSeguir, type Respuestas } from "../../src/client/app/favoritos/pasos";
import { tNuevo } from "../../src/client/i18n/areas/nuevo-registro";

// Lo que usa el navegador se carga aparte: estas pruebas se tipan sin DOM.
const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const { guardarAMedias, leerAMedias, tieneContenido, VIDA_MS } = await cargar("apuntar/borradorLocal.ts");
const { porCrear } = await cargar("apuntar/SelectorEtiquetas.tsx");
const { conSusLineas } = await cargar("apuntar/SelectorCuenta.tsx");
const { necesidadDe } = await cargar("Favoritos.tsx");

describe("NUEVO-17 · lo que quedó a medias", () => {
  const caja = () => {
    const m = new Map<string, string>();
    return { m, getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v), removeItem: (k: string) => void m.delete(k) };
  };
  const vacio = { tipo: "gasto", importe: "", descripcion: "", subcategoria: "", cuenta: "bcp", destino: "", fecha: "2027-01-15", divisa: null, etiquetas: [], necesidad: null, parte: null };
  const laptop = { ...vacio, importe: "1200", descripcion: "Laptop" };

  it("la cuenta y el día solos no son nada que perder; el monto, la descripción, la categoría o una etiqueta, sí", () => {
    expect(tieneContenido(vacio)).toBe(false);
    for (const mas of [{ importe: "5" }, { descripcion: "x" }, { subcategoria: "s" }, { etiquetas: ["e"] }]) expect(tieneContenido({ ...vacio, ...mas })).toBe(true);
  });
  it("se recupera antes de 24 horas y después no; otra persona del mismo navegador no lo ve", () => {
    const a = caja();
    guardarAMedias(a, "ana", laptop, 1000);
    expect(leerAMedias(a, "luis", 2000)).toBeNull();
    expect(leerAMedias(a, "ana", 1000 + VIDA_MS - 1)).toEqual(laptop);
    expect(leerAMedias(a, "ana", 1000 + VIDA_MS)).toBeNull();
    expect(a.m.size).toBe(0);
  });
  it("vaciarlo o guardarlo lo borra, y algo que no se entiende se descarta", () => {
    const a = caja();
    guardarAMedias(a, "ana", laptop);
    guardarAMedias(a, "ana", vacio);
    expect(a.m.size).toBe(0);
    guardarAMedias(a, "ana", { ...laptop, fecha: "ayer" });
    expect(leerAMedias(a, "ana")).toBeNull();
  });
});

describe("NUEVO-16 · «#», «!» y «@»", () => {
  it("manda la última palabra, y al elegir se quita desde el signo", () => {
    expect(detectar("Almuerzo #va")).toEqual({ signo: "#", consulta: "va", desde: 9 });
    expect(sinMencion("Almuerzo #va", detectar("Almuerzo #va")!)).toBe("Almuerzo");
    expect(detectar("@")).toEqual({ signo: "@", consulta: "", desde: 0 });
    for (const x of ["", "Almuerzo", "#va con Luis", "ana@correo.com", "Almuerzo ! "]) expect(detectar(x), x).toBeNull();
  });
  it("hasta cinco, sin tildes, y primero lo que empieza así o se usó hace menos", () => {
    const n = (x: string) => x;
    expect(casan(["Súper", "El super", "Taxi"], "sup", n)).toEqual(["Súper", "El super"]);
    expect(casan(["a1", "a2", "a3", "a4", "a5", "a6"], "a", n)).toHaveLength(5);
    expect(porUso(["Efectivo", "BCP", "Visa"], n, ["Visa", "BCP"])).toEqual(["Visa", "BCP", "Efectivo"]);
  });
  it("una etiqueta nueva se puede crear si no existe ya, con o sin «#»", () => {
    expect(porCrear([{ id: "1", nombre: "Vacaciones" }], "vacaciones")).toBeNull();
    expect(porCrear([{ id: "1", nombre: "Vacaciones" }], "#Playa")).toBe("Playa");
    expect(porCrear([], "  ")).toBeNull();
  });
});

describe("la lista de categorías y la de cuentas", () => {
  const mov = (subcategoria_id: string | null, tipo = "gasto") => ({ tipo, subcategoria_id }) as Movimiento;
  it("NUEVO-14 · «Recientes»: hasta ocho, sin repetir, del mismo tipo y a la vista", () => {
    const uso = [mov("a"), mov("b"), mov("a"), mov("sueldo", "ingreso"), mov(null), mov("oculta"), ..."cdefghij".split("").map((x) => mov(x))];
    expect(categoriasRecientes(uso, "gasto", new Set("abcdefghij".split("")))).toEqual("abcdefgh".split(""));
  });
  it("NUEVO-25 · «uber» encuentra «Taxis y apps»; una letra sola o una categoría renombrada, no", () => {
    expect(["Taxis y apps", "Restaurantes", "Mi taxi"].filter((x) => casaPorPalabra(x, "uber", "es"))).toEqual(["Taxis y apps"]);
    expect(casaPorPalabra("Taxis y apps", "u", "es")).toBe(false);
  });
  it("NUEVO-24 · cada línea va debajo de su tarjeta", () => {
    expect(conSusLineas([{ id: "visa-usd", linea_de: "visa" }, { id: "bcp", linea_de: null }, { id: "visa", linea_de: null }]).map((c: { id: string }) => c.id)).toEqual(["bcp", "visa", "visa-usd"]);
  });
});

describe("NUEVO-28 · «Para guardar, falta…»", () => {
  it("dice todo lo que falta de una vez, y con todo no dice nada", () => {
    expect(faltaParaGuardar({ monto: false, cuentas: { cuenta: "" }, categoria: false })).toBe("Para guardar, falta el monto, la cuenta y la categoría");
    expect(faltaParaGuardar({ monto: true, cuentas: { cuenta: "bcp" }, categoria: false })).toBe("Para guardar, falta la categoría");
    expect(faltaParaGuardar({ monto: true, cuentas: { cuenta: "bcp" }, categoria: true })).toBeNull();
  });
  it("en una transferencia, las dos cuentas, y que sean distintas", () => {
    expect(faltaParaGuardar({ monto: true, cuentas: { origen: "bcp", destino: "" }, categoria: true })).toContain(tNuevo.faltaDestino);
    expect(faltaParaGuardar({ monto: true, cuentas: { origen: "bcp", destino: "bcp" }, categoria: true })).toBe(tNuevo.dosDistintas);
  });
});

describe("los favoritos", () => {
  const fav = (id: string, orden: number, mas: Partial<Favorito> = {}): Favorito => ({ id, nombre: id, tipo: "gasto", importe: null, nota: null, cuenta: null, destino: null, subcategoria: null, etiquetas: [], naturaleza: null, divisa: null, orden, ...mas });
  const tres = [fav("cafe", 0), fav("taxi", 1), fav("cena", 2)];

  it("NUEVO-37 · arrastrar «cena» arriba guarda el orden nuevo de los tres", () => {
    const despues = llevarFavorito(tres, "cena", 0);
    expect(despues.map((f) => f.id)).toEqual(["cena", "cafe", "taxi"]);
    expect(cambiosDeOrden(tres, despues)).toEqual([{ id: "cena", orden: 0 }, { id: "cafe", orden: 1 }, { id: "taxi", orden: 2 }]);
    expect(llevarFavorito(tres, "cafe", 99).map((f) => f.id)).toEqual(["taxi", "cena", "cafe"]);
    expect(cambiosDeOrden(tres, llevarFavorito(tres, "taxi", 1))).toEqual([]);
  });
  it("NUEVO-34 · la fila dice la necesidad propia o la de su categoría, y solo en un gasto", () => {
    const cats = [{ id: "c", nombre: "Comida", es_ingreso: false, subcategorias: [{ id: "s", nombre: "Mercado", naturaleza: "esencial" }] }] as never;
    expect(necesidadDe(fav("x", 0, { subcategoria: "s", naturaleza: "opcional" }), cats)).toBe("opcional");
    expect(necesidadDe(fav("x", 0, { subcategoria: "s" }), cats)).toBe("esencial");
    expect(necesidadDe(fav("x", 0, { tipo: "ingreso", subcategoria: "s" }), cats)).toBeNull();
  });
  it("NUEVO-35 · las preguntas del asistente: sin tipo con «Solo gastos», y con destino en una transferencia", () => {
    expect(pasosDe("gasto", false)).toEqual(["tipo", "categoria", "nombre", "monto", "cuenta", "resumen"]);
    expect(pasosDe("gasto", true)[0]).toBe("categoria");
    expect(pasosDe("transferencia", false)).toEqual(["tipo", "nombre", "monto", "cuenta", "destino", "resumen"]);
    const r: Respuestas = { tipo: "gasto", subcategoria: "", nombre: "", monto: "", cuenta: "", destino: "" };
    expect(puedeSeguir("nombre", r)).toBe(false);
    expect(puedeSeguir("monto", r)).toBe(true);
    expect(puedeSeguir("resumen", { ...r, nombre: "Cena" })).toBe(true);
    expect(puedeSeguir("destino", { ...r, tipo: "transferencia", cuenta: "a", destino: "a" })).toBe(false);
    expect(destinoSugerido("a", "a", ["a", "b"])).toBe("b");
  });
  it("NUEVO-38 · el monto acepta miles y sumas", () => {
    for (const x of ["1,200", "12+8", "1,200.50", ""]) expect(montoVale(x), x).toBe(true);
    for (const x of ["abc", "0", "5-5"]) expect(montoVale(x), x).toBe(false);
  });
});

describe("NUEVO-42 y NUEVO-51 · varias fotos y PDF", () => {
  const foto = (clave: number, estado: Foto["estado"] = "lista"): Foto => ({ clave, url: `u${clave}`, nombre: `Foto ${clave}`, estado });
  const correr = async (fotos: Foto[], falla: Record<number, ApiError>) => {
    const leidas: number[] = [];
    const estados = new Map(fotos.map((f) => [f.clave, f.estado]));
    const r = await leerTanda(
      fotos,
      async (f) => {
        leidas.push(f.clave);
        if (falla[f.clave]) throw falla[f.clave];
        return f.clave;
      },
      (c, e) => void estados.set(c, e),
    );
    return { ...r, pedidas: leidas, fotos: fotos.map((f) => ({ ...f, estado: estados.get(f.clave)! })) };
  };
  const deEstado = (e: string) => `estado:${e}`;

  it("un PDF de 4 páginas se lee entero, en orden", async () => {
    const r = await correr([1, 2, 3, 4].map((n) => foto(n)), {});
    expect(r.leidas.map((l) => l.r)).toEqual([1, 2, 3, 4]);
    expect(avisoDeFaltantes(r.fotos, null, deEstado as never)).toBeNull();
  });
  it("si falla la segunda se leen las demás, y reintentar pide solo esa", async () => {
    const r = await correr([1, 2, 3, 4].map((n) => foto(n)), { 2: new ApiError(503, { error: "no_disponible" }) });
    expect(r.pedidas).toEqual([1, 2, 3, 4]);
    expect(avisoDeFaltantes(r.fotos, "no_disponible", deEstado as never)).toBe("1 foto no se pudo leer.");
    const otra = await correr(r.fotos, {});
    expect(otra.pedidas).toEqual([2]);
    expect(porLeer(otra.fotos)).toEqual([]);
  });
  it("con el cupo del día agotado no se piden las que siguen, y se dice cuántas quedaron", async () => {
    const r = await correr([1, 2, 3, 4].map((n) => foto(n)), { 3: new ApiError(429, { error: "limite", motivo: "dia" }) });
    expect(r.pedidas).toEqual([1, 2, 3]);
    expect(avisoDeFaltantes(r.fotos, "dia", deEstado as never)).toBe("Llegaste al límite de hoy: quedaron 2 sin leer.");
  });
  it("reconoce un PDF y un HEIC por su tipo o por su nombre", () => {
    expect(esPdf({ type: "application/pdf", name: "x" })).toBe(true);
    expect(esPdf({ type: "", name: "Estado.PDF" })).toBe(true);
    expect(esPdf({ type: "image/png", name: "x.pdf" })).toBe(false);
    expect(esHeic({ type: "", name: "IMG_1.HEIC" })).toBe(true);
    expect(esHeic({ type: "image/jpeg", name: "a.jpg" })).toBe(false);
  });
  it("una página se pinta con el lado mayor de una foto", () => {
    expect(595 * escalaDePagina(595, 842, 1536)).toBeCloseTo(1085.4, 1);
    expect(842 * escalaDePagina(595, 842, 1536)).toBeCloseTo(1536);
  });
});

describe("NUEVO-46 y NUEVO-48 · revisar varios y sumar otra lectura", () => {
  const propuesta = (mas: Partial<Propuesta> = {}): Propuesta => ({ tipo: "gasto", importe: 20, divisa: "PEN", fecha: "2027-01-14", descripcion: "Taxi", cuenta: "bcp", cuentaPor: null, pago: null, subcategoria: "s", etiquetas: [], etiquetasNuevas: [], ...mas }) as Propuesta;
  const visibles = { cuentas: new Set(["bcp"]), subcategorias: new Set(["s"]) };
  const b = (clave: number, mas: Partial<Propuesta> = {}, y: Partial<Borrador> = {}): Borrador => ({ ...borradorDe(propuesta(mas), clave, visibles, "2027-01-15"), ...y });
  const divisaDe = (x: Borrador) => x.divisa ?? "PEN";

  it("el total es el de lo marcado, y con monedas mezcladas no hay total", () => {
    const tres = [b(1), b(2, { importe: 84.2 }), b(3, { importe: 100 }, { fuera: true })];
    expect(marcadas(tres).map((x) => x.clave)).toEqual([1, 2]);
    expect(sumaDe(marcadas(tres), divisaDe)).toEqual({ total: 104.2, divisa: "PEN" });
    expect(sumaDe([b(1), b(2, { divisa: "USD" })], divisaDe)).toBeNull();
  });
  it("lo guardado ya no cuenta como marcado, y sin cuenta está incompleta", () => {
    expect(marcadas([b(1, {}, { estado: "guardado" }), b(2)]).map((x) => x.clave)).toEqual([2]);
    expect(estaCompleta(b(1))).toBe(true);
    expect(estaCompleta(b(1, { cuenta: null }))).toBe(false);
  });
  it("un bloque por día, el más reciente arriba", () => {
    expect(porDia([b(1, { fecha: "2027-01-09" }), b(2), b(3, { fecha: "2027-01-09" })]).map((d) => [d.fecha, d.suyas.map((x) => x.clave)])).toEqual([["2027-01-14", [2]], ["2027-01-09", [1, 3]]]);
  });
  it("otra grabación se añade a lo leído, sin repetir lo que ya estaba", () => {
    const r = sumarLectura([b(1), b(2, { descripcion: "Menú", importe: 15 })], [b(3), b(4, { descripcion: "Café", importe: 8 })]);
    expect(r.borradores.map((x) => x.clave)).toEqual([1, 2, 4]);
    expect(r.repetidos).toBe(1);
  });
});
