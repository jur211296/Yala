/** Las pantallas de administrar, invitar, entrar e importar en Grupos (YAL-934): el ejemplo de cada ticket, como en la app. */
import { readFileSync } from "node:fs";
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { beforeAll, describe, expect, it, vi } from "vitest";
import { ApiError, type GrupoDetalle, type GrupoTarjeta } from "../../src/client/app/api";
import { deudasDe, leerGrupo } from "../../src/client/app/importarGrupo";
import { TEXTOS, tAdmin as tx } from "../../src/client/i18n/areas/grupos-administrar";

vi.mock("../../src/client/app/Shell", () => ({ NoCargo: () => null, Desactualizado: () => null, ultimoPedido: () => () => () => undefined }));
// Sin navegador, la hoja es solo lo de dentro.
vi.mock("../../src/client/app/Hoja", async (original) => ({ ...(await original<object>()), Hoja: ({ children }: { children: unknown }) => children }));
vi.mock("../../src/client/app/navegacion", async (original) => ({ ...(await original<object>()), usePaso: () => ({ url: "/", capas: [], debajo: null, texto: "", desde: null }) }));
const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const llano = (s: string) => s.replace(/[\u2009\u202f\u00a0]/g, " ").replace(/&quot;/g, '"');
const pintar = (c: unknown, props: object) => llano(renderToStaticMarkup(createElement(c as never, props as never)));
const nada = () => undefined;
const ir = { saldar: nada, saldos: nada };

const m = (clave: string, nombre: string, extra: object = {}) => ({ clave, nombre, rol: "member", esTu: clave === "ana", ...extra });
const deuda = (de: string, a: string, importe: number, divisa = "PEN") => ({ de: NOMBRE[de]!, a: NOMBRE[a]!, deClave: de, aClave: a, deTi: de === "ana", aTi: a === "ana", importe, divisa });
const NOMBRE: Record<string, string> = { ana: "Ana", bruno: "Bruno", carla: "Carla" };
const gasto = (extra: object = {}) => ({ id: "g1", descripcion: "Cena", nota: null, importe: 90, divisa: "PEN", fecha: "2026-12-10T17:00:00Z", pagadoPor: "Ana", pagadoPorClave: "ana", pagasteTu: true, tuParte: 30, categoria: null, saldoInicial: false, saldado: false, partes: [], reparto: { tipo: "equal", nombre: null, esTu: false }, ...extra });
const saldo = (id: string, debe: string, aQuien: string, importe = 150, divisa = "PEN") => gasto({ id, descripcion: "Saldo inicial", importe, divisa, pagadoPor: NOMBRE[aQuien], pagadoPorClave: aQuien, saldoInicial: true, partes: [{ clave: aQuien, nombre: NOMBRE[aQuien], esTu: false, importe: 0, pago: true }, { clave: debe, nombre: NOMBRE[debe], esTu: false, importe, pago: false }] });
const grupo = (extra: object = {}): GrupoDetalle =>
  ({
    id: "g", nombre: "Viaje a Cusco", divisa: "PEN", archivado: false, incompleto: false, menosPagos: true, unaSolaMoneda: null, repartoPorDefecto: "equal",
    miembros: [m("ana", "Ana", { rol: "admin", dueno: true }), m("bruno", "Bruno"), m("carla", "Carla")], ordenReparto: [], salieron: [], pendientes: [],
    puedeGestionar: true, soyAdmin: true, soyDueno: true, puedeEscribir: true, puedeCorregir: true, puedeInvitar: true, divisas: ["PEN", "USD"],
    deudas: [], deudasPares: null, hayDeudas: false, herederos: [{ clave: "bruno", nombre: "Bruno" }, { clave: "carla", nombre: "Carla" }],
    saldos: [], gastos: [], pagos: [], yo: "ana", tasas: {}, presupuesto: null, resumen: { vacio: true }, miBalance: [], banda: {}, ...extra,
  }) as unknown as GrupoDetalle;

let A: Record<string, any>, T: Record<string, any>, U: Record<string, any>, S: Record<string, any>, D: Record<string, any>, G: Record<string, any>, L: Record<string, any>;
beforeAll(async () => {
  (globalThis as { React?: unknown }).React = (await import("react")).default;
  // Una a una: se importan entre ellas, y en paralelo se esperan para siempre.
  L = await cargar("Grupos.tsx");
  G = await cargar("GrupoGestion.tsx");
  A = await cargar("GrupoAdministrar.tsx");
  T = await cargar("TraerGrupo.tsx");
  U = await cargar("Unirse.tsx");
  S = await cargar("SalirDeTodos.tsx");
  D = await cargar("almacenDeGrupos.ts");
}, 30_000);

/** Un almacén de mentira. */
function caja(): Storage {
  const d = new Map<string, string>();
  return { getItem: (k) => d.get(k) ?? null, setItem: (k, v) => void d.set(k, v), removeItem: (k) => void d.delete(k), key: (i) => [...d.keys()][i] ?? null, clear: () => d.clear(), get length() { return d.size; } } as Storage;
}

describe("GRU-12 · opciones", () => {
  const o = (soyDueno: boolean) => pintar(A.OpcionesDelGrupo, { soyDueno, valor: { menosPagos: true, unaMoneda: false, reparto: "equal" }, onChange: nada });
  it("un administrador que no creó el grupo ve «una sola moneda» apagada, y por qué", () => {
    expect(o(false)).toContain(tx.soloDueno);
    expect(o(false)).toContain("disabled");
    expect(o(true)).not.toContain("disabled");
    expect(o(true)).toContain(tx.unaMonedaNota);
  });
  it("solo manda lo que cambió, y «una sola moneda» solo quien lo creó", () => {
    const nuevas = { menosPagos: false, unaMoneda: true, reparto: "shares" };
    expect(A.cambiosDeOpciones(grupo(), nuevas)).toEqual({ menosPagos: false, unaSolaMoneda: true, reparto: "shares" });
    expect(A.cambiosDeOpciones(grupo({ soyDueno: false }), nuevas)).toEqual({ menosPagos: false, reparto: "shares" });
    expect(A.cambiosDeOpciones(grupo(), A.opcionesDe(grupo()))).toEqual({});
  });
  it("la moneda aparece al encenderla, sin guardar", () => {
    expect(G.puedeCambiarMoneda(grupo())).toBe(false);
    expect(G.puedeCambiarMoneda(grupo(), true)).toBe(true);
    expect(G.puedeCambiarMoneda(grupo({ soyDueno: false }), true)).toBe(false);
  });
});

describe("GRU-13 · presupuesto", () => {
  const con = grupo({ gastos: [gasto({ importe: 478 })] });
  it("S/ 3,000 con S/ 478 gastados: quedarían S/ 2,522; con S/ 400 se pasarían por S/ 78", () => {
    expect(A.vistaDelPresupuesto(con, 3000)).toMatchObject({ gastado: 478, tras: { pasado: false, importe: 2522 } });
    expect(A.vistaDelPresupuesto(con, 400)).toMatchObject({ tras: { pasado: true, importe: 78 } });
    expect(A.vistaDelPresupuesto(con, null)).toMatchObject({ gastado: 478, tras: null });
  });
  it("pregunta, dice lo gastado y que lo ven todos; quitar solo si hay uno", () => {
    const sin = pintar(A.PresupuestoHoja, { data: con, onClose: nada, onDone: nada });
    for (const x of [tx.presupuestoPregunta, tx.presupuestoHoy("S/ 478.00"), tx.presupuestoLoVen]) expect(sin).toContain(x);
    expect(sin).not.toContain(tx.quitarPresupuesto);
    const puesto = pintar(A.PresupuestoHoja, { data: { ...con, presupuesto: { limite: 3000, divisa: "PEN" } }, onClose: nada, onDone: nada });
    expect(puesto).toContain(tx.presupuestoQuedarian("S/ 2,522.00"));
    expect(puesto).toContain(tx.quitarPresupuesto);
  });
});

describe("GRU-34 · las deudas de cada par", () => {
  it("se ofrecen solo si juntarlas cambió algo", () => {
    const deudas = [deuda("ana", "carla", 50)];
    expect(A.difierenLosPares(grupo({ deudas, deudasPares: [deuda("ana", "bruno", 50), deuda("bruno", "carla", 50)] }))).toBe(true);
    expect(A.difierenLosPares(grupo({ deudas, deudasPares: [deuda("ana", "carla", 50.001)] }))).toBe(false);
    expect(A.difierenLosPares(grupo({ deudas, deudasPares: null }))).toBe(false);
    expect(A.difierenLosPares(grupo({ deudas, menosPagos: false, deudasPares: [deuda("ana", "bruno", 50)] }))).toBe(false);
  });
});

describe("GRU-14 y GRU-15 · eliminar y ceder", () => {
  it("con deudas no se elimina: se ofrece cederlo o, sin nadie, archivarlo", () => {
    expect(A.salidasDe(grupo({ hayDeudas: true }))).toEqual({ salir: "ceder", eliminar: "bloqueado", mejor: tx.mejorCeder });
    expect(A.salidasDe(grupo({ hayDeudas: true, herederos: [] }))).toEqual({ salir: null, eliminar: "bloqueado", mejor: tx.mejorArchivar });
    expect(A.salidasDe(grupo({ hayDeudas: true, herederos: [], archivado: true })).mejor).toBeNull();
  });
  it("quien lo creó y está solo solo puede eliminarlo; quien no lo creó, solo salir", () => {
    expect(A.salidasDe(grupo({ herederos: [] }))).toMatchObject({ salir: null, eliminar: "si" });
    expect(A.salidasDe(grupo({ soyDueno: false }))).toMatchObject({ salir: "salir", eliminar: null });
    const solo = pintar(A.DejarElGrupo, { data: grupo({ herederos: [] }), ocupado: false, onHacer: nada, ir });
    expect(solo).toContain(tx.eliminarGrupo);
    expect(solo).not.toContain("Salir del grupo");
  });
  it("la lista de herederos lleva marcado el primero", () => {
    const html = pintar(A.ElegirPersona, { titulo: tx.elegirHeredero, nombre: "h", personas: grupo().herederos, valor: "bruno", onChange: nada });
    expect(html).toMatch(/value="bruno"[^>]*checked|checked[^>]*value="bruno"/);
    expect(html.match(/checked/g)).toHaveLength(1);
  });
});

describe("GRU-16 · el menú de un miembro", () => {
  it("saldo inicial, administrador y quitar; a quien creó el grupo, solo el saldo", () => {
    expect(A.accionesDeMiembro(m("bruno", "Bruno"))).toEqual(["saldo", "hacerAdmin", "quitar"]);
    expect(A.accionesDeMiembro(m("bruno", "Bruno", { rol: "admin" }))).toEqual(["saldo", "quitarAdmin", "quitar"]);
    expect(A.accionesDeMiembro(m("bruno", "Bruno", { rol: "admin", dueno: true }))).toEqual(["saldo"]);
    expect(A.accionesDeMiembro(m("ana", "Ana"))).toEqual([]);
  });
});

describe("GRU-17 · salir, quitar o archivar con cuentas", () => {
  const debo = grupo({ soyDueno: false, deudas: [deuda("ana", "bruno", 80)] });
  it("debes S/ 80: lo dice y «Saldar primero» abre esa deuda", () => {
    expect(llano(A.avisoAlSalir(debo.deudas))).toBe(`${tx.leDebes("Bruno", "S/ 80.00")} ${tx.salirDeudaUna("Bruno")}`);
    expect(A.deudaParaSaldar(debo)).toMatchObject({ deClave: "ana", aClave: "bruno", importe: 80 });
    expect(A.avisoAlSalir([deuda("bruno", "carla", 20)])).toBeNull();
  });
  it("con varias, o si no es entre los dos, van los saldos", () => {
    const varias = grupo({ deudas: [deuda("ana", "bruno", 80), deuda("carla", "ana", 10)] });
    expect(llano(A.avisoAlSalir(varias.deudas))).toBe([tx.leDebes("Bruno", "S/ 80.00"), tx.teDebe("Carla", "S/ 10.00"), tx.salirDeudaVarias].join(" "));
    expect(A.deudaParaSaldar(varias)).toBeNull();
    const ajena = grupo({ deudas: [deuda("bruno", "carla", 40)] });
    expect(llano(A.avisoAlQuitar(ajena.deudas, { clave: "bruno", nombre: "Bruno" }))).toBe(`${tx.leDebeA("Bruno", "S/ 40.00", "Carla")} ${tx.quitarDeuda("Bruno")}`);
    expect(A.deudaParaSaldar(ajena, "bruno")).toBeNull();
    expect(A.deudaParaSaldar(varias, "carla")).toMatchObject({ deClave: "carla" });
  });
  it("dos monedas con la misma persona van en una frase", () => {
    expect(A.frasesDeDeuda([deuda("ana", "bruno", 5, "USD"), deuda("ana", "bruno", 80)]).map(llano)).toEqual([tx.leDebes("Bruno", "S/ 80.00 + $ 5.00")]);
  });
});

describe("GRU-18 · saldos iniciales", () => {
  const con = grupo({ gastos: [saldo("s1", "bruno", "ana"), gasto()] });
  it("Bruno ya te debía S/ 150: sale en su tarjeta, y su menú abre ese", () => {
    expect(A.saldosIniciales(con)).toMatchObject([{ id: "s1", debe: "bruno", aQuien: "ana", importe: 150 }]);
    const html = pintar(A.SaldosIniciales, { data: con, onAbrir: nada, onNuevo: nada });
    expect(html).toContain(tx.saldoFila("Bruno", "Ana"));
    expect(html).toContain(tx.anadirSaldo);
    expect(A.saldoDeMiembro(A.saldosIniciales(con), "bruno")).toEqual({ id: "s1" });
    expect(A.saldoDeMiembro(A.saldosIniciales(con), "carla")).toEqual({ debe: "carla" });
  });
  it("uno por pareja y moneda, en cualquier sentido", () => {
    const saldos = A.saldosIniciales(con);
    const nuevo = { id: "s2", debe: "ana", aQuien: "bruno", divisa: "PEN" };
    expect(A.losQueReemplaza(saldos, nuevo)).toHaveLength(1);
    expect(A.losQueReemplaza(saldos, { ...nuevo, divisa: "USD" })).toHaveLength(0);
    expect(A.losQueReemplaza(saldos, { ...nuevo, id: "s1" })).toHaveLength(0);
  });
  it("quien no administra los ve sin poder añadir, y sin ninguno no hay tarjeta", () => {
    expect(pintar(A.SaldosIniciales, { data: { ...con, soyAdmin: false }, onAbrir: nada, onNuevo: nada })).not.toContain(tx.anadirSaldo);
    expect(pintar(A.SaldosIniciales, { data: grupo({ soyAdmin: false }), onAbrir: nada, onNuevo: nada })).toBe("");
    expect(pintar(A.AccionesDeSaldo, { data: grupo({ soyAdmin: false }), id: "s1", onEditar: nada, onEliminado: nada })).toContain(tx.saldoSoloAdmin);
  });
  it("tras aprobar a alguien pregunta si ya debía", () => {
    const html = pintar(A.YaDebia, { nombre: "Diego", onSi: nada, onNo: nada });
    for (const x of [tx.yaDebiaTitulo("Diego"), tx.yaDebiaSi, tx.yaDebiaNo]) expect(html).toContain(x);
  });
});

describe("GRU-63 · salir de todos", () => {
  const g = (id: string, salida: string, extra: object = {}) => ({ id, nombre: id, salida, ...extra }) as unknown as GrupoTarjeta;
  const ocho = [...["a", "b", "c", "d", "e"].map((x) => g(x, "salir")), g("f", "eliminar"), g("h", "ceder", { heredero: { clave: "bruno", nombre: "Bruno" } }), g("i", "decidir")];
  it("ocho grupos viejos: de cada uno se sale por su camino, y el que hay que decidir se queda", async () => {
    const lote = S.loteDeSalida(ocho);
    expect(lote.decidir).toEqual(["i"]);
    const idas: unknown[] = [];
    const r = await S.salirDeTodos(lote.pasos, async (ruta: string, cuerpo: object) => {
      idas.push([ruta, cuerpo]);
      if (ruta.endsWith("eliminar")) throw new ApiError(403, { error: "no_permitido", motivo: "deudas" });
    });
    expect(idas).toHaveLength(7);
    expect(idas.at(-1)).toEqual(["/api/grupos/ceder", { grupo: "h", clave: "bruno" }]);
    expect(r.filter((x: { fallo: unknown }) => x.fallo !== null)).toEqual([{ nombre: "f", fallo: tx.salidaDeuda }]);
    expect(S.titularDe(r, 1)).toBe(tx.salidaAlgunos);
  });
  it("con una deuda, o sin grupos, no se ofrece", () => {
    expect(S.loteDeSalida([...ocho, g("j", "deuda")])).toBeNull();
    expect(S.loteDeSalida([])).toBeNull();
  });
  it("los nombra antes de confirmar y resume al final", () => {
    const lote = S.loteDeSalida(ocho.slice(0, 2));
    expect(pintar(S.HojaSalirDeTodos, { lote, saliendo: false, resultado: null, onSalir: nada, onClose: nada })).toContain(tx.salirDeTodosCuales("a y b"));
    expect(pintar(S.HojaSalirDeTodos, { lote, saliendo: false, resultado: [{ nombre: "a", fallo: null }, { nombre: "b", fallo: null }], onSalir: nada, onClose: nada })).toContain(tx.salidaTodos);
  });
});

describe("GRU-19 · traer un grupo", () => {
  const filas = Array.from({ length: 80 }, (_, i) => `2026-01-${String((i % 28) + 1).padStart(2, "0")},Gasto ${i},General,30.00,PEN,20.00,-10.00,-10.00`);
  const csv = leerGrupo(["Date,Description,Category,Cost,Currency,Ana,Bruno,Carla", ...filas].join("\n"), "viaje.csv");
  it("80 gastos de Splitwise: la vista previa con el saldo de cada uno y «¿Quién eres?»", () => {
    const html = pintar(T.VistaDelArchivo, { g: csv, yo: null, onYo: nada, falta: false });
    for (const x of ["80", "Le deben S/ 1,600.00", "Debe S/ 800.00", tx.quienEres, tx.noEstoy]) expect(html).toContain(x);
    expect(html).not.toContain("checked");
    expect(pintar(T.VistaDelArchivo, { g: csv, yo: null, onYo: nada, falta: true })).toContain(tx.eligeQuienEres);
  });
  it("lo que falta queda por cuenta y grupo, con «yo» ya emparejado, y se borra al acabar o al cerrar sesión", () => {
    const p = T.pendienteDe({ grupo: csv, yo: "Ana" });
    expect(p.deudas).toHaveLength(deudasDe(csv.saldos).length);
    const a = caja();
    D.escribirPendiente(a, "p1", "g", p);
    expect(D.leerPendiente(a, "p1", "g")).toEqual(p);
    expect(D.leerPendiente(a, "p2", "g")).toBeNull();
    expect(T.conmigo(p, grupo().miembros).quienEs).toEqual({ Ana: "ana" });
    D.escribirPendiente(a, "p1", "g", { ...p, deudas: p.deudas.map((d: object) => ({ ...d, puesta: true })) });
    expect(a.length).toBe(0);
    D.escribirPendiente(a, "p1", "g", p);
    a.setItem("otra", "x");
    D.vaciar(a);
    expect([a.length, a.getItem("otra")]).toEqual([1, "x"]);
  });
  it("cada fallo del archivo tiene su frase", () => {
    for (const f of [{ tipo: "formato" }, { tipo: "vacio" }, { tipo: "moneda", moneda: "XYZ" }, { tipo: "monto", fila: 3 }, { tipo: "fila", fila: 3 }, { tipo: "saldos", moneda: "PEN" }, { tipo: "archivo" }]) expect(T.textoDelFallo(f)).toBeTruthy();
  });
  it("el asistente de «Nuevo grupo» también lo ofrece, en su primera pregunta", async () => {
    const N = await cargar("grupos/AsistenteGrupo.tsx");
    expect(pintar(N.NuevoGrupo, { miNombre: "Ana", divisaPrincipal: "PEN", onClose: nada, onDone: nada })).toContain(tx.traer);
  });
  it("el formulario conserva lo traído en el asistente", () => {
    const respuestas = { nombre: "Viaje", yo: "Ana", icono: "airplane", color: "#0EA5E9", divisa: "PEN", reparto: "equal", menosPagos: true, unaSolaMoneda: false, traido: { grupo: csv, yo: "Ana" } };
    expect(pintar(G.NuevoGrupoHoja, { miNombre: "Ana", respuestas, onClose: nada, onDone: nada })).toContain(tx.traerListo("Splitwise"));
  });
  it("reintentar los ajustes no repite los saldos que ya se pusieron", async () => {
    const P = await cargar("yala-ia/permisos.ts");
    const a = caja();
    vi.stubGlobal("window", { localStorage: a, sessionStorage: caja() });
    P.fijarQuienEs({ ...P.quienEs(), persona: "p1", equipoCompartido: false });
    try {
      const traido = { grupo: csv, yo: "Ana" };
      T.apuntarTraido("g", traido);
      expect(D.miPendiente("g")).not.toBeNull();
      D.guardarPendiente("g", null);
      T.apuntarTraido("g", traido);
      expect(D.miPendiente("g")).toBeNull();
    } finally {
      vi.unstubAllGlobals();
    }
  });
});

describe("GRU-39 · entrar con una invitación", () => {
  const C = "ab".repeat(16);
  it("lee el enlace de la web, el de Yala, el mensaje entero y el código; lo demás no", () => {
    expect(U.leerInvitacion(`https://app.yala-app.pe/?invitacion=${C}&n=Boda%20de%20Rosa&u=Rosa`)).toEqual({ codigo: C, grupo: "Boda de Rosa", quien: "Rosa" });
    expect(U.leerInvitacion(`Rosa te invita a «Boda»\nhttps://yala-app.pe/invite?g=x&t=${C}`)?.codigo).toBe(C);
    const s = Buffer.from(`https://yala-app.pe/invite?g=x&t=${C}`).toString("base64url");
    expect(U.leerInvitacion(`https://yala-app.pe/invite?s=${s}`)?.codigo).toBe(C);
    expect(U.leerInvitacion(C.toUpperCase())?.codigo).toBe(C);
    for (const malo of ["hola", "https://yala-app.pe/invite?t=123", ""]) expect(U.leerInvitacion(malo)).toBeNull();
  });
  it("se guarda en la pestaña y sale de la dirección", () => {
    const a = caja();
    expect(U.tomarInvitacion(`https://app.yala-app.pe/?invitacion=${C}&n=Boda&u=Rosa&aviso=x`, a)).toBe("/?aviso=x");
    expect(U.guardada(a)).toMatchObject({ codigo: C, grupo: "Boda", quien: "Rosa", vista: false });
    expect(U.tomarInvitacion("https://app.yala-app.pe/grupos", a)).toBeNull();
  });
  it("una rechazada se quita solo de este navegador y de esta cuenta", () => {
    const a = caja();
    D.ocultarRechazada("g9", true, a, "p1");
    expect(D.rechazadasOcultas(a, "p1")).toEqual(["g9"]);
    expect(D.rechazadasOcultas(a, "p2")).toEqual([]);
    const html = pintar(U.EnEspera, { lista: [{ id: "1", nombre: "Playa", icono: null, color: null, estado: "espera" }, { id: "2", nombre: "Fútbol", icono: null, color: null, estado: "rechazada" }] });
    expect(html).toContain(tx.espera);
    expect(html).toContain(tx.rechazada);
    expect(html.match(/<button/g)).toHaveLength(1);
  });
  it("la página de la invitación ofrece la web en sus diez idiomas", () => {
    const pagina = readFileSync(new URL("../../../Web/src/pages/invite.astro", import.meta.url), "utf8");
    expect(pagina.match(/ web: '/g)).toHaveLength(10);
    expect(pagina).toContain("https://app.yala-app.pe/?${webQuery}");
    expect(pagina).not.toContain("Solo iPhone");
  });
});

describe("GRU-21 y GRU-22 · invitar", () => {
  it("el mensaje es el de la app, con el enlace debajo", () => {
    expect(L.mensajeDeInvitacion(grupo(), "https://x")).toBe(`${tx.mensajeInvita("Ana", "Viaje a Cusco")}\nhttps://x`);
    expect(L.mensajeDeInvitacion(grupo({ miembros: [] }), "https://x")).toBe(`${tx.mensajeInvitaSinNombre("Viaje a Cusco")}\nhttps://x`);
  });
});

describe("los motivos del servidor", () => {
  it("cada uno tiene su frase, y todos los idiomas las traen", () => {
    const de = (motivo: string) => G.textoDeError(new ApiError(403, { error: "no_permitido", motivo }));
    const frases = ["solo_dueno", "una_moneda", "deudas", "saldo_repetido", "saldo_bloqueado", "ultimo_admin", "sin_cuenta"].map(de);
    expect(new Set([...frases, de("cualquiera")]).size).toBe(8);
    for (const textos of Object.values(TEXTOS)) for (const k of ["monedaPideUna", "saldoRepetido", "salirDeTodosNota"] as const) expect(textos[k]).toBeTruthy();
  });
});
