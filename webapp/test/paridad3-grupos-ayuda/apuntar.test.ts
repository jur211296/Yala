/**
 * «Apuntar con Yala IA» en un grupo (YAL-936): la frase escrita llega a la misma tarea que la dictada, y «Pagué 60 del taxi con Ana y
 * Bruno» queda lista entre los tres, a 20 cada uno. Un nombre que no está en el grupo no se reparte a ciegas.
 */
import { describe, expect, it } from "vitest";
import { contigo, descripcionLeida, quedaClaro } from "../../src/client/app/boleta/leido";
import type { RespuestaDeBoleta } from "../../src/client/app/api";
import { intencionDe, personasDelGasto, type Catalogo } from "../../src/client/app/yala-ia/intencion";
import { lineasDeBoleta, repartoDeBoleta, type PersonaDeBoleta } from "../../src/worker/groupsWrite";
import type { AIGatewayBinding, WebAIResult, WebChatInput } from "../../src/worker/ia";
import { BASE, world, type Browser } from "../fakes";

const FRASE = "Pagué 60 del taxi con Ana y Bruno";
const GRUPO: PersonaDeBoleta[] = [
  { clave: "yo", nombre: "Jürgen", esTu: true },
  { clave: "ana", nombre: "Ana", esTu: false },
  { clave: "bru", nombre: "Bruno", esTu: false },
  { clave: "car", nombre: "Carla", esTu: false },
];
const CLAVES = GRUPO.map((p) => p.clave);
const leida = (personas: string[], extra: Partial<RespuestaDeBoleta> = {}): RespuestaDeBoleta => ({
  origen: "texto",
  comercio: null,
  divisa: null,
  totalImpreso: null,
  lineas: [{ descripcion: "Taxi", importe: 60, tipo: "item", personas, reparto: null }],
  ...extra,
});

/** Lo que hace la hoja al recibir la lectura. */
function abrir(r: RespuestaDeBoleta, frase: string) {
  const b = contigo(r, frase);
  const { lineas, sinCasar } = lineasDeBoleta(b.lineas, GRUPO, false);
  return { lineas, sinCasar, claro: quedaClaro({ lineas, sinCasar, impreso: b.totalImpreso, personas: CLAVES, entre: "todos" }), reparto: repartoDeBoleta(lineas, CLAVES, "todos") };
}

describe("lo leído en un grupo", () => {
  it.each([[["@me", "Ana", "Bruno"]], [["Ana", "Bruno"]]])("%j: listo, a 20 cada uno y sin Carla", (personas) => {
    const h = abrir(leida(personas), FRASE);
    expect(h.claro).toBe(true);
    expect(h.reparto!.map((p) => [p.persona, p.centimos])).toEqual([["yo", 2000], ["ana", 2000], ["bru", 2000]]);
    expect(descripcionLeida(null, h.lineas)).toBe("Taxi");
  });

  it("un nombre que no está en el grupo obliga a revisar", () => {
    const h = abrir(leida(["Ana", "Pedro"]), "Pagué 60 del taxi con Ana y Pedro");
    expect(h.sinCasar).toEqual(["Pedro"]);
    expect(h.claro).toBe(false);
  });

  it("«entre Ana y Bruno», «Bruno pagó con Ana» y una nota de varias cosas se quedan como se leyeron", () => {
    expect(contigo(leida(["Ana", "Bruno"]), "Pagué 60 del taxi entre Ana y Bruno").lineas[0]!.personas).toEqual(["Ana", "Bruno"]);
    expect(contigo(leida(["Ana", "Bruno"]), "Bruno pagó 60 del taxi con Ana").lineas[0]!.personas).toEqual(["Ana", "Bruno"]);
    expect(contigo(leida(["@all"]), "Pagué 60 del taxi con todos").lineas[0]!.personas).toEqual(["@all"]);
    const dos = leida(["Ana"]);
    dos.lineas.push({ ...dos.lineas[0]!, descripcion: "Pizza" });
    expect(contigo(dos, "Pagué el taxi con Ana y la pizza")).toBe(dos);
  });

  it.each(["I paid 60 for the taxi with Ana and Bruno", "Paguei 60 do táxi com a Ana e o Bruno", "J’ai payé 60 de taxi avec Ana et Bruno", "Ich habe 60 fürs Taxi mit Ana und Bruno bezahlt", "Ho pagato 60 di taxi con Ana e Bruno", "Ik heb 60 voor de taxi betaald met Ana en Bruno", "Zapłaciłem 60 za taksówkę z Ana i Bruno"])("«%s» también te cuenta a ti", (frase) => {
    expect(contigo(leida(["Ana", "Bruno"]), frase).lineas[0]!.personas).toEqual(["@me", "Ana", "Bruno"]);
  });

  it("una propina, una cuenta que no cuadra o un gasto sin nombre se revisan", () => {
    const caso = (r: RespuestaDeBoleta) => abrir(r, "").claro;
    const propina = leida(["@me"]);
    propina.lineas.push({ descripcion: "Propina", importe: 6, tipo: "tip", personas: [], reparto: null });
    expect(caso(propina)).toBe(false);
    expect(caso(leida(["@me"], { totalImpreso: 80 }))).toBe(false);
    expect(caso(leida(["@me"], { totalImpreso: 60 }))).toBe(true);
    expect(caso({ ...leida([]), lineas: [] })).toBe(false);
  });

  it("la descripción: el comercio, la única cosa o nada", () => {
    const cosa = (descripcion: string, tipo: "item" | "tip" = "item") => ({ descripcion, tipo });
    expect(descripcionLeida("La Lucha", [cosa("Pizza")])).toBe("La Lucha");
    expect(descripcionLeida(null, [cosa("Pizza"), cosa("Propina", "tip")])).toBe("Pizza");
    expect(descripcionLeida(null, [cosa("Pizza"), cosa("Lomo")])).toBe("");
  });
});

describe("el chat marca a los nombrados", () => {
  const CAT: Catalogo = { idioma: "es", divisa: "PEN", divisas: ["PEN"], categorias: [], grupos: [{ id: "g1", nombre: "Viaje a Cusco", archivado: false, personas: [{ nombre: "Ana Pérez" }, { nombre: "Bruno" }, { nombre: "Carla" }] }] };
  const quienes = (s: string, idioma = "es") => personasDelGasto(s, { ...CAT, idioma }, "g1");
  it.each<[string, string[]]>([
    [FRASE, ["@me", "Ana", "Bruno"]],
    ["pagué 60 del taxi con ana y bruno", ["@me", "ana", "bruno"]],
    ["60 del taxi entre Ana, Bruno y yo", ["Ana", "Bruno", "@me"]],
    ["60 del taxi entre Ana y Bruno", ["Ana", "Bruno"]],
    ["pagué 60 con Ana en Starbucks", ["@me", "Ana"]],
    ["pagué 60 con Visa", []],
    ["pagué 60 del taxi con Ana y Pedro", ["@me", "Ana", "Pedro"]],
    ["pagué 60 del taxi, divídelo entre todos", []],
    ["gasto de grupo de 60 entre los tres", []],
  ])("«%s»", (frase, salen) => expect(quienes(frase)).toEqual(salen));
  it("en neerlandés «en» une nombres", () => expect(quienes("Ik heb 60 betaald met Ana en Bruno", "nl")).toEqual(["@me", "Ana", "Bruno"]));
  it("va en lo dicho", () => expect(intencionDe(FRASE, CAT)).toMatchObject({ que: "gasto_de_grupo", dicho: { monto: 60, grupo: "g1", personas: ["@me", "Ana", "Bruno"] } }));
});

// ─── La ruta ─────────────────────────────────────────────────────────────────────────────────────────────────────

async function montar(responder?: () => WebAIResult) {
  const llamadas: WebChatInput[] = [];
  const binding: AIGatewayBinding = {
    runChatTask: async (_t, input) => {
      llamadas.push(input);
      const contenido = { merchant: null, currency: null, printedTotal: null, lines: [{ description: "Taxi", amount: 60, kind: "item", people: ["@me", "Ana", "Bruno"], chargeSplit: null }] };
      return responder?.() ?? { ok: true, status: 200, body: { choices: [{ message: { role: "assistant", content: JSON.stringify(contenido) } }] } };
    },
    runTranscriptionTask: async () => {
      throw new Error("lo escrito no se transcribe");
    },
  };
  const w = await world({ GATEWAY_WEB_AI: binding });
  const ana = w.supabase.addUser({ email: "ana@yala.test", kind: "complete" });
  await w.socialLogin(ana);
  return { ...w, ana, llamadas };
}

function pedir(b: Browser, body: unknown) {
  const raw = JSON.stringify(body);
  return b.request("/api/ia/boleta/texto", { method: "POST", body: raw, headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE } });
}

describe("POST /api/ia/boleta/texto", () => {
  it("lee la frase como una nota ya transcrita, sin mandar los nombres del grupo", async () => {
    const w = await montar();
    w.supabase.darPermisoIA(w.ana);
    const res = await pedir(w.browser, { texto: `  ${FRASE} `, divisa: "pen", idioma: "es", zona: "America/Lima" });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual(leida(["@me", "Ana", "Bruno"]));
    expect(w.llamadas).toHaveLength(1);
    expect(w.llamadas[0]).toMatchObject({ task: "receipt.voice", timeZone: "America/Lima" });
    const [sistema, usuario] = w.llamadas[0]!.body.messages as { role: string; content: string }[];
    expect(sistema!.content).toContain("The user's main currency is PEN");
    expect(usuario).toEqual({ role: "user", content: `Dictated note:\n${FRASE}` });
  });

  it("sin permiso de Yala IA o sin texto no llama a nadie", async () => {
    const w = await montar();
    expect((await pedir(w.browser, { texto: FRASE })).status).toBe(403);
    w.supabase.darPermisoIA(w.ana);
    expect((await pedir(w.browser, { texto: "   " })).status).toBe(400);
    expect((await pedir(w.browser, { texto: "a".repeat(1001) })).status).toBe(400);
    expect(w.llamadas).toHaveLength(0);
  });

  it("una respuesta que no es JSON es un fallo del lector, no una boleta vacía", async () => {
    const w = await montar(() => ({ ok: true, status: 200, body: { choices: [{ message: { role: "assistant", content: "no sé" } }] } }));
    w.supabase.darPermisoIA(w.ana);
    expect((await pedir(w.browser, { texto: FRASE })).status).toBe(503);
  });
});
