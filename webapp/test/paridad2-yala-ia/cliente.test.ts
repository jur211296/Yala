/**
 * YAL-861 en la página: la conversación que se guarda hasta que cambia el día, las preguntas que quedan, lo dicho en los formularios, los
 * temas y los textos.
 */
import { readFileSync } from "node:fs";
import { afterEach, describe, expect, it, vi } from "vitest";
import type { CosaQueCrear as CosaApi, ModoDeChat as ModoApi, RespuestaDeChat as RespuestaApi } from "../../src/client/app/api";
import type { CosaQueCrear, ModoDeChat, RespuestaDeChat } from "../../src/worker/ia";
import { ApiError, estadoDeErrorIA } from "../../src/client/app/api";
import type { Dicho } from "../../src/client/app/yala-ia/intencion";
import { masRepetidas, temasDe } from "../../src/client/app/yala-ia/temas";
import { TEXTOS as REPORTES } from "../../src/client/i18n/areas/reportes";
import { TEXTOS } from "../../src/client/i18n/areas/yala-ia";

// Estos tocan la página (`window`, JSX): se cargan aparte, como en las otras pruebas, para no mezclar sus tipos con los del Worker.
const DE = new URL("../../src/client/app/yala-ia/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, DE).href);
interface Almacen {
  getItem(k: string): string | null;
  setItem(k: string, v: string): void;
  removeItem(k: string): void;
  key(i: number): string | null;
  readonly length: number;
}
type Mensaje = { id: string; de: string; [k: string]: unknown };
const { anotarPregunta, borrarConversaciones, diaDelCupo, guardarConversacion, leerConversacion, mensaje, preguntasQueQuedan, turnosPara } = (await cargar("conversacion.ts")) as {
  anotarPregunta(a: Almacen, persona: string, agotadas: boolean, dia: string): number;
  borrarConversaciones(a: Almacen): void;
  diaDelCupo(ms: number): string;
  guardarConversacion(a: Almacen, persona: string, m: Mensaje[], hoy: string): void;
  leerConversacion(a: Almacen, persona: string, hoy: string): Mensaje[];
  mensaje(c: object): Mensaje;
  preguntasQueQuedan(a: Almacen, persona: string, dia: string): number;
  turnosPara(m: Mensaje[], frase: string): { rol: string; texto: string }[];
};
const { cuentaInicial, favoritoInicial, gastoInicial, pagoInicial, presupuestoInicial, proximoDia } = (await cargar("inicial.ts")) as {
  cuentaInicial(d: Dicho): object;
  favoritoInicial(d: Dicho): object;
  gastoInicial(d: Dicho, hoy: string): object;
  pagoInicial(d: Dicho, hoy: string): object;
  presupuestoInicial(d: Dicho): object;
  proximoDia(hoy: string, dia: number): string;
};
const { cambiarPermisos, permisoLocal } = (await cargar("permisos.ts")) as {
  cambiarPermisos(c: { permiso: string; dado: boolean }): Promise<{ chat: boolean }>;
  permisoLocal(a: Almacen, persona: string): { captura: boolean; chat: boolean };
};

function almacen(): Almacen & { m: Map<string, string> } {
  const m = new Map<string, string>();
  return {
    m,
    get length() {
      return m.size;
    },
    key: (i) => [...m.keys()][i] ?? null,
    getItem: (k) => m.get(k) ?? null,
    setItem: (k, v) => void m.set(k, v),
    removeItem: (k) => void m.delete(k),
  };
}

const tu = (texto: string): Mensaje => mensaje({ de: "tu", texto });
const yala = (texto: string): Mensaje => mensaje({ de: "yala", tipo: "texto", texto });

describe("BAN-43 · la conversación sobrevive a recargar y termina con el día", () => {
  it("la de hoy vuelve; mañana ya no está, y es de cada persona", () => {
    const a = almacen();
    const m = [tu("¿Cuánto gasté?"), yala("S/ 20")];
    guardarConversacion(a, "ana", m, "2027-01-15");
    expect(leerConversacion(a, "ana", "2027-01-15")).toEqual(m);
    expect(leerConversacion(a, "luis", "2027-01-15")).toEqual([]);
    expect(leerConversacion(a, "ana", "2027-01-16")).toEqual([]);
    expect(a.m.size).toBe(0);
  });

  it("al cerrar sesión se borran las conversaciones, y solo ellas", () => {
    const a = almacen();
    guardarConversacion(a, "ana", [tu("x")], "2027-01-15");
    guardarConversacion(a, "luis", [tu("y")], "2027-01-15");
    a.setItem("otra", "1");
    borrarConversaciones(a);
    expect([...a.m.keys()]).toEqual(["otra"]);
  });

  it("una tarjeta a medio guardar vuelve por guardar, y lo que no se entiende se deja fuera", () => {
    const a = almacen();
    a.setItem("yala.ia.chat.ana", JSON.stringify({ dia: "2027-01-15", mensajes: [{ id: "1", de: "yala", tipo: "tarjetas", repetidos: {}, borradores: [{ estado: "guardando" }] }, { id: "2", de: "yala", tipo: "raro" }, 7] }));
    expect(leerConversacion(a, "ana", "2027-01-15")).toEqual([expect.objectContaining({ id: "1", borradores: [{ estado: "editando" }] })]);
    a.setItem("yala.ia.chat.ana", "{");
    expect(leerConversacion(a, "ana", "2027-01-15")).toEqual([]);
  });

  it("a la IA viajan las preguntas contestadas y la frase nueva, no las tarjetas ni los formularios", () => {
    const m = [tu("Crea una cuenta"), mensaje({ de: "yala", tipo: "crear", que: "cuenta", dicho: {}, hecho: false }), tu("¿Cuánto gasté?"), yala("S/ 20")];
    expect(turnosPara(m, "¿Y ayer?")).toEqual([
      { rol: "usuario", texto: "¿Cuánto gasté?" },
      { rol: "yala", texto: "S/ 20" },
      { rol: "usuario", texto: "¿Y ayer?" },
    ]);
  });
});

describe("BAN-49 · las preguntas que quedan", () => {
  it("75 al día, se descuentan y se renuevan con el día UTC", () => {
    const a = almacen();
    expect(preguntasQueQuedan(a, "ana", "2027-01-15")).toBe(75);
    for (let i = 0; i < 65; i++) anotarPregunta(a, "ana", false, "2027-01-15");
    expect(preguntasQueQuedan(a, "ana", "2027-01-15")).toBe(10);
    expect(preguntasQueQuedan(a, "luis", "2027-01-15")).toBe(75);
    expect(preguntasQueQuedan(a, "ana", "2027-01-16")).toBe(75);
    // Las 20:00 del 15 en Lima ya son el 16 para el gateway.
    expect(diaDelCupo(Date.parse("2027-01-15T20:00:00-05:00"))).toBe("2027-01-16");
  });

  it("si el gateway dice que se acabaron, manda él", () => {
    const a = almacen();
    expect(anotarPregunta(a, "ana", true, "2027-01-15")).toBe(0);
    expect(preguntasQueQuedan(a, "ana", "2027-01-15")).toBe(0);
    expect(anotarPregunta(a, "ana", false, "2027-01-15")).toBe(0);
  });
});

describe("BAN-41 · lo dicho llega al formulario", () => {
  it("un presupuesto y una cuenta", () => {
    expect(presupuestoInicial({ nombre: "Comida", monto: 600, periodo: "monthly", subcategorias: ["a", "b"] })).toEqual({ nombre: "Comida", limite: "600", periodo: "monthly", subcategorias: ["a", "b"] });
    expect(cuentaInicial({ nombre: "Viajes", tipoDeCuenta: "Cuenta de ahorros", divisa: "USD", monto: 44.9 })).toEqual({ nombre: "Viajes", tipo: "Cuenta de ahorros", divisa: "USD", saldo: "44.90" });
  });

  it("un pago empieza la próxima vez que toca", () => {
    expect(pagoInicial({ nombre: "Netflix", monto: 44.9, frecuencia: "monthly", dia: 5 }, "2027-01-15")).toMatchObject({ nombre: "Netflix", monto: "44.90", frecuencia: "monthly", cada: 1, fecha: "2027-02-05", dia_del_mes: 5 });
    expect(pagoInicial({ frecuencia: "once" }, "2027-01-15")).toEqual({ recurrente: false });
    expect(proximoDia("2027-01-15", 15)).toBe("2027-01-15");
    expect(proximoDia("2027-12-20", 5)).toBe("2028-01-05");
    expect(proximoDia("2027-02-10", 31)).toBe("2027-02-28");
    expect(proximoDia("2027-01-31", 30)).toBe("2027-02-28");
  });

  it("un favorito y un gasto de grupo", () => {
    expect(favoritoInicial({ nombre: "Menú", monto: 15, tipoDeFavorito: "gasto", subcategorias: ["r"] })).toEqual({ nombre: "Menú", tipo: "gasto", importe: 15, subcategoria: "r" });
    expect(gastoInicial({ monto: 80, nombre: "Taxi" }, "2027-01-15")).toEqual({ importe: "80", divisa: null, descripcion: "Taxi", fecha: "2027-01-15" });
  });
});

describe("BAN-45 · los temas, con los nombres de la persona", () => {
  it("presupuestos y pagos solo si tiene; los de apuntar se escriben en la caja", () => {
    const vacio = temasDe({ categorias: [], subcategorias: [], presupuestos: [], pagos: [] });
    expect(vacio).toHaveLength(2);
    const todo = temasDe({ categorias: ["Hogar"], subcategorias: ["Café", "Taxi", "Luz"], presupuestos: ["Alquiler"], pagos: ["Netflix"] });
    expect(todo).toHaveLength(4);
    expect(todo.map((x) => x.ejemplos.map((e) => e.texto).join(" ")).join(" ")).toMatch(/Hogar.*Alquiler.*Netflix.*Café.*Taxi/);
    expect(todo[3]!.ejemplos.every((e) => !e.envia)).toBe(true);
    expect(todo.slice(0, 3).every((x) => x.ejemplos.every((e) => e.envia))).toBe(true);
  });

  it("las subcategorías, de la que más se apunta a la que menos", () => expect(masRepetidas(["Taxi", null, "Café", "Café"])).toEqual(["Café", "Taxi"]));
});

describe("los permisos en la página", () => {
  it("una cuenta solo de Grupos guarda el suyo en el navegador, y empieza en no", () => {
    const a = almacen();
    expect(permisoLocal(a, "ana").captura).toBe(false);
    a.setItem("yala.ia.permiso.ana", "si");
    expect(permisoLocal(a, "ana")).toMatchObject({ captura: true, chat: false });
    expect(permisoLocal(a, "luis").captura).toBe(false);
  });

  it("el 403 del permiso no se confunde con el del plan", () => {
    expect(estadoDeErrorIA(new ApiError(403, { error: "permiso", permiso: "chat" }))).toBe("permiso");
    expect(estadoDeErrorIA(new ApiError(403, { error: "requiere_pro" }))).toBe("pro");
  });
});

describe("textos", () => {
  it("BAN-50 · el saludo no manda al iPhone y avisa de que puede fallar", () => {
    for (const t of Object.values(TEXTOS)) {
      for (const x of [t.saludo, t.puedeFallar, t.anotarTitulo, t.preguntarTitulo, t.crearTitulo]) expect(x).not.toMatch(/iPhone/);
    }
    expect(TEXTOS.es.puedeFallar).toBe("Yala IA puede cometer errores.");
  });

  it("EST-74 · el botón usa el nombre de la IA en cada idioma", () => {
    expect(REPORTES.de.preguntale).toBe("Yala KI fragen");
    expect(REPORTES.en.preguntale).toBe("Ask Yala AI");
  });

  it("«Comercios en común»: la web no envía ninguno", () => {
    const worker = readFileSync(new URL("../../src/worker/rutasEscritura.ts", import.meta.url), "utf8");
    expect(worker).not.toMatch(/merchant-directory|comercios-comun/);
  });

  it("los tipos que la página repite son los del Worker", () => {
    const uno: ModoApi extends ModoDeChat ? (ModoDeChat extends ModoApi ? true : false) : false = true;
    const dos: CosaApi extends CosaQueCrear ? (CosaQueCrear extends CosaApi ? true : false) : false = true;
    const tres: RespuestaDeChat["tipo" & keyof RespuestaDeChat] extends RespuestaApi["tipo" & keyof RespuestaApi] ? true : false = true;
    expect([uno, dos, tres]).toEqual([true, true, true]);
  });
});

describe("guardar un permiso cuando la respuesta se pierde", () => {
  afterEach(() => vi.unstubAllGlobals());
  const conCuenta = (chat: boolean) =>
    vi.stubGlobal("fetch", (_: string, o: { method?: string }) =>
      Promise.resolve(o.method === "POST" ? new Response("{}", { status: 503 }) : new Response(JSON.stringify({ captura: false, chat, estadisticas: false }))),
    );

  it("si la cuenta ya lo tiene quitado, es que se guardó", async () => {
    conCuenta(false);
    expect((await cambiarPermisos({ permiso: "chat", dado: false })).chat).toBe(false);
  });

  it("si la cuenta sigue igual, es un error", async () => {
    conCuenta(true);
    await expect(cambiarPermisos({ permiso: "chat", dado: false })).rejects.toThrow();
  });
});
