/**
 * Paridad 3 · Avisos, horas de silencio y tu IA (YAL-884). Cada diferencia de los dos tickets con su ejemplo. Las claves, las horas, los
 * topes y los textos se leen del código de la app: si allí cambian, aquí se nota. La otra mitad, en `YalaTests/Paridad3AvisosIa/`; lo que
 * hace la base, en `sql/correr.sh`; el conector, en `mcp/test/conectaTuIA/webConnections.test.ts`.
 */
import { afterEach, describe, expect, it } from "vitest";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { LANGS } from "../../src/client/i18n";
import { TEXTOS as AVISOS } from "../../src/client/i18n/areas/avisos";
import { TEXTOS as INTEGRACIONES } from "../../src/client/i18n/areas/integraciones";
import { fijarPreferencias, prefs, textoDelAviso, textoDelResumen } from "../../src/client/app/preferencias";
import { cambiosDeAlerta, datosDelReporte, HORA_DE_FABRICA, horaDelDia } from "../../src/client/app/ajustes/cambiosDeAlerta";
import { enlaceDelProveedor } from "../../src/client/app/ajustes/proveedorDeCorreo";
import { guardarPreferencias, horasDeSilencio, leerPreferencias, preferenciaValida, PREFERENCIAS_DE_FABRICA } from "../../src/worker/lecturas/preferencias";
import type { IAConectada } from "../../src/worker/lecturas/iaConectadas";
import type { ConexionesBinding } from "../../src/worker/iaConectadas";
import { abrir } from "../paridad2-ajustes/nube";

// Tocan el navegador: se cargan aparte, porque las pruebas se compilan sin sus tipos.
const { anotarIntento, anotarRespuesta, cambioRelevante, ENTRE_INTENTOS_MS, huellaDe, leerLibro, MINIMO_DE_REGISTROS, olvidarLoEscrito, tocaPedir, TOPE_DIARIO, VIEJO_MS } = await import(
  /* @vite-ignore */ new URL("../../src/client/app/panel/insightsAuto.ts", import.meta.url).href
);
const { apuntarVistas, filasDeIA, leerVistas, olvidarVista } = await import(/* @vite-ignore */ new URL("../../src/client/app/ajustes/iaVistas.ts", import.meta.url).href);

const REPO = new URL("../../../", import.meta.url).pathname;
const leer = (r: string) => readFileSync(join(REPO, r), "utf8");
const deLaApp = (l: string, tabla: string, clave: string) => new RegExp(`^"${clave.replace(/\./g, "\\.")}"\\s*=\\s*"((?:[^"\\\\]|\\\\.)*)"`, "m").exec(leer(`Yala/Resources/${l}.lproj/${tabla}.strings`))?.[1];
const con = (filas: Record<string, string>) => leerPreferencias(Object.entries(filas).map(([key, value]) => ({ key, value })) as never);

function almacen() {
  const m = new Map<string, string>();
  return { m, getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v), removeItem: (k: string) => void m.delete(k), key: (i: number) => [...m.keys()][i] ?? null, get length() { return m.size; } };
}
afterEach(() => fijarPreferencias(null));

describe("los mismos interruptores que el iPhone (AJU-12)", () => {
  it("cada uno se lee y se guarda con la clave con que lo sube la app", () => {
    const swift = leer("Yala/Services/CloudSync/PreferenceMergeLogic.swift");
    const suyas = [...swift.matchAll(/case avisos\w+ = "(avisos24\.[\w.]+)"/g)].map((m) => m[1]!).sort();
    const nuestras = Object.keys({
      ...textoDelAviso({ general: false, gastosPorRevisar: false, tarjeta: false, prestamos: false, inteligentes: true }),
      ...textoDelAviso({ silencio: { encendido: false, desde: 0 } }),
    }).sort();
    expect(suyas).toHaveLength(7);
    expect(nuestras).toEqual(suyas);
    expect(textoDelAviso({ deudas: true })).toEqual({ groupSettlementRemindersEnabled: "true" });
  });

  it("sin nada guardado valen los de fábrica de la app; lo apagado en el iPhone sale apagado", () => {
    expect(con({}).avisos).toEqual(PREFERENCIAS_DE_FABRICA.avisos);
    expect(con({ "avisos24.tarjeta": "false", "avisos24.presupuestoInteligente": "true", groupSettlementRemindersEnabled: "true" }).avisos).toMatchObject({ general: true, tarjeta: false, inteligentes: true, deudas: true, gastosPorRevisar: true });
  });

  it("se guardan por su función, y sin web9_32 aplicada vuelven como pendientes sin perder lo demás", async () => {
    const llamadas: string[] = [];
    const guardar = (sin: boolean) =>
      guardarPreferencias<"disabled">({
        cuerpo: { prefs: { "avisos24.general": "false", "avisos24.silencio.horas": "1380-360", decimalPlaces: "1" } },
        reloj: { siguiente: () => "x" },
        rpc: async (fn, args) => {
          llamadas.push(`${fn}:${String(args.p_key)}=${String(args.p_value)}`);
          return sin && fn === "web_set_notice_pref" ? { ok: false, error: "disabled" } : { ok: true, value: { applied: true } };
        },
      });
    expect(await guardar(false)).toMatchObject({ ok: true, body: { guardadas: ["avisos24.general", "avisos24.silencio.horas", "decimalPlaces"] } });
    expect(llamadas).toEqual(["web_set_notice_pref:avisos24.general=false", "web_set_notice_pref:avisos24.silencio.horas=1380-360", "web_apply_pref:decimalPlaces=1"]);
    expect(await guardar(true)).toMatchObject({ ok: true, body: { guardadas: ["decimalPlaces"], sin_guardar: ["avisos24.general", "avisos24.silencio.horas"] } });
  });

  it("la marca de migración de un teléfono no se puede escribir desde la web", () => expect(preferenciaValida("avisos24.migrado", "true")).toBe(false));

  it("los nombres son los de la app en los 16 idiomas, y no queda ninguno de los de antes (BAN-37)", () => {
    for (const { code } of LANGS) {
      const t = AVISOS[code];
      expect([t.general, t.pagos, t.sinAnotar, t.enLaBandeja, t.silencio, t.prestamos], code).toEqual(["general", "pagos", "sinAnotar", "enLaBandeja", "silencio", "prestamos"].map((k) => deLaApp(code, "Avisos24", `avisos24.ajustes.${k}`)));
      expect(INTEGRACIONES[code].tuIA, code).toBe(deLaApp(code, "ConectaTuIA", "conectaTuIA.title"));
    }
    expect([AVISOS.es.sinAnotar, AVISOS.es.pagos, AVISOS.es.enLaBandeja]).toEqual(["Si hoy no anotaste nada", "Pagos automáticos y vencimientos", "En la Bandeja, sin sonar"]);
  });

  it("y van en el mismo orden", () => {
    const orden = (texto: string, claves: Record<string, string>) => Object.entries(claves).map(([k, v]) => [texto.indexOf(v), k] as const).sort(([a], [b]) => a - b).map(([i, k]) => (i < 0 ? `falta ${k}` : k));
    const swift = leer("Yala/App/Views/Settings/NotificationsSettingsView.swift");
    const cuerpo = swift.slice(swift.indexOf("private var soundingSection"), swift.indexOf("private var inboxSection"));
    const web = leer("webapp/src/client/app/ajustes/Avisos.tsx");
    const cuales = ["gastosPorRevisar", "pagos", "tarjeta", "grupos", "deudas", "presupuesto", "sinAnotar", "prestamos", "silencio"];
    const deSwift = Object.fromEntries(cuales.map((k) => [k, k === "silencio" ? "Ajustes.silencio)" : `title: Avisos24Text.Ajustes.${k},`]));
    const deWeb = Object.fromEntries(cuales.map((k) => [k, k === "silencio" ? "titulo={ta.silencio}" : ["pagos", "grupos", "sinAnotar"].includes(k) ? `", ta.${k},` : `etiqueta={ta.${k}}`]));
    expect(orden(web.slice(web.indexOf("export function ListaDeAvisos")), deWeb)).toEqual(orden(cuerpo, deSwift));
  });
});

describe("las horas de silencio (AJU-13)", () => {
  it("de 22:00 a 7:00 de fábrica, como `Silencio24`, y con las del iPhone cuando las cambió", () => {
    expect(leer("Yala/App/Logic/Avisos24/Ajustes24.swift")).toContain("Silencio24(encendido: true, desde: 22 * 60, hasta: 7 * 60)");
    expect(con({ decimalPlaces: "2" }).avisos.silencio).toEqual({ encendido: true, desde: 1320, hasta: 420 });
    expect(con({ "avisos24.silencio.horas": "0-360", "avisos24.silencio.encendido": "false" }).avisos.silencio).toEqual({ encendido: false, desde: 0, hasta: 360 });
  });
  it("unas horas que no lo son no cambian nada", () => {
    for (const v of ["", "1320", "1440-0", "22:00-7:00", "-1-5", "mañana"]) {
      expect(horasDeSilencio(v), v).toBeNull();
      expect(preferenciaValida("avisos24.silencio.horas", v), v).toBe(false);
      expect(con({ "avisos24.silencio.horas": v }).avisos.silencio, v).toEqual({ encendido: true, desde: 1320, hasta: 420 });
    }
  });
  it("cambiar una hora manda las dos, para no mezclar con las de otro aparato; el interruptor va solo", () => {
    fijarPreferencias(con({ "avisos24.silencio.horas": "1380-420" }));
    expect(textoDelAviso({ silencio: { hasta: 480 } })).toEqual({ "avisos24.silencio.horas": "1380-480" });
    expect(textoDelAviso({ silencio: { encendido: false } })).toEqual({ "avisos24.silencio.encendido": "false" });
  });
});

describe("el editor de alertas (BAN-38)", () => {
  const editor = leer("Yala/App/Views/Settings/NotificationEditorSheet.swift");
  it("una alerta nueva sin tocar la hora suena a las 12:00, en la app y en la web", () => {
    expect(editor).toMatch(/Set default time for new notification\s+var components = DateComponents\(\)\s+components\.hour = 12\s+components\.minute = 0/);
    expect(HORA_DE_FABRICA).toBe(12);
    const nueva = cambiosDeAlerta(null, { nombre: "Gimnasio", texto: "Hoy toca", hora: HORA_DE_FABRICA, minuto: 0, activa: true, icono: "bell.fill", color: "#64D2FF", dias: null, reporte: { dato: "expenses", dia: "monday" } });
    expect(nueva).toMatchObject({ hora: 12, minuto: 0 });
  });
  it("al cambiar el día de un reporte, la hora que propone la app", () => {
    for (const dia of ["monday", "sunday", "firstDay", "lastDay"] as const) {
      const [, h, m] = new RegExp(`case \\.${dia}:[^\\n]*\\n[^\\n]*\\n\\s+components\\.hour = (\\d+)\\s+components\\.minute = (\\d+)`).exec(editor)!;
      expect(horaDelDia(dia), dia).toBe(`${h!.padStart(2, "0")}:${m!.padStart(2, "0")}`);
    }
    expect([horaDelDia("monday"), horaDelDia("sunday")]).toEqual(["07:00", "21:00"]);
  });
  it("con «Solo gastos» no se ofrecen saldo ni ingresos", () => {
    expect(datosDelReporte(true)).toEqual(["expenses", "topCategory"]);
    expect(datosDelReporte(false)).toEqual(["balance", "expenses", "income", "topCategory"]);
  });
});

describe("el resumen con IA sale solo (BAN-47)", () => {
  const foto = { registros: 20, totales: [1000, 5000] };
  const huella = huellaDe(foto, "normal|balanced");
  const base = { pro: true, permiso: true, foto, registrosDelPeriodo: 20, huella, guardado: null, autosHoy: 0, todasHoy: 0, ultimoIntento: null, ahora: 1e12 };

  it("los números son los de la app", () => {
    const s = leer("Yala/App/Logic/StatsAIAutoRefreshLogic.swift");
    const de = (n: string) => Function(`return ${new RegExp(`static let ${n}(?:: \\w+)? = ([\\d *.]+)`).exec(s)![1]}`)() as number;
    expect([de("minimumTransactions"), de("dailyCap"), de("staleAfter") * 1000, de("cooldown") * 1000, de("relevantCountDelta"), de("relevantTotalFraction")]).toEqual([MINIMO_DE_REGISTROS, TOPE_DIARIO, VIEJO_MS, ENTRE_INTENTOS_MS, 3, 0.1]);
  });

  it("al abrir, solo con Pro, el permiso y registros suficientes", () => {
    expect(tocaPedir(base)).toBe(true);
    for (const no of [{ pro: false }, { permiso: false }, { registrosDelPeriodo: 4 }]) expect(tocaPedir({ ...base, ...no }), JSON.stringify(no)).toBe(false);
  });

  it("con las mismas cifras no se vuelve a escribir nunca; con otras, si cambian de verdad o una vez al día", () => {
    const g = { huella, en: base.ahora - VIEJO_MS * 3, foto };
    expect(tocaPedir({ ...base, guardado: g })).toBe(false);
    const poco = { registros: 21, totales: [1050, 5000] };
    const otra = { ...base, foto: poco, huella: huellaDe(poco, "normal|balanced") };
    expect(tocaPedir({ ...otra, guardado: { ...g, en: base.ahora - 60_000 } })).toBe(false);
    expect(tocaPedir({ ...otra, guardado: g })).toBe(true);
    expect(tocaPedir({ ...otra, guardado: g, todasHoy: 1 })).toBe(false);
    expect([cambioRelevante(foto, { registros: 23, totales: [1000, 5000] }), cambioRelevante(foto, { registros: 20, totales: [1100, 5000] }), cambioRelevante(foto, poco)]).toEqual([true, true, false]);
    // Otro tono también es otro texto.
    expect(huellaDe(foto, "sarcastic|balanced")).not.toBe(huella);
  });

  it("no gasta de más: diez minutos entre intentos y cuatro al día", () => {
    expect(tocaPedir({ ...base, ultimoIntento: base.ahora - ENTRE_INTENTOS_MS + 1 })).toBe(false);
    expect(tocaPedir({ ...base, ultimoIntento: base.ahora - ENTRE_INTENTOS_MS })).toBe(true);
    expect(tocaPedir({ ...base, autosHoy: TOPE_DIARIO })).toBe(false);
  });

  it("lo guardado es de cada persona, los topes empiezan de cero al día siguiente y al salir no queda nada", () => {
    const a = almacen();
    anotarIntento(a, "ana", "resumen", "r1", true, 5, "2027-01-15");
    anotarRespuesta(a, "ana", "r1", { huella, en: 6, foto, datos: { x: 1 } }, "2027-01-15");
    expect(leerLibro(a, "ana", "2027-01-15")).toMatchObject({ autos: { resumen: 1 }, todas: { resumen: 1 }, guardados: { r1: { datos: { x: 1 } } } });
    expect(leerLibro(a, "luis", "2027-01-15").guardados).toEqual({});
    expect(leerLibro(a, "ana", "2027-01-16")).toMatchObject({ autos: {}, guardados: { r1: { en: 6 } } });
    a.setItem("yala.ia.vistas.ana", "[]");
    olvidarLoEscrito(a);
    expect([...a.m.keys()]).toEqual(["yala.ia.vistas.ana"]);
  });

  it("no crece sin fin: quedan los doce últimos períodos", () => {
    const a = almacen();
    for (let i = 0; i < 20; i++) {
      anotarIntento(a, "ana", "resumen", `r${i}`, true, i, "2027-01-15");
      anotarRespuesta(a, "ana", `r${i}`, { huella, en: i, foto, datos: i }, "2027-01-15");
    }
    expect(Object.keys(leerLibro(a, "ana", "2027-01-15").guardados).sort()).toEqual(Array.from({ length: 12 }, (_, i) => `r${i + 8}`).sort());
  });

  it("qué se ve en el Resumen se elige también aquí, con las claves del iPhone", () => {
    fijarPreferencias(con(textoDelResumen("presupuestos", false)));
    expect(prefs().resumen).toEqual({ ...PREFERENCIAS_DE_FABRICA.resumen, presupuestos: false });
    for (const p of Object.keys(PREFERENCIAS_DE_FABRICA.resumen) as (keyof typeof PREFERENCIAS_DE_FABRICA.resumen)[]) {
      const [clave] = Object.keys(textoDelResumen(p, true));
      expect(preferenciaValida(clave!, "false"), clave).toBe(true);
      expect(leer("Yala/Services/CloudSync/PreferenceMergeLogic.swift"), clave).toContain(`case ${clave}\n`);
    }
  });
});

const ia = (id: string, nombre: string | null, mas: Partial<IAConectada> = {}): IAConectada => ({ id, ia: nombre, vuelta: null, local: false, conectadaEl: 1_796_000_000, ...mas });

describe("ver y desconectar las IA (BAN-51)", () => {
  function conector(inicial: IAConectada[]) {
    let hay = inicial;
    const tokens: string[] = [];
    const b: ConexionesBinding = {
      listar: async (t) => (tokens.push(t), { ok: true, conexiones: hay }),
      quitar: async (_t, id) => {
        const estaba = hay.some((x) => x.id === id);
        hay = hay.filter((x) => x.id !== id);
        return { ok: true, quitada: estaba };
      },
    };
    return { b, tokens };
  }

  it("solo con la computadora: se ve Claude, se corta su acceso y deja de salir", async () => {
    const { b, tokens } = conector([ia("g1", "Claude"), ia("g2", null, { vuelta: "ejemplo.com" })]);
    const n = await abrir({ env: { MCP_CONNECTIONS: b } });
    const [, antes] = await n.pedir("/api/ia-conectadas/listar", {});
    expect((antes as { conexiones: IAConectada[] }).conexiones.map((c) => c.id)).toEqual(["g1", "g2"]);
    expect(await n.pedir("/api/ia-conectadas/quitar", { id: "g1" })).toEqual([200, { quitada: true }]);
    expect(await n.pedir("/api/ia-conectadas/quitar", { id: "g1" })).toEqual([200, { quitada: false }]);
    const [, despues] = await n.pedir("/api/ia-conectadas/listar", {});
    expect((despues as { conexiones: IAConectada[] }).conexiones.map((c) => c.id)).toEqual(["g2"]);
    // Viaja el token de la sesión, y no sale en la respuesta.
    expect(tokens[0]!.split(".")).toHaveLength(3);
    expect(JSON.stringify(antes)).not.toContain(tokens[0]);
  });

  it("sin el conector, o con uno que falla, la página carga y dice que se mira en el iPhone; quitar no finge", async () => {
    const roto: ConexionesBinding = { listar: () => Promise.reject(new Error("red")), quitar: () => Promise.reject(new Error("red")) };
    for (const MCP_CONNECTIONS of [undefined, roto]) {
      const n = await abrir({ env: { MCP_CONNECTIONS } });
      expect(await n.pedir("/api/ia-conectadas/listar", {})).toEqual([200, { conexiones: null }]);
      expect((await n.pedir("/api/ia-conectadas/quitar", { id: "g1" }))[0]).toBeGreaterThanOrEqual(500);
    }
  });

  it("un id que no lo es ni se pregunta", async () => {
    const n = await abrir({ env: { MCP_CONNECTIONS: conector([]).b } });
    for (const id of ["", "a:b", "../x", 7, null]) expect((await n.pedir("/api/ia-conectadas/quitar", { id }))[0], String(id)).toBe(400);
  });

  it("una cuenta solo de Grupos no tiene nada que leer", async () => {
    const n = await abrir({ kind: "groups_only", env: { MCP_CONNECTIONS: conector([ia("g1", "Claude")]).b } });
    expect((await n.pedir("/api/ia-conectadas/listar", {}))[0]).toBe(409);
  });

  it("las tres siempre, y cualquier otra con acceso también, para poder cortarla", () => {
    const f = filasDeIA([ia("g1", "Claude", { conectadaEl: 20 }), ia("g3", "Claude", { conectadaEl: 10 }), ia("g2", "Cursor", { vuelta: "cursor.com" }), ia("g4", null)], []);
    expect(f.map((x: { nombre: string | null; estado: string; conexiones: unknown[] }) => [x.nombre, x.estado, x.conexiones.length])).toEqual([["Claude", "conectada", 2], ["ChatGPT", "sin", 0], ["Grok", "sin", 0], ["Cursor", "conectada", 1], [null, "conectada", 1]]);
    expect(f[0]!.desde).toBe(10);
  });

  it("«Vuelve a conectar» si se fue sola; no si la quité yo, ni mientras no se sabe", () => {
    const a = almacen();
    apuntarVistas(a, "ana", [ia("g1", "Claude"), ia("g2", "Grok")]);
    expect(filasDeIA([], leerVistas(a, "ana")).map((x: { estado: string }) => x.estado)).toEqual(["perdida", "sin", "perdida"]);
    expect(filasDeIA(null, leerVistas(a, "ana")).map((x: { estado: string }) => x.estado)).toEqual(["sin", "sin", "sin"]);
    olvidarVista(a, "ana", "claude");
    expect(leerVistas(a, "ana")).toEqual(["grok"]);
    expect(leerVistas(a, "luis")).toEqual([]);
  });
});

describe("la guía del correo por proveedor (BAN-52)", () => {
  it("cada botón abre donde lo abre la app", () => {
    const swift = leer("Yala/App/Views/Settings/BankEmailForwardingView.swift");
    for (const p of ["gmail", "outlook", "icloud"] as const) expect(swift, p).toContain(`"${enlaceDelProveedor(p)}"`);
    expect(enlaceDelProveedor("gmail", " Ana.Perez+x@Gmail.com ")).toBe("https://mail.google.com/mail/?authuser=ana.perez%2Bx%40gmail.com#settings/fwdandpop");
    expect(enlaceDelProveedor("gmail", "ana")).toBe(enlaceDelProveedor("gmail"));
  });
  it("las guías públicas que enlaza existen, con su PDF", () => {
    for (const g of ["correos", "conecta-tu-ia"]) {
      expect(existsSync(join(REPO, `Web/public/guias/${g}-es.pdf`)), g).toBe(true);
      expect(leer("Web/src/content/guides.ts"), g).toContain(`'${g}'`);
    }
  });
});
